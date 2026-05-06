# Line-by-Line Review

## `_precreate_data_dirs` — Long-form volume handling

**Diff:** `dream-host-agent.py`, after line 258 (main)

```python
+            if isinstance(vol, dict):
+                if vol.get("type") != "bind":
+                    continue
+                vol_str = vol.get("source", "")
+            else:
+                vol_str = str(vol).split(":")[0]
+            if not vol_str or vol_str.startswith(("~", "$", "`", "\\")):
+                continue
```

**Review:** ✅ Correct approach. The old `str(vol)` on a dict produces Python repr like `"{'type': 'bind', 'source': './foo'}"` which never matches `./data/` prefix. Dict check is proper fix. Skip patterns (`~`, `$`, `` ` ``, `\`) cover Docker's non-pre-expanded path types. No false negatives expected for standard relative paths.

**Nit:** The backtick check is unusual — Docker Compose doesn't treat backticks specially. This might be overly conservative but is harmless. **No action needed.**

---

## `_post_install_core_recreate` — New function

**Diff:** After line 341 (main), ~16 lines

```python
def _post_install_core_recreate(service_id: str) -> None:
    if service_id != "openclaw":
        return
    ok, err = docker_compose_recreate(["open-webui"])
    if not ok:
        logger.warning(...)
```

**Review:** ✅ Correct pattern — hardcoded to only trigger for openclaw, force-recreates open-webui so overlay env takes effect. Failure is logged and swallowed (best-effort). The hardcoded service name ("openclaw") is a minor maintainability concern but acceptable given the narrow scope. Uses the existing `docker_compose_recreate()` which validates against `_ALLOWED_CORE_RECREATE_IDS`.

**Minor concern:** If another extension in the future needs the same treatment, this requires code change rather than manifest-driven configuration. Not a blocker.

---

## `_narrow_install_pull_flags` — Pull narrowing filter

**Diff:** Lines +598-+622 (new module-level function)

```python
def _narrow_install_pull_flags(flags: list, service_id: str) -> list:
    ext_roots = (EXTENSIONS_DIR.resolve(), USER_EXTENSIONS_DIR.resolve())
    narrowed: list = []
    i = 0
    while i < len(flags):
        if (flags[i] == "-f" and i + 1 < len(flags)
                and _is_other_ext_compose(flags[i + 1], service_id, ext_roots)):
            i += 2
            continue
        narrowed.append(flags[i])
        i += 1
    return narrowed
```

**Review:** ✅ Correct algorithm. Only removes `-f <path>` pairs where path is inside another extension's directory. Preserves base compose, GPU overlay, and target extension's own fragments. 

**Concern:** `_is_other_ext_compose` resolves paths via `Path.resolve()` which can fail with `OSError` on broken symlinks (caught, returns False). This means a broken symlink to an extension's compose file stays in the flag set rather than being dropped. The PR says "when a path can't be resolved it stays in the list (better to over-pull than silently drop)." This is the conservative choice — acceptable.

---

## `_narrowed_compose_set_resolves` — Validator

**Diff:** Lines +624-+635 (new function)

```python
def _narrowed_compose_set_resolves(narrowed_flags, service_id, cwd, timeout):
    result = subprocess.run(
        ["docker", "compose"] + narrowed_flags + ["config", "--services"],
        cwd=cwd, capture_output=True, text=True, timeout=timeout,
    )
    if result.returncode != 0:
        return False
    return service_id in result.stdout.split()
```

**Review:** ✅ Correct validation. Runs `config --services` which parses compose without executing, checks exit code and service presence. Catches `OSError` and `SubprocessError` → returns False.

**Concern:** Timeout is hardcoded to 30s in the call site but passed as parameter. The docstring says "matches `resolve_compose_flags`'s subprocess" — but `resolve_compose_flags` uses 30s for bash script execution while `config --services` should complete in milliseconds. 30s is generous but safe.

---

## Wire-up in `_handle_install._run_install`

**Diff:** After line 1299 (main), replaces pull step

```python
narrowed = _narrow_install_pull_flags(flags, service_id)
if narrowed != flags and _narrowed_compose_set_resolves(
    narrowed, service_id, str(INSTALL_DIR), 30,
):
    pull_flags = narrowed
else:
    pull_flags = flags
```

**Review:** ✅ Correct logic. Short-circuit when `narrowed == flags` (single-extension installs skip validator). Falls back to full set when validation fails. `up -d` step still uses full `flags` so `depends_on` resolves.

---

## `stderr[:N]` → `stderr[-N:]` (three sites)

**Diff:** Lines ~1299, ~1350, ~1350 (in PR numbering)

**Review:** ✅ Correct fix. Docker Compose stderr structure:
```
[Pull preamble - layer digests, status lines...]
[... many lines of progress output ...]
ERROR: actual error message here ← what operators need
```
Tail-truncation captures the actual error. The change is semantically correct for all three sites.

---

## `_recreate_llama_server` — Add raise on failure

**Diff:** After line 2500 (main)

```python
# OLD:
if result.returncode != 0:
    logger.error("Failed to create llama-server: %s", result.stderr)
else:
    logger.info("llama-server container created successfully")

# NEW:
if result.returncode != 0:
    logger.error("Failed to create llama-server: %s", result.stderr)
    raise RuntimeError(f"docker run failed: {result.stderr[-500:]}")
