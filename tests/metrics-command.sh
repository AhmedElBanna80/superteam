#!/usr/bin/env bash
# Tests for #42: /superteam:metrics command (commands/metrics.md)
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

echo "=== #42: /superteam:metrics command tests ==="
echo ""

# ── commands/metrics.md exists ───────────────────────────────────────────────

echo "--- commands/metrics.md structure ---"

assert_file "commands/metrics.md"

# Valid YAML frontmatter
assert_contains "commands/metrics.md" "^---$" \
  "has YAML frontmatter delimiter"

# Must have a heading matching the command name
assert_contains "commands/metrics.md" "^# /superteam:metrics" \
  "has correct command heading"

# Must reference events.ndjson as the data source
assert_contains "commands/metrics.md" "events\.ndjson" \
  "references events.ndjson as data source"

# ── Output sections: time-in-stage ───────────────────────────────────────────

echo ""
echo "--- metrics output: time-in-stage average ---"

assert_contains "commands/metrics.md" "(time.in.stage|impl_completed.*impl_started|avg.*impl|time.*average)" \
  "describes time-in-stage average computation"

assert_contains "commands/metrics.md" "(impl_completed|impl_started)" \
  "references impl_started/impl_completed events for timing"

# ── Output sections: rework count ────────────────────────────────────────────

echo ""
echo "--- metrics output: rework count ---"

assert_contains "commands/metrics.md" "rework" \
  "mentions rework in output"

assert_contains "commands/metrics.md" "rework_triggered" \
  "references rework_triggered event type"

# ── Output sections: per-ticket lifecycle table ───────────────────────────────

echo ""
echo "--- metrics output: per-ticket lifecycle table ---"

assert_contains "commands/metrics.md" "(lifecycle|per.ticket|table)" \
  "describes per-ticket lifecycle table"

assert_contains "commands/metrics.md" "ticket" \
  "references ticket in table"

# ── Slack-pasteable markdown output ──────────────────────────────────────────

echo ""
echo "--- metrics output: Slack-pasteable markdown ---"

assert_contains "commands/metrics.md" "(Slack|markdown|pasteable)" \
  "output described as Slack-pasteable markdown"

# Must include markdown table syntax or describe it
assert_contains "commands/metrics.md" "(\|.*\||##|###|\*\*)" \
  "output uses markdown formatting"

# ── /superteam:metrics is invokable ──────────────────────────────────────────

echo ""
echo "--- commands/metrics.md: invocation instructions ---"

# Should describe reading the events file
assert_contains "commands/metrics.md" "(read|cat|jq|awk|parse)" \
  "describes how to read/parse events.ndjson"

# Should specify the output format or sections
assert_contains "commands/metrics.md" "(## |### )" \
  "has markdown section headers"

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
