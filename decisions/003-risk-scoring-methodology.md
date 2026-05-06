# ADR-003: Risk Scoring Methodology

## Context

The audit requires explicit risk scoring along documented axes. This ADR defines the methodology.

## Decision

Score each axis on a 1-5 scale (1 = lowest risk, 5 = highest risk):

| Axis | Definition | Score | Justification |
|------|-----------|-------|---------------|
| **Surface Area** | Number of distinct code paths touched | 3 | 7 distinct fixes across install flow, model management, data dirs, and core recreate. All in single file but touching multiple handlers. |
| **Test Coverage** | % of changed lines covered by tests | 2 | New functions have dedicated unit tests (9 tests). Existing behavior changes (stderr truncation, raise in _recreate_llama_server) are harder to test without Docker mock infrastructure but logic is straightforward. |
| **Reversibility** | Ease of reverting if wrong | 2 | Each fix is localized (independent commits). Revert any single fix without affecting others. The raise in _recreate_llama_server is the most impactful revert. |
| **Blast Radius** | Impact if a fix is wrong | 3 | `_recreate_llama_server` raise could break model activation on WSL2/Linux if Docker fails in unexpected ways. stderr truncation change affects error messages only. Pull narrowing fallback prevents regressions. |
| **Contributor Track Record** | Author's history with project | 1 | @yasinBursali has numerous merged PRs (#1003-#1049, #1022-#1034) showing deep familiarity with codebase. This is their 10+ PR to the project. |

**Overall Risk Score:** Medium (weighted average ~2.2/5)

## Rationale

- Changes are defensive improvements (better error messages, more explicit error codes)
- Fallback mechanisms prevent regressions (full flag set fallback for pull narrowing)
- Contributor has demonstrated track record
- Main risk is behavioral change in error handling (raise vs log), which is well-scoped
