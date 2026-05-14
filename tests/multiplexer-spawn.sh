#!/usr/bin/env bash
# tests/multiplexer-spawn.sh — TDD test suite for lib/multiplexer-spawn.sh
# Usage: bash tests/multiplexer-spawn.sh
# Exit code 0 = all pass, non-zero = failures.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LIB="$REPO_ROOT/lib/multiplexer-spawn.sh"
FIXTURES="$SCRIPT_DIR/multiplexer-spawn/fixtures"

PASS=0
FAIL=0
ERRORS=()

# ── helpers ────────────────────────────────────────────────────────────────────
assert_equals() {
  local description="$1" expected="$2" actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    echo "  ✓ $description"
    ((PASS++)) || true
  else
    echo "  ✗ $description"
    echo "      expected: $expected"
    echo "      actual  : $actual"
    ((FAIL++)) || true
    ERRORS+=("FAIL: $description — expected '$expected', got '$actual'")
  fi
}

assert_contains() {
  local description="$1" needle="$2" haystack="$3"
  if echo "$haystack" | grep -qF "$needle"; then
    echo "  ✓ $description"
    ((PASS++)) || true
  else
    echo "  ✗ $description"
    echo "      expected to contain: $needle"
    echo "      actual: $haystack"
    ((FAIL++)) || true
    ERRORS+=("FAIL: $description — '$needle' not found in output")
  fi
}

assert_not_contains() {
  local description="$1" needle="$2" haystack="$3"
  if ! echo "$haystack" | grep -qF "$needle"; then
    echo "  ✓ $description"
    ((PASS++)) || true
  else
    echo "  ✗ $description"
    echo "      expected NOT to contain: $needle"
    echo "      actual: $haystack"
    ((FAIL++)) || true
    ERRORS+=("FAIL: $description — '$needle' unexpectedly found in output")
  fi
}

# ── require lib exists ─────────────────────────────────────────────────────────
echo ""
echo "▶ prerequisite: lib/multiplexer-spawn.sh exists"
if [[ ! -f "$LIB" ]]; then
  echo "  ✗ lib/multiplexer-spawn.sh not found — all tests will fail"
  ((FAIL++)) || true
  ERRORS+=("FAIL: lib/multiplexer-spawn.sh missing")
  echo ""
  echo "Results: $PASS passed, $FAIL failed"
  exit "$FAIL"
fi
echo "  ✓ lib/multiplexer-spawn.sh exists"
((PASS++)) || true

# Source the lib (functions only — no side effects on source)
# shellcheck source=/dev/null
source "$LIB"

# ── T1: detect_multiplexer — cmux path ────────────────────────────────────────
echo ""
echo "▶ T1: detect_multiplexer returns cmux when CMUX_WORKSPACE_ID is set"

result=$(CMUX_WORKSPACE_ID="ws-abc123" TMUX="" TERM_PROGRAM="" detect_multiplexer)
assert_equals "CMUX_WORKSPACE_ID set → cmux" "cmux" "$result"

# cmux takes priority even if TMUX is also set
result=$(CMUX_WORKSPACE_ID="ws-abc123" TMUX="/tmp/tmux-123/default,123,0" TERM_PROGRAM="" detect_multiplexer)
assert_equals "CMUX_WORKSPACE_ID takes priority over TMUX → cmux" "cmux" "$result"

# ── T2: detect_multiplexer — tmux path ────────────────────────────────────────
echo ""
echo "▶ T2: detect_multiplexer returns tmux when TMUX is set (and cmux absent)"

result=$(CMUX_WORKSPACE_ID="" TMUX="/tmp/tmux-1234/default,1234,0" TERM_PROGRAM="" detect_multiplexer)
assert_equals "TMUX set → tmux" "tmux" "$result"

# ── T3: detect_multiplexer — iterm2 path ──────────────────────────────────────
echo ""
echo "▶ T3: detect_multiplexer returns iterm2 when TERM_PROGRAM=iTerm.app (and others absent)"

result=$(CMUX_WORKSPACE_ID="" TMUX="" TERM_PROGRAM="iTerm.app" detect_multiplexer)
assert_equals "TERM_PROGRAM=iTerm.app → iterm2" "iterm2" "$result"

# ── T4: detect_multiplexer — none path ────────────────────────────────────────
echo ""
echo "▶ T4: detect_multiplexer returns none when no env vars are set"

result=$(CMUX_WORKSPACE_ID="" TMUX="" TERM_PROGRAM="" detect_multiplexer)
assert_equals "no env vars → none" "none" "$result"

# Also test when TERM_PROGRAM is something else (not iTerm.app)
result=$(CMUX_WORKSPACE_ID="" TMUX="" TERM_PROGRAM="Apple_Terminal" detect_multiplexer)
assert_equals "TERM_PROGRAM=Apple_Terminal → none" "none" "$result"

# ── T5: get_spawn_commands — cmux backend ─────────────────────────────────────
echo ""
echo "▶ T5: get_spawn_commands emits cmux commands for cmux backend"

cmux_out=$(get_spawn_commands "cmux" "AUTH-1:impl" "/tmp/worktrees/AUTH-1" "/tmp/prompt.md")
assert_contains "cmux commands reference agent name" "AUTH-1:impl" "$cmux_out"
assert_contains "cmux commands reference cwd" "/tmp/worktrees/AUTH-1" "$cmux_out"
assert_contains "cmux commands reference prompt file" "/tmp/prompt.md" "$cmux_out"
assert_contains "cmux commands use cmux binary" "cmux" "$cmux_out"

