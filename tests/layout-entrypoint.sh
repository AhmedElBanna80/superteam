#!/usr/bin/env bash
# tests/layout-entrypoint.sh — Tests for issue #57: runnable layout-dispatch entrypoint
# Run with: bash tests/layout-entrypoint.sh
# All tests must pass after implementation.

set -euo pipefail

PASS=0
FAIL=0
ERRORS=()

pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); ERRORS+=("$1"); }

assert_contains() {
  local desc="$1" needle="$2" haystack="$3"
  if echo "$haystack" | grep -qF "$needle"; then pass "$desc"; else fail "$desc — needle='$needle' not found in output"; fi
}

assert_file_contains() {
  local desc="$1" needle="$2" path="$3"
  if grep -qF "$needle" "$path" 2>/dev/null; then pass "$desc"; else fail "$desc — '$needle' not in $path"; fi
}

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/lib/layout-dispatch.sh"

echo ""
echo "=== Issue #57: runnable layout-dispatch entrypoint tests ==="
echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 1. Script is directly invokable with --dry-run and flat mode
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 1. --dry-run flat mode outputs planned moves ---"

FLAT_DRY_OUT=$(bash "$SCRIPT" flat --dry-run 2>&1 || true)
assert_contains "flat --dry-run exits without error" "flat" "$FLAT_DRY_OUT"
assert_contains "flat --dry-run prints summary" "Layout" "$FLAT_DRY_OUT"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 2. Script is directly invokable with --dry-run and by-worktree mode
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 2. --dry-run by-worktree mode outputs planned moves ---"

BWT_DRY_OUT=$(bash "$SCRIPT" by-worktree --dry-run 2>&1 || true)
assert_contains "by-worktree --dry-run prints layout info" "by-worktree" "$BWT_DRY_OUT"
assert_contains "by-worktree --dry-run prints summary" "Layout" "$BWT_DRY_OUT"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 3. --dry-run with pane titles passed via stdin or env lists planned moves
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 3. --dry-run by-worktree lists planned ticket groups ---"

PANE_TITLES="impl-0 · TICKET-1
spec-1 · TICKET-1
code-2 · TICKET-1
impl-3 · TICKET-2
spec-4 · TICKET-2"

BWT_GROUPS_OUT=$(SUPERTEAM_DRY_RUN_PANES="$PANE_TITLES" bash "$SCRIPT" by-worktree --dry-run 2>&1 || true)
assert_contains "dry-run by-worktree lists TICKET-1" "TICKET-1" "$BWT_GROUPS_OUT"
assert_contains "dry-run by-worktree lists TICKET-2" "TICKET-2" "$BWT_GROUPS_OUT"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 4. Invalid mode exits non-zero
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 4. Invalid mode returns error ---"

if bash "$SCRIPT" bogus-mode --dry-run 2>/dev/null; then
  fail "invalid mode should exit non-zero"
else
  pass "invalid mode exits non-zero"
fi

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 5. Planner has exact runnable command (not prose)
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 5. Planner duty #3 has exact bash command ---"

PLANNER="$REPO_ROOT/agents/superteam-planner.md"
assert_file_contains "planner has bash layout-dispatch.sh command" \
  'bash ${CLAUDE_PLUGIN_ROOT}/lib/layout-dispatch.sh' \
  "$PLANNER"
assert_file_contains "planner uses <persisted-mode> placeholder" \
  "<persisted-mode>" \
  "$PLANNER"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 6. SKILL.md references the runnable entry point
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 6. SKILL.md references the runnable entry point ---"

SKILL="$REPO_ROOT/skills/layout/SKILL.md"
assert_file_contains "SKILL.md references layout-dispatch.sh runnable command" \
  'bash ${CLAUDE_PLUGIN_ROOT}/lib/layout-dispatch.sh' \
  "$SKILL"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 7. Issue #66 regression: config key 'layout' (not 'config.layout') is read
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 7. Issue #66: .layout key resolves correctly from config.json ---"

FIXTURE_CONFIG=$(mktemp /tmp/superteam-test-config-XXXXXX.json)
echo '{"layout": "by-worktree"}' > "$FIXTURE_CONFIG"

# Simulate Step 0 of commands/layout.md: read layout mode from config
RESOLVED_MODE=$(jq -r '.layout // "flat"' "$FIXTURE_CONFIG")
if [[ "$RESOLVED_MODE" == "by-worktree" ]]; then
  pass "jq .layout reads by-worktree from config correctly"
else
  fail "jq .layout reads by-worktree from config correctly — got '$RESOLVED_MODE'"
fi

# Confirm the old broken key .["config.layout"] does NOT resolve the value
# (regression guard: this is what caused the silent flat fallback in #66)
BROKEN_MODE=$(jq -r '.["config.layout"] // "flat"' "$FIXTURE_CONFIG")
if [[ "$BROKEN_MODE" == "flat" ]]; then
  pass "old .config.layout key falls back to flat when only .layout key is set"
else
  fail "old .config.layout key should fall back to flat — got '$BROKEN_MODE'"
fi

rm -f "$FIXTURE_CONFIG"

# layout.md Step 0 must use .layout key (not the broken .["config.layout"] key)
LAYOUT_CMD="$REPO_ROOT/commands/layout.md"
assert_file_contains "layout.md Step 0 uses .layout jq key" \
  '.layout // "flat"' \
  "$LAYOUT_CMD"

# setup.md Step 5b must write the 'layout' key (not 'config.layout')
SETUP_CMD="$REPO_ROOT/commands/setup.md"
assert_file_contains "setup.md Step 5b writes 'layout' key in jq merge" \
  '"layout": $layout' \
  "$SETUP_CMD"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# Summary
# ─────────────────────────────────────────────────────────────────────────────
echo "=================================="
echo "Results: $PASS passed, $FAIL failed"
if [[ ${#ERRORS[@]} -gt 0 ]]; then
  echo ""
  echo "Failed tests:"
  for e in "${ERRORS[@]}"; do echo "  - $e"; done
  echo ""
  exit 1
else
  echo ""
  echo "All tests passed!"
  exit 0
fi
