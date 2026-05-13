#!/usr/bin/env bash
# hooks/session-start.sh
# Superteam SessionStart hook.
#
# Prints a compact digest when:
#   (a) the current working directory contains a .superteam/ subdirectory, OR
#   (b) there are open (non-completed/non-cancelled) superteam-named tasks in
#       ~/.claude/tasks/ (or the directory given by $SUPERTEAM_TASKS_ROOT).
#
# Silent when no superteam state is detected.
# Requires: jq, python3
#
# Usage (registered in .claude-plugin/plugin.json under hooks.SessionStart):
#   bash hooks/session-start.sh

set -euo pipefail

TASKS_ROOT="${SUPERTEAM_TASKS_ROOT:-${HOME}/.claude/tasks}"

# Returns 0 if cwd has a .superteam/ directory.
has_superteam_dir() {
    [[ -d "${PWD}/.superteam" ]]
}

# Collect all *.json files under TASKS_ROOT (up to 2 levels deep) that look
# like superteam tasks, then pipe them through Python for grouping/printing.
# Outputs the digest, or nothing if there are no open tasks.
run_digest() {
    # Build newline-separated list of candidate JSON file paths.
    local files
    files=$(find "$TASKS_ROOT" -maxdepth 2 -name "*.json" -type f 2>/dev/null || true)

    if [[ -z "$files" ]]; then
        return 0
    fi

    python3 - "$files" <<'PYEOF'
import sys, json, re, os

# sys.argv[1] is a newline-separated list of file paths.
paths = sys.argv[1].strip().split('\n') if sys.argv[1].strip() else []

SUBJECT_RE = re.compile(r'^(impl|spec-review|code-review)\(([A-Z]+-[0-9]+)\)')
STAGE_RANK  = {'impl': 1, 'spec-review': 2, 'code-review': 3}
CLOSED      = {'completed', 'cancelled'}

# ticket -> {stage, status, issues}
tickets = {}

for path in paths:
    try:
        with open(path) as fh:
            task = json.load(fh)
    except Exception:
        continue

    subject = task.get('subject', '')
    m = SUBJECT_RE.match(subject)
    if not m:
        continue

    stage  = m.group(1)
    ticket = m.group(2)
    status = task.get('status', 'unknown')

    entry = tickets.setdefault(ticket, {
        'stage': None, 'status': None, 'issues': False,
        'open_rank': 99,   # lowest rank seen among OPEN tasks (separate from closed)
        'fallback_stage': None, 'fallback_status': None,  # last closed stage seen
    })

    # Track lowest-ranked OPEN stage per ticket (= the active/current stage).
    # impl(1) → spec-review(2) → code-review(3); lower rank = earlier in pipeline.
    # Closed tasks are stored only as a fallback and MUST NOT influence open_rank.
    if status not in CLOSED:
        rank = STAGE_RANK.get(stage, 0)
        if rank < entry['open_rank']:
            entry['open_rank'] = rank
            entry['stage']     = stage
            entry['status']    = status
        if status == 'ISSUES_FOUND':
            entry['issues'] = True
    else:
        # Record closed task as fallback in case every stage is closed.
        entry['fallback_stage']  = stage
        entry['fallback_status'] = status

# Apply fallback: if no open stage was found, use the last closed stage.
for d in tickets.values():
    if d['stage'] is None and d['fallback_stage'] is not None:
        d['stage']  = d['fallback_stage']
        d['status'] = d['fallback_status']

open_tickets = {t: d for t, d in tickets.items()
                if d['status'] not in CLOSED and d['status'] is not None}
issues_list  = sorted(t for t, d in tickets.items() if d['issues'])

if not open_tickets:
    sys.exit(0)

print("🔖 superteam digest ──────────────────────────────")
print(f"   Open tickets : {len(open_tickets)}")

for ticket in sorted(open_tickets):
    d = open_tickets[ticket]
    print(f"   {ticket}  stage={d['stage']}  status={d['status']}")

if issues_list:
    print(f"   ⚠  ISSUES_FOUND on: {' '.join(issues_list)}")
else:
    print("   ✓  No ISSUES_FOUND")
PYEOF
}

# ── main ─────────────────────────────────────────────────────────────────────

# We need to know if there are open tasks *before* deciding to print.
# Run the digest; if it produces output we're done.
# If .superteam/ is present but no open tasks, still show a minimal digest.

if has_superteam_dir; then
    # Always show digest (may be empty of tasks).
    digest_output=$(run_digest 2>/dev/null || true)
    if [[ -n "$digest_output" ]]; then
        printf '%s\n' "$digest_output"
    else
        echo "🔖 superteam digest ──────────────────────────────"
        echo "   Open tickets : 0"
        echo "   ✓  No ISSUES_FOUND"
    fi
else
    # Only print if there are open tasks.
    digest_output=$(run_digest 2>/dev/null || true)
    if [[ -n "$digest_output" ]]; then
        printf '%s\n' "$digest_output"
    fi
fi
