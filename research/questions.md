# Questions Log

## Q1: Does `_recreate_llama_server` raise properly propagate through callers?

**Question:** The PR changes `_recreate_llama_server` from `logger.error` + fall-through to `raise RuntimeError`. Three call sites exist in `_do_model_activate()` — primary activation, rollback, and bootstrap upgrade. Do all callers handle the exception?

**Investigation:** Read `_do_model_activate()` (lines ~1995-2170 on main). The function is called from `_handle_model_activate()` which wraps it in try/finally for lock release. The outer `_handle_model_activate` handler has implicit exception handling via the HTTP server — uncaught exceptions return 500.

The rollback path at line ~2151 calls `_recreate_llama_server(rollback_env)` after the primary recreate fails. If rollback also raises, both fail, but the exception still propagates to the handler and returns 500 with error message. This is better than silent failure.

**Resolution:** ✅ Verified — all callers are within try/finally blocks that return 500 on unhandled exceptions. The raise is safe and improves observability.

---

## Q2: Is the 30s timeout for `config --services` appropriate?

**Question:** The PR uses 30s timeout for `_narrowed_compose_set_resolves`, matching `resolve_compose_flags`. But `docker compose config --services` should complete in milliseconds.

**Investigation:** Checked `resolve_compose_flags` — it runs `resolve-compose-stack.sh` which does filesystem scans and subprocess calls. That justifies 30s. `config --services` just parses YAML and exits. However, if Docker daemon is hung, any Docker command will block. 30s bounds the hang rather than inheriting `SUBPROCESS_TIMEOUT_START` (600s).

**Resolution:** ✅ 30s is conservative and appropriate. Better to detect a hung daemon in 30s than wait 10 minutes. Matches maintainer's explicit recommendation in review comments.

---

## Q3: What happens on fresh install where model-library.json doesn't exist?

**Question:** The PR changes `_handle_model_download` to return 500 when catalog is missing/unreadable, reserving 403 for genuine policy denial. On fresh install, does this break the UX?

**Investigation:** The PR description explicitly documents this asymmetry: "a missing or unreadable config/model-library.json now returns a clear 500." The installer should create `model-library.json` before the dashboard starts accepting downloads. The `_handle_model_list` handler returns 200+empty for missing catalog (browse semantics), so the dashboard splash still renders.

**Resolution:** ✅ Documented behavior change. Fresh install users will see "Model catalog unavailable" for downloads until the installer completes. This is acceptable — downloading models before the catalog exists would bypass security checks.

---

## Q4: Does the merge conflict prevent the sync_config restoration from being applied?

**Question:** The PR is currently CONFLICTING. Does this mean the sync_config restoration (ab148de) is already in main, making the PR's copy redundant or conflicting?

**Investigation:** Checked main branch — `_handle_extension_sync_config` IS present in main at line ~976. The PR branch apparently diverged before this was added, then restored it in ab148de. The merge conflict likely arises because the surrounding code changed between the PR's base and current main.

**Resolution:** ⚠️ The sync_config and post-install recreate features ARE already in main. The PR's restoration commit (ab148de) was necessary to fix the PR branch but creates merge conflicts because main evolved further. A rebase onto current main would make these lines no-ops (they already exist). The PR author needs to rebase to resolve.

---

## Q5: Is the backtick skip in `_precreate_data_dirs` necessary?

**Question:** The PR skips volume sources starting with `` ` `` (backtick). Docker Compose doesn't treat backticks specially for path expansion.

**Investigation:** Docker Compose supports short-form paths with `~` (home dir), `${VAR}` (env vars), and Windows-style `\\` paths. Backticks are not a recognized expansion pattern in Docker Compose. The PR author may be being overly defensive.

**Resolution:** ✅ Harmless over-caution. Backtick-prefixed paths are extremely unlikely in compose files and skipping them avoids creating garbage directories. No action needed.

---

## Q6: Does `_narrow_install_pull_flags` handle absolute paths correctly?

**Question:** If an extension uses absolute paths for `-f`, does `_is_other_ext_compose` handle them?

**Investigation:** `_is_other_ext_compose` resolves the path via `Path.resolve()` and checks if it's relative to any ext_root. Absolute paths outside ext roots return False (not filtered). Base compose files at absolute paths are preserved. This is correct behavior.

**Resolution:** ✅ Correct — absolute paths not inside ext_roots are never filtered.
