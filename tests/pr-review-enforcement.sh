#!/usr/bin/env bash
# tests/pr-review-enforcement.sh
# CI: fails if agent prompts are missing the PR-review-enforcement instructions.
# Spec: issue #63 — wire team reviews into GitHub PR reviews.
set -euo pipefail

PASS=0
FAIL=0
AGENTS_DIR="$(cd "$(dirname "$0")/../agents" && pwd)"

SPEC_REVIEWER="$AGENTS_DIR/superteam-spec-reviewer.md"
CODE_REVIEWER="$AGENTS_DIR/superteam-code-reviewer.md"
IMPLEMENTER="$AGENTS_DIR/superteam-implementer.md"
PLANNER="$AGENTS_DIR/superteam-planner.md"

check() {
  local file="$1"
  local phrase="$2"
  local name
  name=$(basename "$file")

  if grep -qF -- "$phrase" "$file"; then
    echo "PASS [$name]: found: '$phrase'"
    PASS=$((PASS + 1))
  else
    echo "FAIL [$name]: missing: '$phrase'"
    FAIL=$((FAIL + 1))
  fi
}

# ── 1. Spec-reviewer must call `gh pr review` on verdict ──────────────────
echo "=== spec-reviewer: gh pr review wiring ==="
check "$SPEC_REVIEWER" "gh pr review"
check "$SPEC_REVIEWER" "--approve"
check "$SPEC_REVIEWER" "--request-changes"

# ── 2. Code-reviewer must call `gh pr review` on verdict ─────────────────
echo ""
echo "=== code-reviewer: gh pr review wiring ==="
check "$CODE_REVIEWER" "gh pr review"
check "$CODE_REVIEWER" "--approve"
check "$CODE_REVIEWER" "--request-changes"

# ── 3. Implementer must NOT use gh pr merge --auto and must document why ──
echo ""
echo "=== implementer: drop auto-merge from gh pr create flow ==="
# The implementer prompt must instruct NOT to enable auto-merge
check "$IMPLEMENTER" "Do not enable auto-merge"
# The implementer prompt must explain who enables it (the planner)
check "$IMPLEMENTER" "planner enables"
# Ensure the implementer section no longer mentions "gh pr merge --auto"
if grep -q "gh pr merge --auto" "$IMPLEMENTER"; then
  echo "FAIL [$(basename "$IMPLEMENTER")]: still contains 'gh pr merge --auto' — must be removed"
  FAIL=$((FAIL + 1))
else
  echo "PASS [$(basename "$IMPLEMENTER")]: 'gh pr merge --auto' correctly absent"
  PASS=$((PASS + 1))
fi

# ── 4. Planner must have duty #6: enable auto-merge after both reviews ────
echo ""
echo "=== planner: duty #6 — enable auto-merge after both reviewers approve ==="
check "$PLANNER" "gh pr merge"
check "$PLANNER" "both"
# Must mention spec-review AND code-review (or reviewers) in this context
check "$PLANNER" "spec-review"

# ── 5. README must document the one-time branch-protection setup ──────────
echo ""
echo "=== README: branch protection setup documentation ==="
README="$(cd "$(dirname "$0")/.." && pwd)/README.md"
check "$README" "required_approving_review_count"

echo ""
echo "Results: $PASS passed, $FAIL failed"
if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
exit 0
