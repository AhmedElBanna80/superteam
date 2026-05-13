#!/usr/bin/env bash
# tests/layout.sh — RED tests for TICKET-7 layout skill
# Run with: bash tests/layout.sh
# All tests must pass after implementation.

set -euo pipefail

PASS=0
FAIL=0
ERRORS=()

pass() { echo "  PASS: $1"; ((PASS++)); }
fail() { echo "  FAIL: $1"; ((FAIL++)); ERRORS+=("$1"); }

assert_eq() {
  local desc="$1" expected="$2" actual="$3"
  if [[ "$actual" == "$expected" ]]; then pass "$desc"; else fail "$desc — expected='$expected' got='$actual'"; fi
}

assert_contains() {
  local desc="$1" needle="$2" haystack="$3"
  if echo "$haystack" | grep -qF "$needle"; then pass "$desc"; else fail "$desc — needle='$needle' not found in output"; fi
}

assert_file_exists() {
  local desc="$1" path="$2"
  if [[ -f "$path" ]]; then pass "$desc"; else fail "$desc — missing: $path"; fi
}

assert_file_contains() {
  local desc="$1" needle="$2" path="$3"
  if grep -qF "$needle" "$path" 2>/dev/null; then pass "$desc"; else fail "$desc — '$needle' not in $path"; fi
}

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LIB="$REPO_ROOT/lib/layout-dispatch.sh"

echo ""
echo "=== TICKET-7: Layout skill tests ==="
echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 1. Required files exist
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 1. Required files ---"
assert_file_exists "skills/layout/SKILL.md exists"   "$REPO_ROOT/skills/layout/SKILL.md"
assert_file_exists "commands/layout.md exists"        "$REPO_ROOT/commands/layout.md"
assert_file_exists "lib/layout-dispatch.sh exists"    "$REPO_ROOT/lib/layout-dispatch.sh"
assert_file_exists "agents/superteam-planner.md exists" "$REPO_ROOT/agents/superteam-planner.md"
assert_file_exists "commands/setup.md exists"         "$REPO_ROOT/commands/setup.md"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 2. Layout config schema — config.json has layout field
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 2. Config schema documented ---"
assert_file_contains "setup.md mentions config.json"  "config.json"         "$REPO_ROOT/commands/setup.md"
assert_file_contains "setup.md has layout prompt"     "layout"              "$REPO_ROOT/commands/setup.md"
assert_file_contains "setup.md mentions flat mode"    "flat"                "$REPO_ROOT/commands/setup.md"
assert_file_contains "setup.md mentions by-worktree"  "by-worktree"         "$REPO_ROOT/commands/setup.md"
assert_file_contains "SKILL.md documents config.layout field" "config.layout" "$REPO_ROOT/skills/layout/SKILL.md"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 3. Mode validation in lib/layout-dispatch.sh
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 3. Mode validation ---"
source "$LIB"

# validate_layout_mode should succeed for valid modes
if validate_layout_mode "flat" 2>/dev/null; then
  pass "validate_layout_mode accepts 'flat'"
else
  fail "validate_layout_mode accepts 'flat'"
fi

if validate_layout_mode "by-worktree" 2>/dev/null; then
  pass "validate_layout_mode accepts 'by-worktree'"
else
  fail "validate_layout_mode accepts 'by-worktree'"
fi

# validate_layout_mode should fail for invalid modes
if validate_layout_mode "garbage" 2>/dev/null; then
  fail "validate_layout_mode rejects 'garbage'"
else
  pass "validate_layout_mode rejects 'garbage'"
fi

if validate_layout_mode "" 2>/dev/null; then
  fail "validate_layout_mode rejects empty string"
else
  pass "validate_layout_mode rejects empty string"
fi

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 4. parse_ticket_groups — by-worktree grouping logic
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 4. parse_ticket_groups (by-worktree grouping) ---"

# Simulate pane title lines like "impl-0 · TICKET-1", "spec-1 · TICKET-1", "impl-2 · TICKET-2"
SAMPLE_PANES="impl-0 · TICKET-1
spec-1 · TICKET-1
code-2 · TICKET-1
impl-3 · TICKET-2
spec-4 · TICKET-2"

GROUPS=$(parse_ticket_groups "$SAMPLE_PANES")

