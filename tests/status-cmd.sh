#!/usr/bin/env bash
# Tests for TICKET-1: /superteam:status command + SessionStart hook
# TDD: run this before changes (RED), then after (GREEN).

WORKTREE="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0
declare -a ERRORS

pass() { PASS=$((PASS+1)); echo "  PASS: $1"; }
fail() { FAIL=$((FAIL+1)); ERRORS+=("$1"); echo "  FAIL: $1"; }

assert_file() {
  local f="$WORKTREE/$1"
  if [ -f "$f" ]; then pass "file exists: $1"
  else fail "file missing: $1"; fi
}

assert_contains() {
  local f="$WORKTREE/$1" pattern="$2" label="$3"
  if [ ! -f "$f" ]; then fail "$label — file missing: $1"; return; fi
  if grep -qE "$pattern" "$f"; then pass "$label"
  else fail "$label (pattern: $pattern)"; fi
}

echo "=== TICKET-1: /superteam:status + SessionStart hook tests ==="
echo ""

# ── commands/status.md ──────────────────────────────────────────────────────

echo "--- commands/status.md ---"

assert_file "commands/status.md"

assert_contains "commands/status.md" "^# /superteam:status" \
  "has correct command heading"

assert_contains "commands/status.md" "Ticket.*Stage.*Owner.*Status|table" \
  "describes a table with required columns"

assert_contains "commands/status.md" "[Ss]lack" \
  "mentions Slack-pasteable output"

assert_contains "commands/status.md" "impl|spec-review|code-review" \
  "references the task pipeline stages"

assert_contains "commands/status.md" "ISSUES_FOUND" \
  "handles ISSUES_FOUND status"

# Regression: grep without -E treats \| as literal on macOS — must use grep -lE
assert_contains "commands/status.md" "grep -lE|grep -El" \
  "broad-scan grep uses -E flag for portable alternation"

# ── hooks/session-start.sh ──────────────────────────────────────────────────

echo ""
echo "--- hooks/session-start.sh ---"

assert_file "hooks/session-start.sh"

assert_contains "hooks/session-start.sh" "\.superteam" \
  "checks for .superteam/ directory"

assert_contains "hooks/session-start.sh" "ISSUES_FOUND" \
  "warns on ISSUES_FOUND tasks"

# ── plugin.json hook registration ───────────────────────────────────────────

echo ""
echo "--- .claude-plugin/plugin.json hook registration ---"

assert_file ".claude-plugin/plugin.json"

assert_contains ".claude-plugin/plugin.json" "SessionStart" \
  "plugin.json registers SessionStart hook"

assert_contains ".claude-plugin/plugin.json" "session-start" \
  "SessionStart points to session-start.sh"

# ── README.md ────────────────────────────────────────────────────────────────

echo ""
echo "--- README.md ---"

assert_contains "README.md" "/superteam:status" \
  "README mentions /superteam:status command"

assert_contains "README.md" "[Ss]ession[Ss]tart|session.start|session_start" \
  "README mentions SessionStart hook"

# ── Summary ──────────────────────────────────────────────────────────────────

echo ""
echo "=== Results: $PASS passed, $FAIL failed ==="

if [ $FAIL -gt 0 ]; then
  echo ""
  echo "Failures:"
  for e in "${ERRORS[@]}"; do echo "  • $e"; done
  exit 1
fi

exit 0
