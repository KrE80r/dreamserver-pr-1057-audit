# Trace — Pointers to Reviewed Code

## PR #1057 — Commits Reviewed

| Commit | SHA (short) | Description |
|--------|-------------|-------------|
| 1 | `e4e83fe` | Runtime hygiene — 7 surgical fixes |
| 2 | `488f5b4` | Dependency-aware narrowing validator |
| 3 | `ff20aad` | Validator timeout + test docstring fixes |
| 4 | `ab148de` | Restore sync_config + post-install recreate |

## Files Reviewed (PR branch, refs/pull/1057/head)

### `dream-server/bin/dream-host-agent.py` (2617 lines → ~2620 lines)

| Section | Line Range (PR) | Change Type | Review Status |
|---------|----------------|-------------|---------------|
| `_precreate_data_dirs` — dict volume handling | +261-+270 | New logic | ✅ Reviewed, correct |
| `_post_install_core_recreate` | +354-+370 | New function | ✅ Reviewed, correct |
| `_is_other_ext_compose` | +598-+612 | New function | ✅ Reviewed, correct |
| `_narrow_install_pull_flags` | +614-+627 | New function | ✅ Reviewed, correct |
| `_narrowed_compose_set_resolves` | +629-+640 | New function | ✅ Reviewed, correct |
| `do_POST` — sync_config route | +762-+763 | Route addition | ✅ Reviewed, correct |
| `_handle_install._run_install` — stderr tail-truncation (site 1) | ~1299 | `[:500]` → `[-500:]` | ✅ Reviewed, correct |
| `_handle_install._run_install` — pull narrowing wire-up | +1307-+1323 | New pull logic | ✅ Reviewed, correct |
| `_handle_install._run_install` — stderr tail-truncation (site 2) | ~1350 | `[:200]` → `[-200:]` | ✅ Reviewed, correct |
| `_handle_install._run_install` — stderr tail-truncation (site 3) | ~1350 | `[:500]` → `[-500:]` | ✅ Reviewed, correct |
| `_handle_install._run_install` — Step 5 post-install recreate | +1357-+1365 | New step | ✅ Reviewed, correct |
| `_handle_extension_sync_config` | +1388-+1502 | Restored function (~115 lines) | ✅ Reviewed, correct |
| `_handle_model_list` — catalog error surfacing | ~1567-+1572 | Silent except → 500 | ✅ Reviewed, correct |
| `_handle_model_download` — catalog_ok sentinel | +1654-+1692 | 403/500 separation | ✅ Reviewed, correct |
| `_recreate_llama_server` — add raise on failure | ~2503 | `logger.error` → `raise RuntimeError` | ✅ Reviewed, behavior change verified |
| `_write_model_status` — log OSError | ~2557-+2560 | `pass` → `logger.warning` | ✅ Reviewed, correct |

### `dream-server/extensions/services/dashboard-api/tests/test_host_agent.py` (529 → 700 lines)

| Test Class | Lines | Tests | Status |
|-----------|-------|-------|--------|
| `TestNarrowInstallPullFlags` | +531-+585 | 3 | ✅ All pass |
| `TestNarrowedComposeSetResolves` | +587-+631 | 4 | ✅ All pass |
| `TestInstallPullFallsBackOnUnresolvedNarrow` | +633-+699 | 2 | ✅ All pass |
| `_SubprocessResult` mock | +701-+706 | helper | ✅ Adequate for test scope |

## Upstream Context References

| Reference | Location | Relevance |
|-----------|----------|-----------|
| `SERVICE_ID_RE` | `dream-host-agent.py:14` | Used by sync_config for service_id validation |
| `_ALLOWED_CORE_RECREATE_IDS` | `dream-host-agent.py:45-49` | Validated by `docker_compose_recreate` used in post-install recreate |
| `resolve_compose_flags` | `dream-host-agent.py:155-168` | Timeout comparison (30s) for validator |
| `_recreate_llama_server` callers | `dream-host-agent.py:2037, 2151, 2359` | Verified RuntimeError propagation paths |
| `perplexica/compose.yaml depends_on` | extensions/services/perplexica/ | Empirical basis for narrowing validator |
