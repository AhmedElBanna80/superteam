#!/usr/bin/env bash
# tests/model-overrides.sh
# Tests for hooks/apply-overrides.sh — model override persistence (issue #39).
#
# What it does:
#   1. Creates a fake plugin cache with superteam-*.md files (default models).
#   2. Writes a config.json with custom model overrides.
#   3. Runs hooks/apply-overrides.sh pointing at the fake cache.
#   4. Asserts each agent file now contains the correct model: line.
#   5. Runs again (idempotency check) — files must not change.
#
# Run: bash tests/model-overrides.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOK="${SCRIPT_DIR}/../hooks/apply-overrides.sh"

pass=0
fail=0

# ── helpers ────────────────────────────────────────────────────────────────
assert_contains() {
    local label="$1" needle="$2" file="$3"
    if grep -qF "$needle" "$file" 2>/dev/null; then
        echo "  PASS: $label"
        ((pass++))
    else
        echo "  FAIL: $label"
        echo "    expected '$needle' in $file"
        echo "    actual model line: $(grep '^model:' "$file" 2>/dev/null || echo '(not found)')"
        ((fail++))
    fi
}

assert_exit_ok() {
    local label="$1" code="$2"
    if [[ "$code" -eq 0 ]]; then
        echo "  PASS: $label"
        ((pass++))
    else
        echo "  FAIL: $label (exit $code)"
        ((fail++))
    fi
}

# ── setup temp dirs ────────────────────────────────────────────────────────
TMPDIR_ROOT=$(mktemp -d)
trap 'rm -rf "$TMPDIR_ROOT"' EXIT

FAKE_CACHE="$TMPDIR_ROOT/plugin-cache"
FAKE_CONFIG_DIR="$TMPDIR_ROOT/superteam-config"
mkdir -p "$FAKE_CACHE" "$FAKE_CONFIG_DIR"

# Stub agent files with an existing (default) model
for role in planner implementer spec-reviewer code-reviewer; do
    cat > "$FAKE_CACHE/superteam-${role}.md" <<EOF
---
name: superteam-${role}
model: claude-sonnet-4-6
description: fake ${role} agent for testing
---
# ${role}
EOF
done

# Write config.json with custom overrides
cat > "$FAKE_CONFIG_DIR/config.json" <<EOF
{
  "version": "1",
  "multiplexer": "tmux",
  "layout": "flat",
  "models": {
    "superteam-planner":      "claude-opus-4-7",
    "superteam-implementer":  "claude-sonnet-4-6",
    "superteam-spec-reviewer":"claude-haiku-4-5-20251001",
    "superteam-code-reviewer":"claude-opus-4-7"
  }
}
EOF

echo "=== model-overrides: testing hooks/apply-overrides.sh ==="

# ── Test 1: hook script exists and is executable ───────────────────────────
echo ""
echo "-- 1. hook exists"
if [[ -f "$HOOK" ]]; then
    echo "  PASS: apply-overrides.sh exists"
    ((pass++))
else
    echo "  FAIL: apply-overrides.sh not found at $HOOK"
    ((fail++))
fi

# ── Test 2: hook runs without error ────────────────────────────────────────
echo ""
echo "-- 2. hook exits 0"
SUPERTEAM_CONFIG_DIR="$FAKE_CONFIG_DIR" \
SUPERTEAM_AGENT_BASE="$FAKE_CACHE" \
    bash "$HOOK" 2>&1
exit_code=$?
assert_exit_ok "hook exits 0" "$exit_code"

# ── Test 3: planner model updated ──────────────────────────────────────────
echo ""
echo "-- 3. model: lines updated in agent files"
assert_contains "planner → claude-opus-4-7" \
    "model: claude-opus-4-7" \
    "$FAKE_CACHE/superteam-planner.md"

assert_contains "implementer → claude-sonnet-4-6" \
    "model: claude-sonnet-4-6" \
    "$FAKE_CACHE/superteam-implementer.md"

