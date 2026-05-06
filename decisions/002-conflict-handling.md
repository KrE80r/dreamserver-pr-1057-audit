# ADR-002: Handling Merge Conflicts in Audit

## Context

PR #1057 is currently CONFLICTING with main. A merge simulation produced conflicts in both modified files. The maintainer approved the substance but flagged the conflict as blocking.

## Decision

Audit the PR as-is (on its branch), noting that a rebase onto current main is required before merge. The sync_config and post-install recreate features are already in main, so the restoration commit (ab148de) becomes a no-op after rebase.

## Rationale

- The audit evaluates the PR's code quality, not its Git hygiene
- The maintainer already approved the substance and requested rebase
- The conflict is mechanical (code evolved on main while PR was open)
- Post-rebase, the effective diff would be smaller (sync_config/post-recreate already in main)

## Consequences

- Verdict is REVISE (not MERGE) primarily due to conflict requiring rebase
- After rebase, the remaining changes are the 7 surgical fixes + tests
- The actual code quality review would support MERGE after clean rebase
