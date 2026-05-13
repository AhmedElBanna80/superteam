#!/usr/bin/env bash
# Tests for TICKET-2: /superteam:ticket command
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

assert_not_contains() {
  local f="$WORKTREE/$1" pattern="$2" label="$3"
  if [ ! -f "$f" ]; then fail "$label — file missing: $1"; return; fi
  if grep -qE "$pattern" "$f"; then fail "$label (unexpected pattern: $pattern)"
  else pass "$label"; fi
}

echo "=== TICKET-2: /superteam:ticket command tests ==="
echo ""

# ── commands/ticket.md ──────────────────────────────────────────────────────

echo "--- commands/ticket.md ---"

assert_file "commands/ticket.md"

# Valid YAML frontmatter
assert_contains "commands/ticket.md" "^---$" \
  "has YAML frontmatter delimiter"

assert_contains "commands/ticket.md" "^# /superteam:ticket" \
  "has correct command heading"

# Phase 1: Discovery
assert_contains "commands/ticket.md" "[Dd]iscovery" \
  "mentions discovery phase"

assert_contains "commands/ticket.md" "AskUserQuestion" \
  "uses AskUserQuestion in discovery phase"

# Phase 2: Refined spec output
assert_contains "commands/ticket.md" "\.superteam/specs/" \
  "writes spec to .superteam/specs/<id>.md"

assert_contains "commands/ticket.md" "[Cc]ontext" \
  "refined spec has Context section"

assert_contains "commands/ticket.md" "[Gg]oals" \
  "refined spec has Goals section"

assert_contains "commands/ticket.md" "[Ss]cope" \
  "refined spec has Scope section"

assert_contains "commands/ticket.md" "[Oo]ut.of.scope|Out-of-scope" \
  "refined spec has Out-of-scope section"

assert_contains "commands/ticket.md" "[Ff]iles.likely.touched|Files-likely-touched" \
  "refined spec has Files-likely-touched section"

assert_contains "commands/ticket.md" "[Vv]erification" \
  "refined spec has Verification section"

# Phase 3: Worktree provisioning
assert_contains "commands/ticket.md" "git worktree" \
  "provisions a git worktree"

assert_contains "commands/ticket.md" "\.\./superteam-" \
  "worktree path is ../superteam-<id>/"

assert_contains "commands/ticket.md" "feat/" \
  "branch name uses feat/ prefix"

# Phase 4: Task creation with blockedBy chain
assert_contains "commands/ticket.md" "impl\(" \
  "creates impl() task"

assert_contains "commands/ticket.md" "spec-review\(" \
  "creates spec-review() task"

assert_contains "commands/ticket.md" "code-review\(" \
  "creates code-review() task"

assert_contains "commands/ticket.md" "[Bb]locked[Bb]y|blockedBy|blocked_by" \
  "tasks have blockedBy dependency chain"

assert_contains "commands/ticket.md" "WORKTREE:" \
  "task descriptions include WORKTREE: path"

assert_contains "commands/ticket.md" "\.superteam/specs/.*authoritative|spec.*authoritative|authoritative spec" \
  "task descriptions point reviewers to the spec file"

# ── agents/superteam-planner.md ─────────────────────────────────────────────

echo ""
echo "--- agents/superteam-planner.md ---"

assert_contains "agents/superteam-planner.md" "/superteam:ticket" \
  "planner references /superteam:ticket command"

# ── README.md ────────────────────────────────────────────────────────────────

echo ""
echo "--- README.md ---"

assert_contains "README.md" "/superteam:ticket" \
  "README mentions /superteam:ticket"

assert_contains "README.md" "superteam:ticket.*<id>|superteam:ticket.*id" \
  "README shows <id> parameter in usage example"

# ── fixture spec ─────────────────────────────────────────────────────────────

echo ""
echo "--- fixture spec (.superteam/specs/EXAMPLE.md) ---"

assert_file ".superteam/specs/EXAMPLE.md"

assert_contains ".superteam/specs/EXAMPLE.md" "^## Context" \
  "fixture spec has Context section"

assert_contains ".superteam/specs/EXAMPLE.md" "^## Goals" \
  "fixture spec has Goals section"

assert_contains ".superteam/specs/EXAMPLE.md" "^## Scope" \
  "fixture spec has Scope section"

assert_contains ".superteam/specs/EXAMPLE.md" "^## Out-of-scope" \
  "fixture spec has Out-of-scope section"

assert_contains ".superteam/specs/EXAMPLE.md" "^## Files-likely-touched" \
  "fixture spec has Files-likely-touched section"

assert_contains ".superteam/specs/EXAMPLE.md" "^## Verification" \
  "fixture spec has Verification section"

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
