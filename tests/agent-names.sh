#!/usr/bin/env bash
# tests/agent-names.sh — F14: ticket-scoped agent names
# Verifies the <ticket>:<role> naming convention is applied throughout agent prompts.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
FAILURES=()

check() {
  local desc="$1"
  local result="$2"
  if [[ "$result" == "0" ]]; then
    echo "  PASS: $desc"
    ((PASS++))
  else
    echo "  FAIL: $desc"
    FAILURES+=("$desc")
    ((FAIL++))
  fi
}

echo "=== F14: ticket-scoped agent names ==="
echo ""

# ── 1. planner spawns teammates with <ticket>:<role> naming ──────────────────
echo "--- planner.md ---"
# Planner should reference <ticket>:<role> naming pattern
grep -q '<ticket>:<role>' "$REPO_ROOT/agents/superteam-planner.md" 2>/dev/null
check "planner.md contains '<ticket>:<role>' template string" "$?"

# Planner should name teammates like AUTH-1:impl, AUTH-1:spec, AUTH-1:review
grep -qE ':[impl|spec|review]' "$REPO_ROOT/agents/superteam-planner.md" 2>/dev/null
check "planner.md references :<role> suffix" "$?"

echo ""

# ── 2. implementer sets terminal title to <ticket>:<role> ────────────────────
echo "--- superteam-implementer.md ---"
grep -q 'printf' "$REPO_ROOT/agents/superteam-implementer.md" 2>/dev/null
check "implementer.md contains printf for title-set" "$?"

grep -qE "\\\\033\]0;" "$REPO_ROOT/agents/superteam-implementer.md" 2>/dev/null
check "implementer.md uses OSC escape \\033]0; for pane title" "$?"

grep -qE '<ticket>:<role>|<ticket>:impl' "$REPO_ROOT/agents/superteam-implementer.md" 2>/dev/null
check "implementer.md references <ticket>:<role> or <ticket>:impl title string" "$?"

echo ""

# ── 3. spec-reviewer sets terminal title to <ticket>:<role> ─────────────────
echo "--- superteam-spec-reviewer.md ---"
grep -q 'printf' "$REPO_ROOT/agents/superteam-spec-reviewer.md" 2>/dev/null
check "spec-reviewer.md contains printf for title-set" "$?"

grep -qE "\\\\033\]0;" "$REPO_ROOT/agents/superteam-spec-reviewer.md" 2>/dev/null
check "spec-reviewer.md uses OSC escape \\033]0; for pane title" "$?"

grep -qE '<ticket>:<role>|<ticket>:spec' "$REPO_ROOT/agents/superteam-spec-reviewer.md" 2>/dev/null
check "spec-reviewer.md references <ticket>:<role> or <ticket>:spec title string" "$?"

echo ""

# ── 4. code-reviewer sets terminal title to <ticket>:<role> ─────────────────
echo "--- superteam-code-reviewer.md ---"
grep -q 'printf' "$REPO_ROOT/agents/superteam-code-reviewer.md" 2>/dev/null
check "code-reviewer.md contains printf for title-set" "$?"

grep -qE "\\\\033\]0;" "$REPO_ROOT/agents/superteam-code-reviewer.md" 2>/dev/null
check "code-reviewer.md uses OSC escape \\033]0; for pane title" "$?"

grep -qE '<ticket>:<role>|<ticket>:review' "$REPO_ROOT/agents/superteam-code-reviewer.md" 2>/dev/null
check "code-reviewer.md references <ticket>:<role> or <ticket>:review title string" "$?"

echo ""

# ── 5. ticket.md documents the naming convention ────────────────────────────
echo "--- commands/ticket.md ---"
grep -qE '<ticket>:<role>|ticket.{0,10}:impl' "$REPO_ROOT/commands/ticket.md" 2>/dev/null
check "ticket.md documents <ticket>:<role> naming convention" "$?"

echo ""

# ── 6. README uses @<id>:impl naming ────────────────────────────────────────
echo "--- README.md ---"
grep -qE '@[A-Z]+-[0-9]+:impl|AUTH-1:impl' "$REPO_ROOT/README.md" 2>/dev/null
check "README.md uses @<id>:impl style naming (e.g. @AUTH-1:impl)" "$?"

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="

if [[ ${FAIL} -gt 0 ]]; then
  echo ""
  echo "Failed checks:"
  for f in "${FAILURES[@]}"; do
    echo "  - $f"
  done
  exit 1
fi

exit 0
