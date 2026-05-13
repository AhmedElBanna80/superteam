#!/usr/bin/env bash
# tests/ship-command.sh
# Validates that commands/ship.md exists and contains all required sections.
set -euo pipefail

PASS=0
FAIL=0
SHIP_MD="$(cd "$(dirname "$0")/.." && pwd)/commands/ship.md"

fail() { echo "FAIL: $1"; FAIL=$((FAIL + 1)); }
pass() { echo "  ok: $1"; PASS=$((PASS + 1)); }

# 1 — file exists
if [ -f "$SHIP_MD" ]; then
  pass "commands/ship.md exists"
else
  fail "commands/ship.md not found"
  echo ""
  echo "Results: 0 passed, 1 failed"
  exit 1
fi

# 2 — correct heading
if grep -q '^# /superteam:ship' "$SHIP_MD"; then
  pass "has top-level heading '# /superteam:ship'"
else
  fail "missing heading '# /superteam:ship'"
fi

# 3 — mentions ticket argument / usage
if grep -qiE 'usage|<ticket>|\`ticket\`|\[ticket\]' "$SHIP_MD"; then
  pass "documents <ticket> argument / usage"
else
  fail "no <ticket> argument / usage documentation found"
fi

# 4 — approval verification step present
if grep -qiE 'approved|all.*task|task.*approved|verif' "$SHIP_MD"; then
  pass "contains approval verification step"
else
  fail "missing approval verification step"
fi

# 5 — invokes finishing-a-development-branch skill
if grep -q 'finishing-a-development-branch' "$SHIP_MD"; then
  pass "invokes superpowers:finishing-a-development-branch"
else
  fail "missing invocation of superpowers:finishing-a-development-branch"
fi

# 6 — gh pr create (optional, gated)
if grep -qiE 'gh pr create|pull.request' "$SHIP_MD"; then
  pass "mentions 'gh pr create' (optional PR step)"
else
  fail "missing optional 'gh pr create' step"
fi

# 7 — confirmation / gating for gh pr create
if grep -qiE 'confirm|AskUser|prompt|optional|gated|gate' "$SHIP_MD"; then
  pass "gh pr create is gated behind confirmation / optional"
else
  fail "gh pr create not shown as optional / gated"
fi

# 8 — ci-watcher dispatch mentioned
if grep -qiE 'ci.?watcher|ci_watcher' "$SHIP_MD"; then
  pass "mentions ci-watcher dispatch"
else
  fail "missing ci-watcher dispatch"
fi

# 9 — hard-rules section (no --no-verify, no --force, safety)
if grep -qiE 'hard rule|never|must not|forbidden|stop' "$SHIP_MD"; then
  pass "contains hard-rules / safety guardrails section"
else
  fail "missing hard-rules / safety guardrails section"
fi

# 10 — approval gate reads .description, not .completionNote
#      (ISSUE 1: .completionNote is always empty; verdicts live in .description)
if grep -q '\.description' "$SHIP_MD" && ! grep -q '\.completionNote' "$SHIP_MD"; then
  pass "approval gate reads .description (not .completionNote)"
else
  fail "approval gate still uses .completionNote — must use .description for verdict field"
fi

# 11 — PR body heredoc allows variable expansion (<<EOF not <<'EOF')
#      (ISSUE 3: single-quoted heredoc prevents \$TICKET / \$BRANCH expansion)
if grep -q "<<'EOF'" "$SHIP_MD"; then
  fail "PR body uses <<'EOF' (single-quoted) — variables won't expand; use <<EOF"
else
  pass "PR body heredoc uses <<EOF (unquoted) — variables expand correctly"
fi

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
