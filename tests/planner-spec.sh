#!/usr/bin/env bash
# tests/planner-spec.sh — Issue #52: consolidated team-management responsibilities
# Verifies that superteam-planner.md has a single prominent section near the top
# that documents all 5 team-management duties.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLANNER="$REPO_ROOT/agents/superteam-planner.md"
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

echo "=== Issue #52: planner team-management responsibilities section ==="
echo ""

# ── 1. Section heading exists near the top (within first 60 lines) ───────────
echo "--- Section heading ---"
check "planner.md has 'Team management responsibilities' heading" \
  "grep -qi 'team management responsibilities' \"$PLANNER\""

check "'Team management responsibilities' section appears within first 60 lines" \
  "head -60 \"$PLANNER\" | grep -qi 'team management responsibilities'"

echo ""

# ── 2. Duty 1 — Naming ────────────────────────────────────────────────────────
echo "--- Duty 1: Naming ---"
check "planner.md documents Naming duty (<ticket>:<role> for spawned teammates)" \
  "grep -qiE 'Naming|<ticket>:<role>' \"$PLANNER\""

check "planner.md states naming is idempotent on respawn" \
  "grep -qi 'idempotent' \"$PLANNER\""

echo ""

# ── 3. Duty 2 — Title sync ────────────────────────────────────────────────────
echo "--- Duty 2: Title sync ---"
check "planner.md documents Title sync duty" \
  "grep -qi 'title sync' \"$PLANNER\""

check "planner.md references OSC escape for pane title" \
  "grep -qE '\\\\033.0;|OSC' \"$PLANNER\""

echo ""

# ── 4. Duty 3 — Layout ────────────────────────────────────────────────────────
echo "--- Duty 3: Layout ---"
check "planner.md documents Layout duty" \
  "grep -qi 'Layout' \"$PLANNER\""

check "planner.md specifies layout must be called after every team spawn" \
  "grep -qE 'every.*spawn|every.*team spawn|after every team spawn' \"$PLANNER\""

check "planner.md specifies layout must be called after /superteam:ticket" \
  "grep -qE '/superteam:ticket' \"$PLANNER\""

check "planner.md specifies layout must be called after /superteam:retry" \
  "grep -qE '/superteam:retry' \"$PLANNER\""

check "planner.md specifies layout must be called after /superteam:gc" \
  "grep -qE '/superteam:gc' \"$PLANNER\""

echo ""

# ── 5. Duty 4 — Rework routing ───────────────────────────────────────────────
echo "--- Duty 4: Rework routing ---"
check "planner.md documents Rework routing duty" \
  "grep -qi 'Rework routing\|rework.*routing' \"$PLANNER\""

check "planner.md specifies ISSUES_FOUND triggers rework routing" \
  "grep -qi 'ISSUES_FOUND' \"$PLANNER\""

check "planner.md specifies rework task owner pre-pinned to original implementer" \
  "grep -qiE 'pre-pinned|original implementer' \"$PLANNER\""

echo ""

# ── 6. Duty 5 — Cleanup ──────────────────────────────────────────────────────
echo "--- Duty 5: Cleanup ---"
check "planner.md documents Cleanup duty" \
  "grep -qi 'Cleanup' \"$PLANNER\""

check "planner.md specifies /superteam:gc for cleanup" \
  "grep -qE '/superteam:gc' \"$PLANNER\""

check "planner.md specifies /superteam:teardown for cleanup" \
  "grep -qE '/superteam:teardown' \"$PLANNER\""

check "planner.md specifies cleanup triggers when active-member count hits zero" \
  "grep -qiE 'active.member|member count|hits zero|count.*zero' \"$PLANNER\""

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
