# Diff Analysis

## Claims vs Reality

### Claim 1: Narrow `docker compose pull` ✅ Accurate
**PR says:** "derives a narrow `pull_flags` list by filtering out `-f` entries pointing at OTHER extensions' compose fragments"

**Diff confirms:** `_narrow_install_pull_flags()` (lines +598-+622 in PR) iterates flags, drops `-f <path>` pairs where path resolves inside another extension's directory under `EXTENSIONS_DIR`/`USER_EXTENSIONS_DIR`. Base, GPU overlay, and target extension are preserved.

### Claim 2: Dependency-aware fallback ✅ Accurate  
**PR says:** "validates with `config --services` first; if it doesn't resolve, fall back to the full flag set"

**Diff confirms:** `_narrowed_compose_set_resolves()` (lines +624-+635 in PR) runs `docker compose [narrowed] config --services`, checks exit code 0 AND target service in stdout. Fallback logged at INFO level. Timeout 30s.

### Claim 3: `stderr[:N]` → `stderr[-N:]` at three sites ✅ Accurate
**Diff shows:**
- Line ~1299: `result.stderr[:500]` → `result.stderr[-500:]` (setup hook failure)
- Line ~1350: `pull_result.stderr[:200]` → `pull_result.stderr[-200:]` (pull failure warning)  
- Line ~1350: `start_result.stderr[:500]` → `start_result.stderr[-500:]` (start failure)

All three are tail-truncation. The claim that Docker puts actual errors at end of stderr is correct based on Docker Compose behavior where layer-pull preamble precedes error messages.

### Claim 4: `_write_model_status` OSError logging ✅ Accurate
**Diff shows:** `except OSError: pass` → `except OSError as e: logger.warning(...)` with comment explaining non-raising behavior preserved.

### Claim 5: `_recreate_llama_server` raise ✅ Accurate
**Diff shows:** 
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

**Concern:** This is a behavior change — the function previously returned silently on failure and the caller (model activation flow) had fallback logic. Now it raises, which the outer try/except catches. Need to verify caller handles RuntimeError.

### Claim 6: HTTP 403/500 separation in model-library validation ✅ Accurate
**Diff shows:** `_handle_model_download` adds `catalog_ok = False` sentinel. When catalog is missing/unreadable, returns 500 "Model catalog unavailable". When catalog exists but model not found, returns 403 "Model not in library catalog". Same pattern applied to `_handle_model_list`'s silent except.

### Claim 7: Long-form Compose volume handling ✅ Accurate
**Diff shows:** `_precreate_data_dirs` now checks `isinstance(vol, dict)` → extracts `vol.get("source", "")` for bind type. Skips paths starting with `~`, `$`, `` ` ``, `\`. Non-bind types (named volumes) are skipped with `continue`.

### Claim 8: Restore sync_config + post-install recreate ✅ Accurate
**Diff shows:** 
- New route `/v1/extension/sync_config` → `_handle_extension_sync_config()` (~115 lines)
- New `_post_install_core_recreate(service_id)` function (~15 lines) called in Step 5 of `_run_install`
- Both are present in main and were apparently lost when the PR branch diverged

## Additional Changes Not in PR Description

### None found — the diff appears faithful to the description.

## Omission Analysis

The PR description mentions "Known considerations" about behavior changes. The diff confirms:
- `_handle_model_download` HTTP code change (403→500 for missing catalog) ✅ documented
- Asymmetry between `_handle_model_list` (200+empty) and `_handle_model_download` (500) ✅ documented with rationale

## Conflict Status

**CRITICAL:** The PR is currently CONFLICTING with `main`. A merge simulation produced conflicts in both modified files. The maintainer approved the substance but flagged this as blocking. The restore commit (ab148de) was added specifically to address features accidentally removed, suggesting the author attempted to re-sync but may not have fully rebased.
