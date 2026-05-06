# Summary of PR #1057

**Title:** `fix(host-agent): runtime hygiene — narrow pull, surface failures, normalize bind volumes`

**Author:** Yasin Bursali (@yasinBursali), co-authored by Claude Opus 4.7 / Sonnet 4.6

**Target Branch:** `main` (currently CONFLICTING — cannot merge without rebase)

**State:** OPEN (created 2026-04-26, last updated 2026-05-03)

**Files Changed:** 2 files, +503 additions, −13 deletions
- `dream-server/bin/dream-host-agent.py` (+346 −13)
- `dream-server/extensions/services/dashboard-api/tests/test_host_agent.py` (+170 new tests)

## What the PR does (in my words)

This PR makes seven surgical fixes to the DreamServer host agent (`dream-host-agent.py`), the HTTP service that mediates between the dashboard API and Docker:

### 1. Narrow `docker compose pull` to avoid `${VAR:?}` cascade failures
When installing an extension, the current code runs `docker compose pull` with ALL compose flags (all extensions' fragments). If any unrelated extension has an unset `${VAR:?}` guard, the pull for the target extension fails. The fix filters out `-f` entries pointing at OTHER extensions while keeping base/GPU/target fragments.

### 2. Dependency-aware fallback for narrowed pull
After a maintainer review flagged that narrowing can drop dependency services (e.g., perplexica depends on searxng), follow-up commits added `_narrowed_compose_set_resolves()` which validates the narrowed set via `docker compose config --services`. If validation fails, it falls back to the full flag set.

### 3. Fix `stderr[:N]` head-truncation to tail-truncation `stderr[-N:]`
At three sites in `_handle_install`, Docker errors live at the END of stderr (after layer-pull preamble). The old head-slice was hiding actual error text. Flipped to tail-slice at all three sites.

### 4. Surface `_write_model_status` OSError instead of swallowing silently
Changed `except OSError: pass` → `logger.warning(...)` so disk-full or permission errors are journal-visible while preserving non-raising behavior (activate flow continues).

### 5. Make `_recreate_llama_server` raise on docker-run failure
Changed from `logger.error` + fall-through to `raise RuntimeError(...)` with tail-truncated stderr. This prevents a 5-minute health-check hang when docker run fails. Affects Windows/WSL2 (primary path) and Linux native fallback (when `.compose-flags` missing).

### 6. Separate HTTP 403 vs 500 in model-library validation
Previously, a missing/unreadable `model-library.json` returned the same HTTP 403 as a genuine policy denial. Now returns HTTP 500 ("Model catalog unavailable") for catalog issues, reserving 403 strictly for "model not allowed." Same fix applied to `_handle_model_list`.

### 7. Handle long-form Compose volumes and skip non-pre-expanded paths in `_precreate_data_dirs`
The old `str(vol).split(":")[0]` breaks on dict-form volumes `{type: bind, source: ./foo, target: /bar}`. Fix extracts `vol.get("source")` for dicts and skips paths starting with `~`, `$`, `` ` ``, `\` that compose doesn't pre-expand.

### 8. Restore accidentally removed features (commit ab148de)
The initial commit accidentally removed two features during refactoring:
- `/v1/extension/sync_config` endpoint and `_handle_extension_sync_config()` handler — copies extension config files into INSTALL_DIR/config/
- `_post_install_core_recreate()` — force-recreates open-webui after openclaw install so overlay env takes effect

These are restored verbatim from upstream/main.

## Commit History

1. **e4e83fe** — Original runtime hygiene changes (7 fixes above)
2. **488f5b4** — Audit follow-up: dependency-aware narrowing with validator
3. **ff20aad** — Tighten validator timeout (600s→30s), honest test docstrings
4. **ab148de** — Restore sync_config endpoint and post-install openclaw recreate (accidentally removed in original commit)

## Bounty Classification
The PR does not explicitly state a bounty tier. Given the scope (7 distinct fixes across multiple code paths, 503+ lines changed, new tests), this appears to be at least a **Medium ($150)** bounty submission, potentially Large ($400) given the breadth of changes and the restoration commit.
