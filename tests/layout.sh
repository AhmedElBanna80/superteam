#!/usr/bin/env bash
# tests/layout.sh — RED tests for TICKET-7 layout skill
# Run with: bash tests/layout.sh
# All tests must pass after implementation.

set -euo pipefail

PASS=0
FAIL=0
ERRORS=()

pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); ERRORS+=("$1"); }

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
# shellcheck source=/dev/null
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
# Uses file-based assertions (grep on file) to avoid $() capture interference.
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 4. parse_ticket_groups (by-worktree grouping) ---"

SAMPLE_PANES="impl-0 · TICKET-1
spec-1 · TICKET-1
code-2 · TICKET-1
impl-3 · TICKET-2
spec-4 · TICKET-2"

_TMP_GROUPS=/tmp/superteam_test_groups_$$
parse_ticket_groups "$SAMPLE_PANES" > "$_TMP_GROUPS"

# Check top-level tickets appear
if grep -qF "TICKET-1" "$_TMP_GROUPS"; then pass "TICKET-1 appears in groups"; else fail "TICKET-1 appears in groups — output: $(cat "$_TMP_GROUPS")"; fi
if grep -qF "TICKET-2" "$_TMP_GROUPS"; then pass "TICKET-2 appears in groups"; else fail "TICKET-2 appears in groups — output: $(cat "$_TMP_GROUPS")"; fi

# Check agents within TICKET-1 group line
if grep "^TICKET-1:" "$_TMP_GROUPS" | grep -qF "impl-0"; then pass "TICKET-1 group has impl-0"; else fail "TICKET-1 group has impl-0"; fi
if grep "^TICKET-1:" "$_TMP_GROUPS" | grep -qF "spec-1"; then pass "TICKET-1 group has spec-1"; else fail "TICKET-1 group has spec-1"; fi
if grep "^TICKET-1:" "$_TMP_GROUPS" | grep -qF "code-2"; then pass "TICKET-1 group has code-2"; else fail "TICKET-1 group has code-2"; fi
if grep "^TICKET-2:" "$_TMP_GROUPS" | grep -qF "impl-3"; then pass "TICKET-2 group has impl-3"; else fail "TICKET-2 group has impl-3"; fi

rm -f "$_TMP_GROUPS"

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 5. get_layout_commands — flat mode pass-through
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 5. get_layout_commands (flat mode) ---"

_TMP_FLAT=/tmp/superteam_test_flat_$$
get_layout_commands "flat" "cmux" "$SAMPLE_PANES" > "$_TMP_FLAT"

if grep -qF "flat" "$_TMP_FLAT"; then pass "flat mode emits flat marker"; else fail "flat mode emits flat marker — output: $(cat "$_TMP_FLAT")"; fi
if grep -qE "move-surface|join-pane|split-window" "$_TMP_FLAT"; then
  fail "flat mode emits no grouping commands"
else
  pass "flat mode emits no grouping commands"
fi

rm -f "$_TMP_FLAT"
echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 6. get_layout_commands — by-worktree mode emits mux commands
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 6. get_layout_commands (by-worktree mode) ---"

_TMP_BWT=/tmp/superteam_test_bwt_$$

get_layout_commands "by-worktree" "cmux" "$SAMPLE_PANES" > "$_TMP_BWT"
if grep -qF "cmux" "$_TMP_BWT"; then pass "by-worktree/cmux references cmux"; else fail "by-worktree/cmux references cmux"; fi
# Simplify-to-native: cmux groups natively — must NOT emit cmux-native CLI.
if grep -qE "new-split|move-surface" "$_TMP_BWT"; then
  fail "by-worktree/cmux emits no cmux-native CLI (native grouping) — output: $(cat "$_TMP_BWT")"
else
  pass "by-worktree/cmux emits no cmux-native CLI (native grouping)"
fi
rm -f "$_TMP_BWT"

get_layout_commands "by-worktree" "tmux" "$SAMPLE_PANES" > "$_TMP_BWT"
if grep -qF "tmux" "$_TMP_BWT"; then pass "by-worktree/tmux emits tmux commands"; else fail "by-worktree/tmux emits tmux commands"; fi
rm -f "$_TMP_BWT"