logger.info("llama-server container created successfully")
```

**Review:** ⚠️ **BEHAVIOR CHANGE requiring verification.** 

The function is called from `_do_model_activate()` which has an outer try/except that catches exceptions and returns a 500 response. However, the ROLLBACK path at line ~2151 calls `_recreate_llama_server(rollback_env)` — if this raises during rollback, the rollback itself fails and the exception propagates up. Let me verify the call context.

Looking at `_do_model_activate`:
- Line 2037: `_recreate_llama_server(env, override_image=override_image)` — in primary activation path
- Line 2151: `_recreate_llama_server(rollback_env)` — in rollback after failed activation

Both are within try/finally blocks in `_handle_model_activate`. The `RuntimeError` will be caught by the outer handler and surfaced as 500. **This is acceptable** but changes error semantics — previously the caller would see a "success" response even though llama-server wasn't recreated; now it gets a proper 500. This is the intended improvement (no more silent failures leading to 5-minute health-check hang).

---

## `_write_model_status` — Log OSError

**Diff:** After line 2505 (main)

```python
# OLD: except OSError: pass
# NEW: except OSError as e: logger.warning("Failed to write model status to %s: %s", path, e)
```

**Review:** ✅ Low-risk improvement. Behavior preserved (doesn't raise), just adds journal visibility for disk-full or permission issues.

---

## `_handle_model_download` — catalog_ok sentinel

**Diff:** After line 1652 (main)

```python
+        catalog_ok = False
         if library_path.exists():
             try:
                 lib = json.loads(library_path.read_text(encoding="utf-8"))
+                catalog_ok = True
```

And later:
```python
+        if not catalog_ok:
+            json_response(self, 500, {"error": "Model catalog unavailable"})
+            return
         if not allowed:
             json_response(self, 403, {"error": "Model not in library catalog"})
```

**Review:** ✅ Correct separation of error classes. Missing/unreadable catalog → 500 "Model catalog unavailable". Catalog exists but model not found → 403 "Model not in library catalog". This prevents operators from seeing false policy denials when the real issue is a broken install.

**Concern:** On a fresh install where `model-library.json` hasn't been created yet, ALL model downloads will fail with 500. The PR documents this as expected — "a missing or unreadable config/model-library.json now returns a clear 500 rather than a misleading 403." The installer should create the file before the host agent starts accepting downloads, so this is a transient state only.

---

## `_handle_model_list` — Same silent-except fix

**Diff:** After line 1565 (main)

Same pattern — `except (json.JSONDecodeError, OSError): pass` → `logger.exception(...) + json_response(500, ...)`. 

**Review:** ⚠️ **Asymmetry noted.** `_handle_model_list` returns 500 for unreadable catalog but the PR description says it should return 200+empty for fresh installs ("browse semantics"). Looking at the diff more carefully:

```python
if library_path.exists():
    try:
        library = json.loads(...).get("models", [])
    except (json.JSONDecodeError, OSError):
-       pass
+       logger.exception("Model library catalog unavailable")
+       json_response(self, 500, {"error": "Model catalog unavailable"})
+       return
```

This means if the catalog EXISTS but is malformed, we get 500. If it doesn't exist, we proceed with empty library (200). This matches the described asymmetry — the 500 only fires when the file exists but is corrupt. **Correct behavior.**

---

## `_handle_extension_sync_config` — Restored endpoint

**Diff:** ~115 lines (restored from main)

**Review:** ✅ This is a restoration of functionality lost during refactoring. The code is security-conscious:
- Symlink rejection in config/ tree (prevents path traversal via symlink dereference)
- Path-traversal guard: `target.is_relative_to(install_config)` 
- Only copies `<ext>/config/<sid>/` → `INSTALL_DIR/config/<sid>/` (own-tree-only contract)
- Out-of-scope siblings logged and reported in response
- Lock-based concurrency control via `_service_locks`

**Note:** The `.sh` chmod logic sets execute bits on all `.sh` files in the synced tree. This is appropriate for extension config scripts.

---

## Test Changes

**Diff:** `test_host_agent.py`, +170 lines

Three new test classes:
1. `TestNarrowInstallPullFlags` (3 tests) — filter correctness
2. `TestNarrowedComposeSetResolves` (4 tests) — validator correctness  
3. `TestInstallPullFallsBackOnUnresolvedNarrow` (2 tests) — wire-up verification

**Review:** Tests use monkeypatching for module-level constants (`INSTALL_DIR`, `EXTENSIONS_DIR`, `USER_EXTENSIONS_DIR`). The fallback tests use source-code inspection (`inspect.getsource()`) to verify function references exist — this is fragile but matches the existing `TestInstallStartCommandNoDeps` convention in this file.

**Concern:** The `_SubprocessResult` mock class is a minimal stand-in for `subprocess.CompletedProcess`. It works for the test cases but wouldn't catch attribute-access bugs in production code that accesses other attributes of `CompletedProcess`. **Low risk — the actual function only accesses `.returncode`, `.stdout`, and `.stderr`.**

---

## Overall Assessment

All seven fixes are correct in isolation. The dependency-aware fallback is properly designed. Test coverage is reasonable for the new logic paths. The main concern is the **merge conflict** with main — the PR cannot be merged without rebasing.