# ── T6: get_spawn_commands — tmux backend ─────────────────────────────────────
echo ""
echo "▶ T6: get_spawn_commands emits tmux commands for tmux backend"

tmux_out=$(get_spawn_commands "tmux" "AUTH-1:impl" "/tmp/worktrees/AUTH-1" "/tmp/prompt.md")
assert_contains "tmux commands reference agent name" "AUTH-1:impl" "$tmux_out"
assert_contains "tmux commands reference cwd" "/tmp/worktrees/AUTH-1" "$tmux_out"
assert_contains "tmux commands reference prompt file" "/tmp/prompt.md" "$tmux_out"
assert_contains "tmux commands use tmux binary" "tmux" "$tmux_out"

# ── T7: get_spawn_commands — iterm2 backend ───────────────────────────────────
echo ""
echo "▶ T7: get_spawn_commands emits osascript commands for iterm2 backend"

iterm2_out=$(get_spawn_commands "iterm2" "AUTH-1:impl" "/tmp/worktrees/AUTH-1" "/tmp/prompt.md")
assert_contains "iterm2 commands reference agent name" "AUTH-1:impl" "$iterm2_out"
assert_contains "iterm2 commands use osascript" "osascript" "$iterm2_out"
assert_contains "iterm2 commands reference cwd" "/tmp/worktrees/AUTH-1" "$iterm2_out"
assert_contains "iterm2 commands reference prompt file" "/tmp/prompt.md" "$iterm2_out"

# ── T8: get_spawn_commands — none backend ─────────────────────────────────────
echo ""
echo "▶ T8: get_spawn_commands emits fallback message for none backend"

none_out=$(get_spawn_commands "none" "AUTH-1:impl" "/tmp/worktrees/AUTH-1" "/tmp/prompt.md")
assert_contains "none backend → fallback message" "Agent" "$none_out"
assert_contains "none backend → references none/in-process" "none" "$none_out"

# ── T9: get_spawn_commands — pure (no side effects) ───────────────────────────
echo ""
echo "▶ T9: get_spawn_commands is pure — does not execute commands"

# Running get_spawn_commands for a nonexistent binary should NOT fail —
# it only prints commands, never runs them.
bogus_out=$(get_spawn_commands "cmux" "FAKE-1:impl" "/no/such/path" "/no/prompt.md")
assert_contains "pure cmux output contains cmux" "cmux" "$bogus_out"

bogus_tmux=$(get_spawn_commands "tmux" "FAKE-1:impl" "/no/such/path" "/no/prompt.md")
assert_contains "pure tmux output contains tmux" "tmux" "$bogus_tmux"

# ── T10: SKILL.md file exists ─────────────────────────────────────────────────
echo ""
echo "▶ T10: skills/multiplexer-spawn/SKILL.md exists and has per-multiplexer content"

SKILL_MD="$REPO_ROOT/skills/multiplexer-spawn/SKILL.md"
if [[ ! -f "$SKILL_MD" ]]; then
  echo "  ✗ skills/multiplexer-spawn/SKILL.md not found"
  ((FAIL++)) || true
  ERRORS+=("FAIL: skills/multiplexer-spawn/SKILL.md missing")
else
  echo "  ✓ skills/multiplexer-spawn/SKILL.md exists"
  ((PASS++)) || true

  skill_content=$(cat "$SKILL_MD")
  assert_contains "SKILL.md covers cmux"   "cmux"    "$skill_content"
  assert_contains "SKILL.md covers tmux"   "tmux"    "$skill_content"
  assert_contains "SKILL.md covers iTerm2" "iTerm2"  "$skill_content"
  assert_contains "SKILL.md covers none/in-process" "none" "$skill_content"
  assert_contains "SKILL.md documents spawn command" "spawn" "$skill_content"
fi

# ── T11: agents/superteam-planner.md spawn flow note ─────────────────────────
echo ""
echo "▶ T11: agents/superteam-planner.md contains spawn flow note"

PLANNER_MD="$REPO_ROOT/agents/superteam-planner.md"
planner_content=$(cat "$PLANNER_MD")
assert_contains "planner.md references multiplexer-spawn.sh" "multiplexer-spawn.sh" "$planner_content"
assert_contains "planner.md references cmux spawn" "cmux"   "$planner_content"
assert_contains "planner.md references tmux spawn" "tmux"   "$planner_content"
assert_contains "planner.md references iterm2 spawn" "iterm2" "$planner_content"
assert_contains "planner.md fallback to Agent tool" "Agent"  "$planner_content"
assert_contains "planner.md spawn command example" "spawn"   "$planner_content"

# ── summary ───────────────────────────────────────────────────────────────────
echo ""
echo "════════════════════════════════════════════"
echo "Results: $PASS passed, $FAIL failed"
if [[ ${#ERRORS[@]} -gt 0 ]]; then
  echo ""
  echo "Failures:"
  for e in "${ERRORS[@]}"; do
    echo "  • $e"
  done
fi
echo "════════════════════════════════════════════"

[[ $FAIL -eq 0 ]]
