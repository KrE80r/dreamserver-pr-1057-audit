# ADR-001: Test Environment Constraints

## Context

The audit requires running code tests on both main and PR branches. Docker is not available in the test environment, so integration tests requiring actual Docker operations cannot be run.

## Decision

Run available unit tests (which use mocking) and document Docker integration tests as SKIPPED with justification. The PR author's empirical testing on macOS Apple Silicon is accepted as evidence for integration correctness, cross-referenced against the code analysis.

## Rationale

- Unit tests cover all new code paths with mocks
- The PR changes don't introduce new Docker commands — they modify error handling and flag filtering logic
- Docker integration would require full DreamServer installation which exceeds scope of this audit
- Skipping silently is prohibited by the audit rules; explicit skip with justification complies

## Consequences

- Cannot independently verify the `${VAR:?}` cascade bug or its fix
- Cannot verify live install flow end-to-end
- Test results reflect unit-level correctness only
- Verdict relies on code analysis + unit tests + author's empirical claims
