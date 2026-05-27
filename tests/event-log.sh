#!/usr/bin/env bash
# Tests for #42: event log (lib/event-log.sh)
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

assert_executable() {
  local f="$WORKTREE/$1"
  if [ -x "$f" ]; then pass "file is executable: $1"
  else fail "file not executable: $1"; fi
}

assert_contains() {
  local f="$WORKTREE/$1" pattern="$2" label="$3"
  if [ ! -f "$f" ]; then fail "$label — file missing: $1"; return; fi
  if grep -qE "$pattern" "$f"; then pass "$label"
  else fail "$label (pattern: $pattern)"; fi
}

echo "=== #42: event log tests ==="
echo ""

# ── lib/event-log.sh exists ──────────────────────────────────────────────────

echo "--- lib/event-log.sh ---"

assert_file "lib/event-log.sh"
assert_executable "lib/event-log.sh"

# Script has log_event function
assert_contains "lib/event-log.sh" "log_event" \
  "defines log_event function"

# Script uses .superteam/events.ndjson
assert_contains "lib/event-log.sh" "events\.ndjson" \
  "references events.ndjson output file"

# Script emits ISO 8601 timestamp
assert_contains "lib/event-log.sh" "(date|ts|ISO)" \
  "includes timestamp logic"

# ── Functional: log_event appends valid NDJSON ────────────────────────────────

echo ""
echo "--- functional: log_event appends NDJSON ---"

# Create a temp repo dir to simulate log_event output
TMP_REPO=$(mktemp -d)
trap 'rm -rf "$TMP_REPO"' EXIT

# Source and invoke log_event, setting REPO_ROOT to our temp dir
REPO_ROOT="$TMP_REPO" bash "$WORKTREE/lib/event-log.sh" ticket_created ticket=TEST-1 user=alice 2>/dev/null
if [ $? -eq 0 ]; then pass "log_event exits 0"
else fail "log_event exits non-zero"; fi

EVENTS_FILE="$TMP_REPO/.superteam/events.ndjson"

if [ -f "$EVENTS_FILE" ]; then pass "creates .superteam/events.ndjson"
else fail "did not create .superteam/events.ndjson"; fi

if [ -f "$EVENTS_FILE" ]; then
  LINE=$(cat "$EVENTS_FILE")

  # Must be valid JSON-ish (starts with '{' and ends with '}')
  if echo "$LINE" | grep -qE '^\{.*\}$'; then pass "output is a JSON object on one line"
  else fail "output is not a single JSON object line"; fi

  # Must contain the event type
  if echo "$LINE" | grep -q '"event"'; then pass "contains \"event\" field"
  else fail "missing \"event\" field"; fi

  if echo "$LINE" | grep -q '"ticket_created"'; then pass "event type is ticket_created"
  else fail "event type not ticket_created"; fi

  # Must contain ts field
  if echo "$LINE" | grep -q '"ts"'; then pass "contains \"ts\" timestamp field"
  else fail "missing \"ts\" timestamp field"; fi

  # Must contain the key=val pairs as JSON fields
  if echo "$LINE" | grep -q '"ticket"'; then pass "key=val pair 'ticket' serialized as JSON key"
  else fail "key=val pair 'ticket' not serialized"; fi

  if echo "$LINE" | grep -q '"TEST-1"'; then pass "key=val pair value 'TEST-1' present"
  else fail "key=val pair value 'TEST-1' not present"; fi

  if echo "$LINE" | grep -q '"user"'; then pass "key=val pair 'user' serialized as JSON key"
  else fail "key=val pair 'user' not serialized"; fi
fi

# ── log_event appends multiple lines (does not overwrite) ────────────────────

echo ""
echo "--- functional: log_event appends (does not overwrite) ---"

TMP_REPO2=$(mktemp -d)
trap 'rm -rf "$TMP_REPO2"' EXIT

REPO_ROOT="$TMP_REPO2" bash "$WORKTREE/lib/event-log.sh" impl_started ticket=TEST-2 2>/dev/null
REPO_ROOT="$TMP_REPO2" bash "$WORKTREE/lib/event-log.sh" impl_completed ticket=TEST-2 2>/dev/null

EVENTS_FILE2="$TMP_REPO2/.superteam/events.ndjson"
if [ -f "$EVENTS_FILE2" ]; then
  LINE_COUNT=$(wc -l < "$EVENTS_FILE2" | tr -d ' ')
  if [ "$LINE_COUNT" -ge 2 ]; then pass "appends multiple lines (found $LINE_COUNT)"
  else fail "expected >= 2 lines, got $LINE_COUNT"; fi
else
  fail "events.ndjson not created on second invocation"
fi

# ── Supported event types mentioned in script ────────────────────────────────

echo ""
echo "--- lib/event-log.sh: supported event types documented ---"

for evt in ticket_created impl_started impl_completed spec_review_completed code_review_completed rework_triggered pr_opened pr_merged; do
  assert_contains "lib/event-log.sh" "$evt" \
    "event type '$evt' referenced in script"
done

# ── Agent prompt integration ─────────────────────────────────────────────────

echo ""
echo "--- agent prompt integration ---"

assert_contains "agents/superteam-implementer.md" "event-log\.sh" \
  "implementer agent references event-log.sh"

assert_contains "agents/superteam-implementer.md" "impl_started" \
  "implementer agent calls impl_started"

assert_contains "agents/superteam-implementer.md" "impl_completed" \
  "implementer agent calls impl_completed"

assert_contains "agents/superteam-planner.md" "event-log\.sh" \
  "planner agent references event-log.sh"

assert_contains "agents/superteam-planner.md" "ticket_created" \
  "planner agent calls ticket_created"

assert_contains "agents/superteam-spec-reviewer.md" "event-log\.sh" \
  "spec-reviewer agent references event-log.sh"

assert_contains "agents/superteam-spec-reviewer.md" "spec_review_completed" \
  "spec-reviewer agent calls spec_review_completed"

assert_contains "agents/superteam-code-reviewer.md" "event-log\.sh" \
  "code-reviewer agent references event-log.sh"

assert_contains "agents/superteam-code-reviewer.md" "code_review_completed" \
  "code-reviewer agent calls code_review_completed"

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