assert_contains "TICKET-1 appears in groups" "TICKET-1" "$GROUPS"
assert_contains "TICKET-2 appears in groups" "TICKET-2" "$GROUPS"

# Each ticket group should list its agents
T1_AGENTS=$(echo "$GROUPS" | grep "^TICKET-1:" | head -1)
assert_contains "TICKET-1 group has impl-0" "impl-0" "$T1_AGENTS"
assert_contains "TICKET-1 group has spec-1" "spec-1" "$T1_AGENTS"
assert_contains "TICKET-1 group has code-2" "code-2" "$T1_AGENTS"

T2_AGENTS=$(echo "$GROUPS" | grep "^TICKET-2:" | head -1)
assert_contains "TICKET-2 group has impl-3" "impl-3" "$T2_AGENTS"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 5. get_layout_commands — flat mode pass-through
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 5. get_layout_commands (flat mode) ---"

FLAT_CMDS=$(get_layout_commands "flat" "cmux" "$SAMPLE_PANES")
assert_contains "flat mode emits no-op or flat marker" "flat" "$FLAT_CMDS"

# flat mode should NOT emit grouping commands
if echo "$FLAT_CMDS" | grep -q "move-surface\|join-pane\|split-window"; then
  fail "flat mode emits no grouping commands"
else
  pass "flat mode emits no grouping commands"
fi

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 6. get_layout_commands — by-worktree mode emits mux commands
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 6. get_layout_commands (by-worktree mode) ---"

BWT_CMUX=$(get_layout_commands "by-worktree" "cmux" "$SAMPLE_PANES")
assert_contains "by-worktree/cmux emits cmux commands" "cmux" "$BWT_CMUX"

BWT_TMUX=$(get_layout_commands "by-worktree" "tmux" "$SAMPLE_PANES")
assert_contains "by-worktree/tmux emits tmux commands" "tmux" "$BWT_TMUX"

BWT_ITERM=$(get_layout_commands "by-worktree" "iterm2" "$SAMPLE_PANES")
assert_contains "by-worktree/iterm2 emits osascript/AppleScript" "osascript" "$BWT_ITERM"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 7. SKILL.md multiplexer dispatch documented
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 7. SKILL.md documents multiplexer dispatch ---"
assert_file_contains "SKILL.md documents cmux"    "cmux"      "$REPO_ROOT/skills/layout/SKILL.md"
assert_file_contains "SKILL.md documents tmux"    "tmux"      "$REPO_ROOT/skills/layout/SKILL.md"
assert_file_contains "SKILL.md documents iTerm2"  "iTerm2"    "$REPO_ROOT/skills/layout/SKILL.md"
assert_file_contains "SKILL.md documents flat"    "flat"      "$REPO_ROOT/skills/layout/SKILL.md"
assert_file_contains "SKILL.md documents by-worktree" "by-worktree" "$REPO_ROOT/skills/layout/SKILL.md"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 8. commands/layout.md slash command structure
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 8. commands/layout.md slash command ---"
assert_file_contains "layout.md has /superteam:layout" "superteam:layout" "$REPO_ROOT/commands/layout.md"
assert_file_contains "layout.md documents flat arg"    "flat"             "$REPO_ROOT/commands/layout.md"
assert_file_contains "layout.md documents by-worktree" "by-worktree"      "$REPO_ROOT/commands/layout.md"
assert_file_contains "layout.md reads config.json"     "config.json"      "$REPO_ROOT/commands/layout.md"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 9. Planner agent extended with layout responsibility
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 9. Planner agent has layout responsibility ---"
assert_file_contains "planner mentions superteam:layout" "superteam:layout" "$REPO_ROOT/agents/superteam-planner.md"
assert_file_contains "planner invokes layout on spawn"   "spawn"            "$REPO_ROOT/agents/superteam-planner.md"
assert_file_contains "planner reads config.layout"       "config.layout"    "$REPO_ROOT/agents/superteam-planner.md"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 10. Teammate pane-title discipline (F8)
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 10. F8 pane-title discipline in SKILL.md ---"
assert_file_contains "SKILL.md mentions pane title rename"  "pane title"       "$REPO_ROOT/skills/layout/SKILL.md"
assert_file_contains "SKILL.md mentions agent name format"  "agent-name"       "$REPO_ROOT/skills/layout/SKILL.md"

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
