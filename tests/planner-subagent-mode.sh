#!/usr/bin/env bash
# tests/planner-subagent-mode.sh — Issue #67: planner detects subagent context
# Fixture-based; asserts planner spec contains detection block + behavior fork.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLANNER="$REPO_ROOT/agents/superteam-planner.md"
README="$REPO_ROOT/README.md"
PASS=0
FAIL=0
FAILURES=()

check() {
  local desc="$1"
  local cmd="$2"
  if eval "$cmd" 2>/dev/null; then
    echo "  PASS: $desc"
    ((PASS++)) || true
  else
    echo "  FAIL: $desc"
    FAILURES+=("$desc")
    ((FAIL++)) || true
  fi
}

echo "=== Issue #67: planner subagent detection + behavior fork ==="
echo ""

# ── 1. Detection block must exist near the top of planner.md ─────────────────
echo "--- Detection block ---"
check "planner.md contains 'subagent' keyword" \
  "grep -qi 'subagent' \"$PLANNER\""

check "planner.md mentions detection of subagent context" \
  "grep -qiE 'detect|detection' \"$PLANNER\""

check "planner.md references CLAUDE_SUBAGENT or equivalent env var for detection" \
  "grep -qiE 'CLAUDE_SUBAGENT|CLAUDE_AGENT_ID|subagent.*env|env.*subagent' \"$PLANNER\""

check "planner.md checks pane count or multiplexer state for detection" \
  "grep -qiE 'pane.count|list.*pane|tmux.*list|cmux.*list|pane.*0' \"$PLANNER\""

echo ""

# ── 2. Behavior fork must be documented ──────────────────────────────────────
echo "--- Behavior fork ---"
check "planner.md documents 'top-level' spawn path (multiplexer-spawn.sh)" \
  "grep -qE 'multiplexer-spawn\.sh|top.level' \"$PLANNER\""

check "planner.md documents 'subagent' spawn path (Agent tool / in-process)" \
  "grep -qiE 'in.process|Agent tool' \"$PLANNER\""

check "planner.md contains notice message for subagent mode" \
  "grep -qi 'Running in subagent mode' \"$PLANNER\""

check "planner.md states no multiplexer panes in subagent mode" \
  "grep -qiE 'no multiplexer pane|no.*pane' \"$PLANNER\""

echo ""

# ── 3. Frontmatter description updated ───────────────────────────────────────
echo "--- Frontmatter description ---"
check "planner.md frontmatter description mentions 'in-process'" \
  "head -10 \"$PLANNER\" | grep -qi 'in-process'"

echo ""

# ── 4. README updated with in-process definition ─────────────────────────────
echo "--- README documentation ---"
check "README.md defines 'in-process' spawning" \
  "grep -qiE 'in.process' \"$README\""

check "README.md clarifies no multiplexer pane per teammate in subagent mode" \
  "grep -qiE 'no multiplexer pane|subagent mode' \"$README\""

echo ""

# ── Summary ──────────────────────────────────────────────────────────────────
echo "Results: $PASS passed, $FAIL failed"
if [[ ${#FAILURES[@]} -gt 0 ]]; then
  echo ""
  echo "Failed checks:"
  for f in "${FAILURES[@]}"; do
    echo "  - $f"
  done
  exit 1
fi
exit 0
