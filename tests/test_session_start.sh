#!/usr/bin/env bash
# tests/test_session_start.sh
# Plain-bash test suite for hooks/session-start.sh
# Run: bash tests/test_session_start.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOK="${SCRIPT_DIR}/../hooks/session-start.sh"
FIXTURES="${SCRIPT_DIR}/fixtures/tasks"

pass=0
fail=0

# ── assertion helpers ──────────────────────────────────────────────────────
assert_empty() {
    local label="$1" actual="$2"
    if [[ -z "$actual" ]]; then
        echo "  PASS: $label"
        ((pass++))
    else
        echo "  FAIL: $label"
        echo "    expected empty output, got:"
        echo "    '$actual'"
        ((fail++))
    fi
}

assert_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        echo "  PASS: $label"
        ((pass++))
    else
        echo "  FAIL: $label"
        echo "    expected to contain: '$needle'"
        echo "    actual output:"
        echo "    '$haystack'"
        ((fail++))
    fi
}

assert_not_contains() {
    local label="$1" needle="$2" haystack="$3"
    if [[ "$haystack" != *"$needle"* ]]; then
        echo "  PASS: $label"
        ((pass++))
    else
        echo "  FAIL: $label"
        echo "    expected NOT to contain: '$needle'"
        echo "    actual output:"
        echo "    '$haystack'"
        ((fail++))
    fi
}

# ── guard: hook must exist ────────────────────────────────────────────────
if [[ ! -f "$HOOK" ]]; then
    echo "FAIL: hook not found at $HOOK"
    exit 1
fi

# ── test 1: no tasks, no .superteam dir → silent ──────────────────────────
echo "TEST 1: no superteam state → silent output"
tmpdir=$(mktemp -d)
output=$(cd "$tmpdir" && SUPERTEAM_TASKS_ROOT="${FIXTURES}/no-tasks" bash "$HOOK" 2>&1)
rmdir "$tmpdir"
assert_empty "no output when no state" "$output"

# ── test 2: open tasks → digest printed ───────────────────────────────────
echo "TEST 2: open tasks → digest contains ticket info"
output=$(SUPERTEAM_TASKS_ROOT="${FIXTURES}/open-ticket" bash "$HOOK" 2>&1)
assert_contains "digest header present"        "superteam digest"      "$output"
assert_contains "open ticket count present"    "Open tickets"          "$output"
assert_contains "TICKET-1 mentioned"           "TICKET-1"              "$output"
assert_contains "stage impl mentioned"         "impl"                  "$output"

# ── test 3: ISSUES_FOUND → warning line in digest ─────────────────────────
echo "TEST 3: ISSUES_FOUND task → warning appears"
output=$(SUPERTEAM_TASKS_ROOT="${FIXTURES}/issues-found" bash "$HOOK" 2>&1)
assert_contains "digest printed"               "superteam digest"      "$output"
assert_contains "ISSUES_FOUND warning"         "ISSUES_FOUND"          "$output"
assert_contains "TICKET-2 in warning"          "TICKET-2"              "$output"

# ── test 4: all tasks completed → silent ──────────────────────────────────
echo "TEST 4: completed tasks only → silent"
tmpdir=$(mktemp -d)
output=$(cd "$tmpdir" && SUPERTEAM_TASKS_ROOT="${FIXTURES}/completed-only" bash "$HOOK" 2>&1)
rmdir "$tmpdir"
assert_empty "silent when all completed" "$output"

# ── test 5: .superteam/ dir in cwd → digest even with no tasks ────────────
echo "TEST 5: .superteam/ dir in cwd → digest printed"
tmpdir=$(mktemp -d)
mkdir -p "${tmpdir}/.superteam"
output=$(cd "$tmpdir" && SUPERTEAM_TASKS_ROOT="${FIXTURES}/no-tasks" bash "$HOOK" 2>&1)
rm -rf "$tmpdir"
assert_contains "digest when .superteam dir" "superteam digest" "$output"

# ── test 6: open tasks → no ISSUES_FOUND line shows clean ─────────────────
echo "TEST 6: open tasks without ISSUES_FOUND → clean status"
output=$(SUPERTEAM_TASKS_ROOT="${FIXTURES}/open-ticket" bash "$HOOK" 2>&1)
assert_contains "no issues line" "No ISSUES_FOUND" "$output"

# ── test 7: impl=completed, spec-review=pending → digest shows spec-review ──
# Regression for stage-detection bug: closed tasks must not pollute open-rank
# tracking and cause the active (open) stage to be silently dropped.
echo "TEST 7: impl=completed + spec-review=pending → active stage is spec-review"
output=$(SUPERTEAM_TASKS_ROOT="${FIXTURES}/impl-completed-spec-pending" bash "$HOOK" 2>&1)
assert_contains "digest printed for partially-done ticket"  "superteam digest" "$output"
assert_contains "TICKET-3 appears in digest"               "TICKET-3"         "$output"
assert_contains "active stage is spec-review (not impl)"   "spec-review"      "$output"
assert_not_contains "completed impl stage not shown as active" "stage=impl" "$output"

# ── summary ───────────────────────────────────────────────────────────────
echo ""
echo "Results: ${pass} passed, ${fail} failed"
[[ "$fail" -eq 0 ]]