assert_contains "spec-reviewer → claude-haiku-4-5-20251001" \
    "model: claude-haiku-4-5-20251001" \
    "$FAKE_CACHE/superteam-spec-reviewer.md"

assert_contains "code-reviewer → claude-opus-4-7" \
    "model: claude-opus-4-7" \
    "$FAKE_CACHE/superteam-code-reviewer.md"

# ── Test 4: idempotency — running twice produces same result ───────────────
echo ""
echo "-- 4. idempotency"
SUPERTEAM_CONFIG_DIR="$FAKE_CONFIG_DIR" \
SUPERTEAM_AGENT_BASE="$FAKE_CACHE" \
    bash "$HOOK" 2>&1
exit_code=$?
assert_exit_ok "second run exits 0" "$exit_code"

assert_contains "planner still correct after 2nd run" \
    "model: claude-opus-4-7" \
    "$FAKE_CACHE/superteam-planner.md"

# ── Test 5: 'keep' value means skip that agent ────────────────────────────
echo ""
echo "-- 5. 'keep' value skips the agent"

# Write implementer as a different model first
sed -i.bak 's/^model: .*/model: claude-haiku-4-5-20251001/' \
    "$FAKE_CACHE/superteam-implementer.md"

# Config with 'keep' for implementer
cat > "$FAKE_CONFIG_DIR/config.json" <<EOF
{
  "version": "1",
  "models": {
    "superteam-planner":      "claude-opus-4-7",
    "superteam-implementer":  "keep",
    "superteam-spec-reviewer":"claude-sonnet-4-6",
    "superteam-code-reviewer":"claude-sonnet-4-6"
  }
}
EOF

SUPERTEAM_CONFIG_DIR="$FAKE_CONFIG_DIR" \
SUPERTEAM_AGENT_BASE="$FAKE_CACHE" \
    bash "$HOOK" 2>&1

assert_contains "implementer kept as haiku (not overridden)" \
    "model: claude-haiku-4-5-20251001" \
    "$FAKE_CACHE/superteam-implementer.md"

# ── Test 6: missing config.json → hook exits 0 silently ───────────────────
echo ""
echo "-- 6. no config.json → exits 0 (no-op)"
SUPERTEAM_CONFIG_DIR="$TMPDIR_ROOT/nonexistent" \
SUPERTEAM_AGENT_BASE="$FAKE_CACHE" \
    bash "$HOOK" 2>&1
exit_code=$?
assert_exit_ok "no config exits 0" "$exit_code"

# ── Test 7: setup.md documents model persistence to config.json ────────────
echo ""
echo "-- 7. setup.md documents survival across plugin updates"
SETUP_MD="$SCRIPT_DIR/../commands/setup.md"
if grep -q 'apply-overrides\|survive.*plugin\|plugin.*update.*reset\|apply_overrides\|applyOverrides\|apply overrides' "$SETUP_MD"; then
    echo "  PASS: setup.md references override persistence"
    ((pass++))
else
    echo "  FAIL: setup.md does not reference apply-overrides or plugin-update survival"
    ((fail++))
fi

# ── Test 8: README documents override survival ────────────────────────────
echo ""
echo "-- 8. README documents that overrides survive plugin updates"
README="$SCRIPT_DIR/../README.md"
if grep -qi 'override.*surviv\|surviv.*override\|apply-overrides\|plugin update.*reset\|reset.*plugin' "$README"; then
    echo "  PASS: README references override survival"
    ((pass++))
else
    echo "  FAIL: README does not document that overrides survive plugin updates"
    ((fail++))
fi

# ── summary ────────────────────────────────────────────────────────────────
echo ""
echo "Results: $pass passing, $fail failing"
if [[ "$fail" -gt 0 ]]; then
    echo "FAILED"
    exit 1
else
    echo "PASSED"
    exit 0
fi
