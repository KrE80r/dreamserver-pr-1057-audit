#!/usr/bin/env bash
# Reproduction: stderr[:500] head-truncation drops Docker diagnostics
#
# CLAIM: Docker puts actual error messages at the END of stderr, after layer-pull preamble.
# The old code used result.stderr[:500] which captures preamble but misses the error.
# PR changes to result.stderr[-500:] to capture the tail where errors live.
#
# REPRODUCES ON: main branch
# FIXED ON: PR #1057

set -euo pipefail

echo "=== stderr Head vs Tail Truncation Reproduction ==="
echo ""

if ! command -v docker &>/dev/null; then
    echo "SKIP: docker not available in test environment"
    exit 77
fi

# Run a pull that will fail (nonexistent image) to see stderr structure
TEMPFILE=$(mktemp)
docker pull registry.internal.invalid/nonexistent-image:latest 2>"$TEMPFILE" || true

LINES=$(wc -l < "$TEMPFILE")
SIZE=$(wc -c < "$TEMPFILE")

echo "stderr from failed docker pull:"
echo "  Lines: $LINES"
echo "  Bytes: $SIZE"
echo ""

if [ "$SIZE" -gt 500 ]; then
    echo "HEAD slice (old code, [:500]):"
    head -c 500 "$TEMPFILE" | sed 's/^/  /'
    echo ""
    echo ""
    echo "TAIL slice (PR code, [-500:]):"
    tail -c 500 "$TEMPFILE" | sed 's/^/  /'
    echo ""
    echo ""
    echo "ANALYSIS: If the tail contains error keywords not in the head,"
    echo "the PR fix correctly captures diagnostic information."
else
    echo "OUTPUT TOO SHORT (<500 bytes) — truncation behavior not visible"
    cat "$TEMPFILE"
fi

rm -f "$TEMPFILE"
echo ""
echo "DONE"
