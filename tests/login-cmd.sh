#!/usr/bin/env bash
# Tests for AUTH-1: /superteam:login command
# TDD: run this before implementation (RED), then after (GREEN).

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

echo "=== AUTH-1: /superteam:login command tests ==="
echo ""

# ── commands/login.md ────────────────────────────────────────────────────────

echo "--- commands/login.md ---"

assert_file "commands/login.md"

# Valid YAML frontmatter
assert_contains "commands/login.md" "^---$" \
  "has YAML frontmatter delimiter"

assert_contains "commands/login.md" "^# /superteam:login" \
  "has correct command heading"

# AskUserQuestion usage
assert_contains "commands/login.md" "AskUserQuestion" \
  "uses AskUserQuestion for prompts"

# Email prompt
assert_contains "commands/login.md" "[Ee]mail" \
  "prompts for email"

# Password prompt
assert_contains "commands/login.md" "[Pp]assword" \
  "prompts for password"

# Email validation (RFC 5322 simple pattern / shell regex)
assert_contains "commands/login.md" "[Vv]alid" \
  "mentions email validation"

assert_contains "commands/login.md" "@" \
  "email validation pattern includes @ symbol"

# Max 3 attempts on failure
assert_contains "commands/login.md" "3" \
  "mentions maximum 3 attempts"

assert_contains "commands/login.md" "[Aa]ttempt" \
  "references attempts logic"

# Masked confirmation on success
assert_contains "commands/login.md" "[Ll]ogged in" \
  "prints logged-in confirmation on success"

assert_contains "commands/login.md" '\*\*\*|\*\*\*@|masked|\*\*\*' \
  "masks email in confirmation"

# Error message on failure
assert_contains "commands/login.md" "[Ii]nvalid.*[Ee]mail|[Ee]rror.*[Ee]mail|[Ee]mail.*[Ii]nvalid|[Ee]mail.*[Ee]rror|[Ii]nvalid.*[Ee]-?mail" \
  "prints user-friendly error on invalid email"

# ── README.md ────────────────────────────────────────────────────────────────

echo ""
echo "--- README.md ---"

assert_contains "README.md" "/superteam:login" \
  "README mentions /superteam:login"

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
