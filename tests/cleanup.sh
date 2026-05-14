#!/usr/bin/env bash
# tests/cleanup.sh — TDD tests for commands/cleanup.md
# Run from the repo root: bash tests/cleanup.sh
# Exit code 0 = all pass, non-zero = failures.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CLEANUP_CMD="$REPO_ROOT/commands/cleanup.md"
LIB="$REPO_ROOT/lib/teardown-dispatch.sh"

PASS=0
FAIL=0
ERRORS=()

# ── helpers ────────────────────────────────────────────────────────────────────
assert_file_exists() {
  local label="$1" path="$2"
  if [[ -f "$path" ]]; then
    echo "  ✓ $label"
    ((PASS++)) || true
  else
    echo "  ✗ $label — file not found: $path"
    ((FAIL++)) || true
    ERRORS+=("FAIL: $label — file not found: $path")
  fi
}

assert_contains() {
  local label="$1" needle="$2" haystack="$3"
  if echo "$haystack" | grep -qF "$needle"; then
    echo "  ✓ $label"
    ((PASS++)) || true
  else
    echo "  ✗ $label"
    echo "      expected to contain: $needle"
    ((FAIL++)) || true
    ERRORS+=("FAIL: $label — '$needle' not found")
  fi
}

assert_contains_regex() {
  local label="$1" pattern="$2" haystack="$3"
  if echo "$haystack" | grep -qE "$pattern"; then
    echo "  ✓ $label"
    ((PASS++)) || true
  else
    echo "  ✗ $label"
    echo "      expected pattern: $pattern"
    ((FAIL++)) || true
    ERRORS+=("FAIL: $label — pattern '$pattern' not found")
  fi
}

assert_not_contains() {
  local label="$1" needle="$2" haystack="$3"
  if ! echo "$haystack" | grep -qF "$needle"; then
    echo "  ✓ $label"
    ((PASS++)) || true
  else
    echo "  ✗ $label"
    echo "      expected NOT to contain: $needle"
    ((FAIL++)) || true
    ERRORS+=("FAIL: $label — '$needle' unexpectedly found")
  fi
}

echo "=== tests/cleanup.sh ==="
echo ""

# ── T1: file existence ─────────────────────────────────────────────────────────
echo "▶ T1: commands/cleanup.md exists"
assert_file_exists "commands/cleanup.md exists" "$CLEANUP_CMD"

if [[ ! -f "$CLEANUP_CMD" ]]; then
  echo ""
  echo "FATAL: commands/cleanup.md not found — cannot continue remaining tests"
  echo "Results: $PASS passed, $FAIL failed"
  exit 1
fi

CONTENT="$(cat "$CLEANUP_CMD")"
echo ""

# ── T2: command declaration ────────────────────────────────────────────────────
echo "▶ T2: command declaration"
assert_contains "declares /superteam:cleanup" "/superteam:cleanup" "$CONTENT"
echo ""

# ── T3: discovery step ────────────────────────────────────────────────────────
echo "▶ T3: discovery step (worktrees + teammates + panes)"
assert_contains_regex "discovers managed worktrees" "superteam-\*|worktree" "$CONTENT"
assert_contains_regex "discovers active team members or teammates" "[Tt]eamm?ates?|[Mm]embers?|active.*team|team.*active" "$CONTENT"
assert_contains_regex "discovers open panes via multiplexer config" "multiplexer|config\.json|cmux|tmux|iTerm2|panes?" "$CONTENT"
echo ""

# ── T4: confirmation prompt (DESTRUCTIVE guard) ───────────────────────────────
echo "▶ T4: confirmation prompt (destructive guard)"
assert_contains_regex "requires confirmation before destructive action" "[Cc]onfirm|AskUserQuestion|yes|YES" "$CONTENT"
assert_contains_regex "labels operation as destructive" "[Dd]estructive|[Ww]arning|[Cc]annot be undone|irreversible" "$CONTENT"
echo ""

# ── T5: composes /superteam:gc logic ─────────────────────────────────────────
echo "▶ T5: composes /superteam:gc logic (no duplication)"
assert_contains_regex "invokes gc logic or references gc command" "gc|GC|garbage.collect|worktree remove" "$CONTENT"
assert_not_contains "does NOT re-implement worktree list (reuses gc.md)" "find \"\$PARENT_DIR\" -maxdepth 1 -type d -name" "$CONTENT"
echo ""

# ── T6: composes /superteam:teardown logic ───────────────────────────────────
echo "▶ T6: composes /superteam:teardown logic (no duplication)"
assert_contains_regex "invokes teardown logic or references teardown command" "[Tt]eardown|teardown-dispatch|close.*pane|pane.*close" "$CONTENT"
assert_contains "references teardown-dispatch.sh library" "teardown-dispatch" "$CONTENT"
echo ""

# ── T7: purge team config (F11) ───────────────────────────────────────────────
echo "▶ T7: purges team config when active-member count is zero"
assert_contains "references purge_team_config function" "purge_team_config" "$CONTENT"
assert_contains_regex "purges .claude/teams or .claude/tasks" "\.claude/teams|\.claude/tasks" "$CONTENT"
assert_contains_regex "checks active-member count before purge" "active.*member|member.*count|member.*zero|count.*zero|zero.*member|no.*member|member.*0" "$CONTENT"
echo ""

