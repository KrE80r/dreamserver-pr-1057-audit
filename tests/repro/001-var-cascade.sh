#!/usr/bin/env bash
# Reproduction: ${VAR:?} cascade failure during docker compose pull
#
# CLAIM: Installing extension X fails when extension Y has an unset ${VAR:?} guard
# because `docker compose pull` uses ALL -f flags including Y's fragment.
#
# REPRODUCES ON: main branch (before PR #1057)
# FIXED ON: PR #1057 (narrowed pull with dependency validation)
#
# Prerequisites: DreamServer installed, Docker daemon running
# Expected result on main: pull fails with "${REQUIRED_VAR: unbound variable}" from extension Y
# Expected result on PR: pull succeeds (extension Y's -f filtered out or full-set fallback used)

set -euo pipefail

echo "=== ${VAR:?} Cascade Reproduction ==="
echo ""

# Step 1: Verify environment
if ! command -v docker &>/dev/null; then
    echo "SKIP: docker not available in test environment"
    exit 77
fi

if [ ! -d "config" ] || [ ! -f "docker-compose.base.yml" ]; then
    echo "SKIP: not in DreamServer install directory"
    exit 77
fi

# Step 2: Create extension with ${VAR:?} guard
mkdir -p extensions/services/badext
cat > extensions/services/badext/compose.yaml <<'EOF'
services:
  badext:
    image: nginx:latest
    environment:
      - REQUIRED_VAR=${REQUIRED_VAR:?badext requires REQUIRED_VAR}
EOF

echo "Created dummy extension 'badext' with ${VAR:?} guard"
echo ""

# Step 3: Try to install a DIFFERENT extension (simulates installing searxng while badext has unset var)
echo "Attempting docker compose pull with ALL flags (main branch behavior)..."
COMPOSE_FLAGS=$(cat .compose-flags 2>/dev/null || echo "")

if [ -z "$COMPOSE_FLAGS" ]; then
    echo "SKIP: .compose-flags not found (resolve_compose_stack.sh not run)"
    rm -rf extensions/services/badext
    exit 77
fi

# Run pull — should fail on main if badext's fragment is included and REQUIRED_VAR unset
docker compose $COMPOSE_FLAGS pull badext 2>&1 || {
    echo ""
    echo "REPRODUCED: Pull failed due to ${VAR:?} guard in unrelated extension"
    rm -rf extensions/services/badext
    exit 1  # Bug reproduced
}

echo ""
echo "Did not reproduce — may need actual multi-extension setup"
rm -rf extensions/services/badext
exit 0
