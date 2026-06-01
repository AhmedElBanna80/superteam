#!/usr/bin/env bash
# tests/teardown.sh — TDD test suite for lib/teardown-dispatch.sh
# Usage: bash tests/teardown.sh
# Exit code 0 = all pass, non-zero = failures.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LIB="$REPO_ROOT/lib/teardown-dispatch.sh"
FIXTURES="$SCRIPT_DIR/teardown/fixtures"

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
echo "▶ prerequisite: lib/teardown-dispatch.sh exists"
if [[ ! -f "$LIB" ]]; then
  echo "  ✗ lib/teardown-dispatch.sh not found — all tests will fail"
  ((FAIL++)) || true
  ERRORS+=("FAIL: lib/teardown-dispatch.sh missing")
  # Skip remaining tests — no point running them
  echo ""
  echo "Results: $PASS passed, $FAIL failed"
  exit "$FAIL"
fi
echo "  ✓ lib/teardown-dispatch.sh exists"
((PASS++)) || true

# Source the lib (functions only — no side effects on source)
# shellcheck source=/dev/null
source "$LIB"

# ── T1: read_multiplexer reads config file ─────────────────────────────────────
echo ""
echo "▶ T1: read_multiplexer reads multiplexer from config"

result=$(SUPERTEAM_CONFIG="$FIXTURES/config-cmux.json" read_multiplexer)
assert_equals "cmux config → cmux" "cmux" "$result"

result=$(SUPERTEAM_CONFIG="$FIXTURES/config-tmux.json" read_multiplexer)
assert_equals "tmux config → tmux" "tmux" "$result"

result=$(SUPERTEAM_CONFIG="$FIXTURES/config-iterm2.json" read_multiplexer)
assert_equals "iterm2 config → iterm2" "iterm2" "$result"

result=$(SUPERTEAM_CONFIG="$FIXTURES/config-none.json" read_multiplexer)
assert_equals "none config → none" "none" "$result"

# ── T2: read_multiplexer falls back when config missing ────────────────────────
echo ""
echo "▶ T2: read_multiplexer fallback when config missing"

result=$(SUPERTEAM_CONFIG="/tmp/superteam-no-such-file-$$.json" read_multiplexer)
assert_equals "missing config → none (safe default)" "none" "$result"

# ── T3: get_teardown_commands returns correct commands per multiplexer ──────────
echo ""
echo "▶ T3: get_teardown_commands returns correct dispatch commands"

cmux_out=$(get_teardown_commands "cmux")
# Simplify-to-native: cmux uses the supported tmux shim verbs, not cmux-native CLI.
assert_contains "cmux → uses tmux kill-pane (shim)" "tmux kill-pane" "$cmux_out"
assert_contains "cmux → lists panes via shim" "tmux list-panes" "$cmux_out"
assert_not_contains "cmux → no undocumented close-surface" "close-surface" "$cmux_out"

tmux_out=$(get_teardown_commands "tmux")
assert_contains "tmux → uses tmux kill-pane" "tmux kill-pane" "$tmux_out"

iterm2_out=$(get_teardown_commands "iterm2")
assert_contains "iterm2 → uses osascript/AppleScript" "osascript" "$iterm2_out"

none_out=$(get_teardown_commands "none")
assert_contains "none → prints in-process message" "in-process" "$none_out"

# ── T4: lead pane is excluded (skip-lead logic) ────────────────────────────────
echo ""
echo "▶ T4: lead pane skip logic"

# The skip-lead guard string must appear in cmux and tmux dispatch blocks
assert_contains "cmux dispatch skips lead pane" "lead" "$cmux_out"
assert_contains "tmux dispatch skips lead pane" "lead" "$tmux_out"

# ── T5: teardown_dispatch wires read_multiplexer + get_teardown_commands ───────
echo ""
echo "▶ T5: teardown_dispatch selects correct path end-to-end"

cmux_dispatch=$(SUPERTEAM_CONFIG="$FIXTURES/config-cmux.json" teardown_dispatch)
assert_contains "e2e cmux dispatch uses tmux kill-pane (shim)" "tmux kill-pane" "$cmux_dispatch"

tmux_dispatch=$(SUPERTEAM_CONFIG="$FIXTURES/config-tmux.json" teardown_dispatch)
assert_contains "e2e tmux dispatch contains kill-pane" "tmux kill-pane" "$tmux_dispatch"

iterm2_dispatch=$(SUPERTEAM_CONFIG="$FIXTURES/config-iterm2.json" teardown_dispatch)
assert_contains "e2e iterm2 dispatch contains osascript" "osascript" "$iterm2_dispatch"

# ── T6: teardown command file exists ──────────────────────────────────────────
echo ""
echo "▶ T6: commands/teardown.md exists and is well-formed"

TEARDOWN_CMD="$REPO_ROOT/commands/teardown.md"
if [[ ! -f "$TEARDOWN_CMD" ]]; then
  echo "  ✗ commands/teardown.md not found"
  ((FAIL++)) || true
  ERRORS+=("FAIL: commands/teardown.md missing")
else
  echo "  ✓ commands/teardown.md exists"
  ((PASS++)) || true

  content=$(cat "$TEARDOWN_CMD")
  assert_contains "teardown.md references config.json" "config.json" "$content"
  assert_contains "teardown.md references cmux" "cmux" "$content"
  assert_contains "teardown.md references tmux" "tmux" "$content"
  assert_contains "teardown.md references iTerm2" "iTerm2" "$content"
  assert_contains "teardown.md references AppleScript" "AppleScript" "$content"
  assert_contains "teardown.md mentions skipping lead" "lead" "$content"
