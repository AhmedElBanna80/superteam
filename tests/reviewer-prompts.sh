#!/usr/bin/env bash
# tests/reviewer-prompts.sh
# CI: fails if either reviewer agent is missing the scope-creep guardrail text.
set -euo pipefail

PASS=0
FAIL=0
AGENTS_DIR="$(cd "$(dirname "$0")/../agents" && pwd)"

SPEC_REVIEWER="$AGENTS_DIR/superteam-spec-reviewer.md"
CODE_REVIEWER="$AGENTS_DIR/superteam-code-reviewer.md"

# Key phrases that must appear in each reviewer agent
SCOPE_PHRASES=(
  "list every file changed"
  "belongs to the spec"
  "ISSUES_FOUND"
  "scope"
)

check_reviewer() {
  local file="$1"
  local name
  name=$(basename "$file")

  if [ ! -f "$file" ]; then
    echo "FAIL [$name]: file not found at $file"
    FAIL=$((FAIL + 1))
    return
  fi

  for phrase in "${SCOPE_PHRASES[@]}"; do
    if grep -qi "$phrase" "$file"; then
      echo "PASS [$name]: found scope-creep phrase: '$phrase'"
      PASS=$((PASS + 1))
    else
      echo "FAIL [$name]: missing scope-creep phrase: '$phrase'"
      FAIL=$((FAIL + 1))
    fi
  done

  # Check for the canonical PR #6 failure mode reference
  if grep -q "PR #6\|spurious\|outside the ticket" "$file"; then
    echo "PASS [$name]: found canonical failure mode reference"
    PASS=$((PASS + 1))
  else
    echo "FAIL [$name]: missing canonical failure mode reference (PR #6 / spurious / outside the ticket)"
    FAIL=$((FAIL + 1))
  fi
}

echo "=== Checking spec-reviewer for scope-creep guardrail ==="
check_reviewer "$SPEC_REVIEWER"

echo ""
echo "=== Checking code-reviewer for scope-creep guardrail ==="
check_reviewer "$CODE_REVIEWER"

echo ""
echo "Results: $PASS passed, $FAIL failed"
if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
exit 0
