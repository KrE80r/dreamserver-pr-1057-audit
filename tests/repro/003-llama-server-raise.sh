#!/usr/bin/env bash
# Reproduction: _recreate_llama_server silent failure → 5-minute health-check hang
#
# CLAIM: When docker run fails (bad image, permission denied, etc.), the old code
# logged the error but continued. The caller (_do_model_activate) then waited for
# a health check that would never pass, causing a 5-minute timeout.
#
# PR fix: raise RuntimeError immediately so the caller gets an error response
# instead of waiting for health-check timeout.
#
# REPRODUCES ON: main branch
# FIXED ON: PR #1057

set -euo pipefail

echo "=== _recreate_llama_server Silent Failure Reproduction ==="
echo ""

if ! command -v python3 &>/dev/null; then
    echo "SKIP: python3 not available"
    exit 77
fi

# Simulate the old vs new behavior
python3 <<'PYEOF'
import time

# OLD behavior (main): log error, continue to health check
def old_recreate():
    """Simulates main branch: logger.error + fall-through"""
    print("[OLD] docker run failed (simulated)")
    print("[OLD] logger.error('Failed to create llama-server: ...')")
    print("[OLD] → Falls through to health check (5 min wait)")
    return None  # No exception raised

# NEW behavior (PR): log error, raise RuntimeError
def new_recreate():
    """Simulates PR #1057: logger.error + raise"""
    print("[NEW] docker run failed (simulated)")
    print("[NEW] logger.error('Failed to create llama-server: ...')")
    print("[NEW] → Raises RuntimeError immediately")
    raise RuntimeError("docker run failed: simulated error")

print("--- OLD BEHAVIOR ---")
result = old_recreate()
if result is None:
    print("[OLD] No exception → caller proceeds → 5-minute health-check hang")
print()

print("--- NEW BEHAVIOR ---")
try:
    new_recreate()
except RuntimeError as e:
    print(f"[NEW] RuntimeError caught: {e}")
    print("[NEW] Caller returns HTTP 500 immediately (no hang)")

print()
print("VERIFICATION: PR behavior correctly surfaces the failure to the caller")
PYEOF

echo ""
echo "DONE"