fi

# ── T7: purge_team_config removes team & tasks directories ────────────────────
echo ""
echo "▶ T7: purge_team_config removes ~/.claude/teams/<team> and ~/.claude/tasks/<team>"

# Setup: create temp root with teams/ and tasks/ subdirectories
TMP_TEAM_ROOT=$(mktemp -d)
TMP_TEAMS_DIR="$TMP_TEAM_ROOT/teams"
TMP_TASKS_DIR="$TMP_TEAM_ROOT/tasks"
TEAM_NAME="test-stale-team"

mkdir -p "$TMP_TEAMS_DIR/$TEAM_NAME"
mkdir -p "$TMP_TASKS_DIR/$TEAM_NAME"

# Populate team config from fixture (stale members)
cp "$FIXTURES/team-stale-members.json" "$TMP_TEAMS_DIR/$TEAM_NAME/config.json"

# T7a: purge removes both directories
purge_out=$(SUPERTEAM_TEAMS_DIR="$TMP_TEAMS_DIR" SUPERTEAM_TASKS_DIR="$TMP_TASKS_DIR" \
            purge_team_config "$TEAM_NAME" 2>&1)

teams_leftover=$(ls "$TMP_TEAMS_DIR" 2>/dev/null || true)
tasks_leftover=$(ls "$TMP_TASKS_DIR" 2>/dev/null || true)

assert_not_contains "T7a: teams/<team> dir removed after purge" "$TEAM_NAME" "$teams_leftover"
assert_not_contains "T7a: tasks/<team> dir removed after purge" "$TEAM_NAME" "$tasks_leftover"
assert_contains     "T7a: purge output mentions team name"      "$TEAM_NAME"  "$purge_out"

# T7b: idempotent — running again on already-purged team should not fail
purge_out2=$(SUPERTEAM_TEAMS_DIR="$TMP_TEAMS_DIR" SUPERTEAM_TASKS_DIR="$TMP_TASKS_DIR" \
             purge_team_config "$TEAM_NAME" 2>&1)
assert_contains "T7b: second purge reports already purged" "already purged" "$purge_out2"

# T7c: only tasks dir exists (teams dir already gone) → still removes tasks dir
mkdir -p "$TMP_TASKS_DIR/$TEAM_NAME"
SUPERTEAM_TEAMS_DIR="$TMP_TEAMS_DIR" SUPERTEAM_TASKS_DIR="$TMP_TASKS_DIR" \
  purge_team_config "$TEAM_NAME" >/dev/null 2>&1
tasks_leftover3=$(ls "$TMP_TASKS_DIR" 2>/dev/null || true)
assert_not_contains "T7c: tasks/<team> dir removed when only tasks dir exists" "$TEAM_NAME" "$tasks_leftover3"

# Cleanup temp dirs
rm -rf "$TMP_TEAM_ROOT"

# ── T8: teardown.md documents the purge step ──────────────────────────────────
echo ""
echo "▶ T8: commands/teardown.md documents team config purge"

teardown_content=$(cat "$REPO_ROOT/commands/teardown.md")
assert_contains "T8: teardown.md mentions purge_team_config"      "purge_team_config"    "$teardown_content"
assert_contains "T8: teardown.md references .claude/teams"       ".claude/teams"        "$teardown_content"
assert_contains "T8: teardown.md references .claude/tasks"       ".claude/tasks"        "$teardown_content"
assert_contains "T8: teardown.md mentions shutdown_request"       "shutdown_request"     "$teardown_content"

# ── T9: purge_team_config rejects dangerous team names ────────────────────────
echo ""
echo "▶ T9: purge_team_config rejects dangerous team names"

# T9a: team name containing '/' is rejected with non-zero exit and stderr message
bad_slash_stderr=$(purge_team_config "evil/path" 2>&1 >/dev/null) && slash_exit=0 || slash_exit=$?
assert_equals    "T9a: slash team name → non-zero exit" "1" "$slash_exit"
assert_contains  "T9a: slash team name → stderr message" "Invalid team name" "$bad_slash_stderr"

# T9b: team name '..' is rejected with non-zero exit and stderr message
bad_dotdot_stderr=$(purge_team_config ".." 2>&1 >/dev/null) && dotdot_exit=0 || dotdot_exit=$?
assert_equals    "T9b: dotdot team name → non-zero exit" "1" "$dotdot_exit"
assert_contains  "T9b: dotdot team name → stderr message" "Invalid team name" "$bad_dotdot_stderr"

# T9c: team name 'foo/../bar' is rejected
bad_traversal_stderr=$(purge_team_config "foo/../bar" 2>&1 >/dev/null) && traversal_exit=0 || traversal_exit=$?
assert_equals    "T9c: path traversal team name → non-zero exit" "1" "$traversal_exit"
assert_contains  "T9c: path traversal team name → stderr message" "Invalid team name" "$bad_traversal_stderr"

# T9d: valid team names still accepted (ensure guard isn't too broad)
TMP_VALID_ROOT=$(mktemp -d)
mkdir -p "$TMP_VALID_ROOT/teams/my-team-01"
valid_out=$(SUPERTEAM_TEAMS_DIR="$TMP_VALID_ROOT/teams" SUPERTEAM_TASKS_DIR="$TMP_VALID_ROOT/tasks" \
            purge_team_config "my-team-01" 2>&1) && valid_exit=0 || valid_exit=$?
assert_equals   "T9d: valid team name → zero exit"            "0"          "$valid_exit"
assert_contains "T9d: valid team name → purge output present" "my-team-01" "$valid_out"
rm -rf "$TMP_VALID_ROOT"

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