# ── T8: git branch -D for merged branches ────────────────────────────────────
echo "▶ T8: deletes merged feature branches"
assert_contains "invokes git branch -D" "git branch -D" "$CONTENT"
assert_contains_regex "only deletes merged branches" "[Mm]erged.*branch|branch.*merged" "$CONTENT"
echo ""

# ── T9: summary table at end ──────────────────────────────────────────────────
echo "▶ T9: produces summary table at end"
assert_contains_regex "shows summary at the end" "[Ss]ummary|[Ss]ummariz" "$CONTENT"
assert_contains_regex "summary covers worktrees removed" "worktree|removed|Removed" "$CONTENT"
assert_contains_regex "summary covers branches deleted" "[Bb]ranch|deleted|Deleted" "$CONTENT"
echo ""

# ── T10: empty state — nothing to do ─────────────────────────────────────────
echo "▶ T10: empty state handling (nothing to do)"
assert_contains_regex "handles empty state gracefully" "[Nn]othing to (clean|do|remove|gc)|no.*worktrees|[Nn]o eligible" "$CONTENT"
echo ""

# ── T11: reuse shared library, no duplication ────────────────────────────────
echo "▶ T11: reuses shared library (teardown-dispatch.sh) — no duplication"
assert_file_exists "lib/teardown-dispatch.sh exists (shared dependency)" "$LIB"
# Cleanup.md must reference the library, not copy its logic
assert_contains_regex "sources or references teardown-dispatch.sh" "teardown-dispatch\.sh|source.*teardown|teardown.*source" "$CONTENT"
echo ""

# ── T12: lib/cleanup-helpers.sh — shell helper for empty-state detection ──────
echo "▶ T12: lib/cleanup-helpers.sh provides shell helpers for cleanup"
CLEANUP_LIB="$REPO_ROOT/lib/cleanup-helpers.sh"
assert_file_exists "lib/cleanup-helpers.sh exists" "$CLEANUP_LIB"

if [[ -f "$CLEANUP_LIB" ]]; then
  # shellcheck source=/dev/null
  source "$CLEANUP_LIB"

  # T12a: discover_worktrees returns empty list when no superteam-* dirs exist
  echo ""
  echo "  ▷ T12a: discover_worktrees — empty state"
  TMP_DIR=$(mktemp -d)
  result=$(SUPERTEAM_PARENT_DIR="$TMP_DIR" discover_worktrees 2>&1 || true)
  assert_contains_regex "empty parent dir → no worktrees found" "none|empty|no.*worktree|0 worktree" "$result"
  rm -rf "$TMP_DIR"

  # T12b: discover_worktrees returns matching dirs when superteam-* exist
  echo ""
  echo "  ▷ T12b: discover_worktrees — eligible worktrees present"
  TMP_DIR2=$(mktemp -d)
  mkdir -p "$TMP_DIR2/superteam-ticket-99"
  mkdir -p "$TMP_DIR2/superteam-ticket-100"
  mkdir -p "$TMP_DIR2/other-project"  # should NOT be picked up
  result2=$(SUPERTEAM_PARENT_DIR="$TMP_DIR2" discover_worktrees 2>&1 || true)
  assert_contains "finds superteam-ticket-99" "superteam-ticket-99" "$result2"
  assert_contains "finds superteam-ticket-100" "superteam-ticket-100" "$result2"
  assert_not_contains "ignores non-superteam dirs" "other-project" "$result2"
  rm -rf "$TMP_DIR2"

  # T12c: count_active_members returns 0 when no team config exists
  echo ""
  echo "  ▷ T12c: count_active_members — no config"
  result3=$(SUPERTEAM_CONFIG="/tmp/no-such-cleanup-config-$$.json" count_active_members 2>&1 || true)
  assert_contains_regex "no config → 0 members" "^0$" "$result3"

  # T12d: count_active_members reads member count from config
  echo ""
  echo "  ▷ T12d: count_active_members — reads from config"
  TMP_CFG=$(mktemp /tmp/cleanup-cfg-XXXX.json)
  cat > "$TMP_CFG" <<'JSON'
{
  "team": "myteam",
  "members": [
    {"id": "agent-1", "role": "implementer", "status": "active"},
    {"id": "agent-2", "role": "reviewer",    "status": "active"}
  ]
}
JSON
  result4=$(SUPERTEAM_CONFIG="$TMP_CFG" count_active_members 2>&1 || true)
  assert_contains_regex "two active members → count 2" "^2$" "$result4"
  rm -f "$TMP_CFG"
fi
echo ""

# ── summary ───────────────────────────────────────────────────────────────────
echo "════════════════════════════════════════════"
echo "Results: $PASS passed, $FAIL failed"
if [[ ${#ERRORS[@]} -gt 0 ]]; then
  echo ""
  echo "Failures:"
  for e in "${ERRORS[@]}"; do
    echo "  • $e"
  done
fi
echo "════════════════════════════════════════════"

[[ $FAIL -eq 0 ]]
