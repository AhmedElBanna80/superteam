#!/usr/bin/env bash
# tests/gc.sh — TDD tests for commands/gc.md
# Run from the repo root: bash tests/gc.sh

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GC_CMD="$REPO_ROOT/commands/gc.md"

PASS=0
FAIL=0

assert_contains() {
  local label="$1"
  local needle="$2"
  local haystack="$3"
  if echo "$haystack" | grep -qF "$needle"; then
    echo "  PASS: $label"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: $label"
    echo "        Expected to find: $needle"
    FAIL=$((FAIL + 1))
  fi
}

assert_file_exists() {
  local label="$1"
  local path="$2"
  if [ -f "$path" ]; then
    echo "  PASS: $label"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: $label — file not found: $path"
    FAIL=$((FAIL + 1))
  fi
}

assert_contains_regex() {
  local label="$1"
  local pattern="$2"
  local haystack="$3"
  if echo "$haystack" | grep -qE "$pattern"; then
    echo "  PASS: $label"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: $label"
    echo "        Expected pattern: $pattern"
    FAIL=$((FAIL + 1))
  fi
}

echo "=== tests/gc.sh ==="
echo ""

# ── Test 1: file exists ──────────────────────────────────────────────────────
echo "1. File existence"
assert_file_exists "commands/gc.md exists" "$GC_CMD"
echo ""

# Read the file content for subsequent tests
if [ ! -f "$GC_CMD" ]; then
  echo "FATAL: commands/gc.md not found — cannot continue remaining tests"
  echo ""
  echo "Results: $PASS passed, $FAIL failed"
  exit 1
fi
CONTENT="$(cat "$GC_CMD")"

# ── Test 2: command declaration ──────────────────────────────────────────────
echo "2. Command declaration"
assert_contains "declares /superteam:gc" "/superteam:gc" "$CONTENT"
echo ""

# ── Test 3: worktree discovery ───────────────────────────────────────────────
echo "3. Worktree discovery"
assert_contains_regex "lists managed worktrees (superteam-* pattern)" "superteam-\*" "$CONTENT"
assert_contains_regex "uses git worktree list or find to discover" "git worktree|\.superteam/worktrees" "$CONTENT"
echo ""

# ── Test 4: approved + merged check ─────────────────────────────────────────
echo "4. Approved + merged status check"
assert_contains_regex "checks task chain is approved" "approved|APPROVED" "$CONTENT"
assert_contains_regex "checks PR/branch is merged" "merged|MERGED" "$CONTENT"
echo ""

# ── Test 5: confirmation prompt (DESTRUCTIVE guard) ──────────────────────────
echo "5. Confirmation prompt (destructive guard)"
assert_contains_regex "requires explicit confirmation before deletion" "confirm|CONFIRM|yes|YES|y/n|Y/N" "$CONTENT"
assert_contains_regex "labels operation as destructive or warns user" "[Dd]estructive|[Ww]arning|[Ww]ill be removed|[Cc]annot be undone|irreversible" "$CONTENT"
echo ""

# ── Test 6: git worktree remove ──────────────────────────────────────────────
echo "6. git worktree remove invocation"
assert_contains "invokes git worktree remove" "git worktree remove" "$CONTENT"
echo ""

# ── Test 7: safe-skip for unmerged/unapproved worktrees ─────────────────────
echo "7. Skip / warn on unapproved or unmerged worktrees"
assert_contains_regex "skips worktrees that are not ready (unapproved/unmerged)" "[Ss]kip|[Ww]arn|not ready|not approved|not merged|still open|pending" "$CONTENT"
echo ""

# ── Test 8: handles empty worktree list gracefully ───────────────────────────
echo "8. Empty worktree list handling"
assert_contains_regex "handles no managed worktrees" "[Nn]o (managed |eligible |superteam )?worktrees|nothing to (clean|gc|remove)" "$CONTENT"
echo ""

# ── Summary ──────────────────────────────────────────────────────────────────
echo "================================"
echo "Results: $PASS passed, $FAIL failed"
echo "================================"

if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