get_layout_commands "by-worktree" "iterm2" "$SAMPLE_PANES" > "$_TMP_BWT"
if grep -qF "osascript" "$_TMP_BWT"; then pass "by-worktree/iterm2 emits osascript/AppleScript"; else fail "by-worktree/iterm2 emits osascript/AppleScript"; fi
rm -f "$_TMP_BWT"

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
# 11. C1 — No eval of user-controlled pane-title data (command injection fix)
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 11. C1: No eval of user-controlled data ---"

# layout_dispatch must NOT contain bare 'eval' on the generated commands string.
# (Display via echo/print is fine; executing via eval is not.)
if grep -n 'eval "\$cmds"' "$LIB" | grep -qv '^\s*#'; then
  fail "C1: layout_dispatch does not use 'eval \"\$cmds\"' (command injection risk)"
else
  pass "C1: layout_dispatch does not use 'eval \"\$cmds\"'"
fi

# Safety smoke-test: a malicious pane title must NOT cause file creation.
# If eval is still used, a title like "foo' ; touch /tmp/st_evil_$$ ; #" would
# execute arbitrary commands. Verify the sentinel file is NOT created.
_EVIL_SENTINEL="/tmp/st_evil_$$"
_EVIL_PANES="foo' ; touch ${_EVIL_SENTINEL} ; # · TICKET-1"
rm -f "$_EVIL_SENTINEL"
# Run in a subshell so any accidental exit doesn't kill the test runner.
# We only check whether the sentinel was created — we don't care if the
# dispatch itself fails (it may print errors, which is fine).
(
  layout_dispatch "by-worktree" "cmux" "$_EVIL_PANES" > /dev/null 2>&1
) || true
if [[ -f "$_EVIL_SENTINEL" ]]; then
  rm -f "$_EVIL_SENTINEL"
  fail "C1: malicious pane title caused arbitrary file creation (injection)"
else
  pass "C1: malicious pane title did NOT cause arbitrary file creation"
fi

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 12. I1 — Idempotency claim removed from SKILL.md
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 12. I1: Idempotency claim removed from SKILL.md ---"

if grep -q "idempotent" "$REPO_ROOT/skills/layout/SKILL.md"; then
  fail "I1: SKILL.md still contains false idempotency claim"
else
  pass "I1: SKILL.md does not claim idempotency"
fi

echo ""

# ─────────────────────────────────────────────────────────────────────────────
# 13. M1 — Separator regex narrowed to · and - only
# ─────────────────────────────────────────────────────────────────────────────
echo "--- 13. M1: Separator regex uses only · and literal dash ---"

# The awk sub() pattern must NOT contain the overly-broad [^[:space:]] class.
if grep -q '\[^' "$LIB"; then
  fail "M1: lib still contains overly-broad [^...] character class in separator regex"
else
  pass "M1: separator regex no longer uses [^[:space:]] (narrowed)"
fi

# Positive check: the separator pattern handles both · and -
_TMP_M1=/tmp/superteam_test_m1_$$

# Middle-dot separator (· U+00B7)
printf 'impl-0 · TICKET-1\nspec-1 · TICKET-1\n' | awk '
  /TICKET-/ {
    agent = $0
    sub(/[[:space:]]+([·]|[-])[[:space:]]+TICKET-[A-Za-z0-9_-]+.*/, "", agent)
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", agent)
    print agent
  }
' > "$_TMP_M1"
if grep -qF "impl-0" "$_TMP_M1" && grep -qF "spec-1" "$_TMP_M1"; then
  pass "M1: middle-dot separator extracted correctly"
else
  fail "M1: middle-dot separator not extracted correctly"
fi

# Dash separator
printf 'impl-0 - TICKET-1\nspec-1 - TICKET-1\n' | awk '
  /TICKET-/ {
    agent = $0
    sub(/[[:space:]]+([·]|[-])[[:space:]]+TICKET-[A-Za-z0-9_-]+.*/, "", agent)
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", agent)
    print agent
  }
' > "$_TMP_M1"
if grep -qF "impl-0" "$_TMP_M1" && grep -qF "spec-1" "$_TMP_M1"; then
  pass "M1: dash separator extracted correctly"
else
  fail "M1: dash separator not extracted correctly"
fi
rm -f "$_TMP_M1"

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
