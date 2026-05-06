# Verdict: REVISE

**Reason:** Rebase required to resolve merge conflicts with current `main`. Code quality is sound; after clean rebase, this PR is merge-ready.

---

## Detailed Verdict

### Primary Reason for Revise: Merge Conflicts

The PR currently conflicts with `main` in both modified files:
- `dream-server/bin/dream-host-agent.py`
- `dream-server/extensions/services/dashboard-api/tests/test_host_agent.py`

A merge simulation (`git merge 97906f8a refs/pull/1057/head --no-commit`) produces `CONFLICT (content)` in both files. The maintainer (@Lightheartdevs) confirmed this in comments on 2026-05-02 and explicitly requested rebase.

**Action Required:** Rebase onto current `main`. After rebase, the sync_config and post-install recreate restoration (commit ab148de) becomes a no-op since these features are already in main. The remaining effective changes are the 7 surgical fixes + 9 tests.

### Secondary Assessment: Code Quality (MERGE-ready post-rebase)

All seven fixes are correct and well-designed:

| Fix | Correctness | Risk | Notes |
|-----|------------|------|-------|
| 1. Pull narrowing | ✅ Correct | Low | Fallback to full set prevents regression |
| 2. Dependency validator | ✅ Correct | Low | `config --services` validation is lightweight |
| 3. stderr tail-truncation (×3) | ✅ Correct | Negligible | Pure diagnostic improvement |
| 4. _write_model_status OSError log | ✅ Correct | Negligible | Behavior preserved, adds journal visibility |
| 5. _recreate_llama_server raise | ✅ Correct | Medium | Changes error semantics; caller handles exception properly |
| 6. HTTP 403/500 separation | ✅ Correct | Low | Well-documented behavior change |
| 7. Long-form volume handling | ✅ Correct | Low | Handles edge cases correctly |
| 8. sync_config restore | ✅ Correct (already in main) | N/A | No-op after rebase |

### Test Results

- **py_compile:** PASS on both branches
- **Unit tests:** 47/49 PASS on PR branch (2 failures are pre-existing FastAPI/Pydantic incompatibility)
- **New tests:** 9/9 PASS — cover all new code paths
- **Linting:** No new warnings introduced (PR has fewer E501 warnings than main: 1303 vs 1312)

### AMD Compatibility Assessment

**No AMD regression risk.** The PR touches no ROCm-specific code paths:
- `_precreate_data_dirs` handles all volume formats generically
- `_recreate_llama_server` raise affects all GPU backends equally
- Pull narrowing is compose-level, backend-agnostic
- stderr truncation changes are universal

The lemonade.yaml regeneration path (AMD-specific, in `_do_model_activate`) is not modified by this PR.

### Risk Scoring

| Axis | Score (1-5) | Justification |
|------|------------|---------------|
| Surface Area | 3 | 7 fixes across install, model, data dirs, core recreate |
| Test Coverage | 2 | New functions well-tested; existing behavior changes are straightforward |
| Reversibility | 2 | Localized fixes, independent commits |
| Blast Radius | 3 | _recreate_llama_server raise most impactful; others are diagnostic |
| Contributor Track Record | 1 | @yasinBursali: 10+ merged PRs, deep codebase familiarity |

**Overall Risk: Medium-Low** — Defensive improvements with fallback mechanisms.

### Bounty Classification

**Claimed Tier:** Not explicitly stated in PR description.

**Assessed Tier:** **Medium ($150)** — Seven distinct fixes across multiple handlers, 503+ lines changed, 9 new tests, empirical bug reproduction, and maintainer-reviewed audit follow-up. Exceeds Small scope but doesn't reach Large complexity.

### Maintainer Review History

1. **@Lightheartdevs** requested dependency awareness for pull narrowing → Implemented via validator commit
2. **@Lightheartdevs** re-audited after follow-up → Approved substance
3. **@Lightheartdevs** flagged CONFLICTING status → Awaiting rebase

The PR has effectively been approved pending mechanical conflict resolution.

---

## Recommendation

**REVISE** with the following specific action:

1. **Rebase** `fix/host-agent-runtime-hygiene` onto current `main`
2. After rebase, drop commit ab148de (sync_config/post-recreate restore) as those features are already in main
3. Verify tests pass on rebased branch
4. Submit for merge

After these steps, the verdict would change to **MERGE**. The code quality, test coverage, and maintainer review all support merging once conflicts are resolved.

---

## Reject/Revise/Merge Reason Classification

This is a **Revise for small fixes** — the code itself is correct and well-tested. The revision needed is purely mechanical (Git rebase to resolve conflicts). No architectural changes, missing tests, or correctness issues require substantive rework.
