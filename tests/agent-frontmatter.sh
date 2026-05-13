#!/usr/bin/env bash
# tests/agent-frontmatter.sh
# CI: fails if any agent file is missing required Agent Teams tools in frontmatter.
#
# Common required tools (all 4 agents):
#   TaskList, TaskGet, TaskUpdate, SendMessage
# Planner-only extras:
#   TaskCreate, TeamCreate, Agent
set -euo pipefail

PASS=0
FAIL=0
AGENTS_DIR="$(cd "$(dirname "$0")/../agents" && pwd)"
COMMON_TOOLS=(TaskList TaskGet TaskUpdate SendMessage)
PLANNER_EXTRA_TOOLS=(TaskCreate TeamCreate Agent)

check_agent() {
  local file="$1"
  local name
  name=$(basename "$file")
  local tools_line
  tools_line=$(grep -m1 '^tools:' "$file" || true)

  if [ -z "$tools_line" ]; then
    echo "FAIL [$name]: no 'tools:' line found in frontmatter"
    FAIL=$((FAIL + 1))
    return
  fi

  local all_ok=1

  # Check common tools for every agent
  for tool in "${COMMON_TOOLS[@]}"; do
    if echo "$tools_line" | grep -qw "$tool"; then
      echo "  ok  [$name]: has $tool"
    else
      echo "FAIL [$name]: missing $tool  (tools line: $tools_line)"
      FAIL=$((FAIL + 1))
      all_ok=0
    fi
  done

  # Check planner-only extras
  if [[ "$name" == "superteam-planner.md" ]]; then
    for tool in "${PLANNER_EXTRA_TOOLS[@]}"; do
      if echo "$tools_line" | grep -qw "$tool"; then
        echo "  ok  [$name]: has $tool (planner-extra)"
      else
        echo "FAIL [$name]: missing $tool (planner-extra)  (tools line: $tools_line)"
        FAIL=$((FAIL + 1))
        all_ok=0
      fi
    done
  fi

  [ "$all_ok" -eq 1 ] && PASS=$((PASS + 1))
}

echo "=== agent-frontmatter: checking required tools in frontmatter ==="
for f in "$AGENTS_DIR"/superteam-*.md; do
  check_agent "$f"
done

echo ""
echo "Results: $PASS files fully passing, $FAIL individual checks failing"

if [ "$FAIL" -gt 0 ]; then
  echo "FAILED"
  exit 1
else
  echo "PASSED"
  exit 0
fi
