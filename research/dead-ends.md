# Dead Ends

## Investigation 1: Reproducing `${VAR:?}` cascade failure on main

**Hypothesis:** Installing an extension with unset env vars in another extension's compose will fail the pull step on main.

**Approach:** Would need a full Docker environment with DreamServer installed, two extensions where one has `${REQUIRED_VAR:?error}` and the other doesn't set it.

**Result:** SKIPPED — Docker daemon not available in this test environment. The PR author provides empirical reproduction: `docker compose -f perplexica.yaml config --services` exits 1 with "depends on undefined service searxng". The code logic clearly shows the problem — `resolve_compose_flags()` returns ALL `-f` flags including those with `${VAR:?}` guards.

**Why it matters:** Cannot independently verify the bug exists, but the code analysis confirms the mechanism. The fix is correct even without reproducing.

---

## Investigation 2: Checking if AMD-specific paths are affected by `_recreate_llama_server` raise

**Hypothesis:** The AMD Lemonade path might have different error handling around `_recreate_llama_server`.

**Approach:** Searched for AMD/ROCm-specific wrappers around `_recreate_llama_server` calls.

**Result:** No AMD-specific wrapper found. The three call sites (lines 2037, 2151, 2359) all use the same function regardless of GPU backend. The lemonade.yaml regeneration happens before the recreate call and is independent.

**Conclusion:** ✅ No AMD regression from the raise. Same exception handling applies to all backends.

---

## Investigation 3: Whether the test suite has integration tests for install flow

**Hypothesis:** There might be integration tests that exercise the full install pipeline including pull narrowing.

**Approach:** Checked test directory structure and searched for integration/smoke tests.

**Result:** The test suite uses extensive mocking (`_SubprocessResult`, monkeypatch). No integration tests found that actually call Docker. This is consistent with the project's testing strategy — behavioral correctness verified via unit tests and manual end-to-end testing by the author.

**Conclusion:** ✅ Test coverage is appropriate for the project's testing model. The new 9 tests cover the new code paths at unit level. Integration testing requires Docker which is outside the CI scope.
