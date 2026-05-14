#!/usr/bin/env bash
# lib/cleanup-helpers.sh — shell helpers for /superteam:cleanup
#
# Provides:
#   discover_worktrees    — list superteam-managed worktrees from parent dir
#   count_active_members  — count active members from superteam config
#
# Environment overrides (used by tests and CI):
#   SUPERTEAM_PARENT_DIR  — parent directory to scan for superteam-* dirs
#                           (default: dirname of repo root)
#   SUPERTEAM_CONFIG      — path to config JSON
#                           (default: ~/.claude/superteam/config.json)

# ── discover_worktrees ────────────────────────────────────────────────────────
# Prints each superteam-managed worktree path (one per line) found under the
# parent directory.  Prints a "no worktrees" message when none are found.
#
# Usage:
#   discover_worktrees
#
# Environment:
#   SUPERTEAM_PARENT_DIR — directory to scan (defaults to dirname of repo root)
discover_worktrees() {
  local repo_root
  repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

  local parent_dir="${SUPERTEAM_PARENT_DIR:-$(dirname "$repo_root")}"

  # Find sibling directories matching superteam-*
  local found=()
  while IFS= read -r dir; do
    found+=("$dir")
  done < <(find "$parent_dir" -maxdepth 1 -type d -name 'superteam-*' 2>/dev/null | sort)

  if [[ ${#found[@]} -eq 0 ]]; then
    echo "no worktrees found (0 worktrees in $parent_dir)"
    return 0
  fi

  for dir in "${found[@]}"; do
    echo "$dir"
  done
}

# ── count_active_members ──────────────────────────────────────────────────────
# Reads ~/.claude/superteam/config.json (or $SUPERTEAM_CONFIG) and prints the
# number of members with "status": "active".  Prints 0 when the config is
# absent or has no members array.
#
# Usage:
#   count_active_members
count_active_members() {
  local cfg="${SUPERTEAM_CONFIG:-$HOME/.claude/superteam/config.json}"

  if [[ ! -f "$cfg" ]]; then
    echo "0"
    return 0
  fi

  if command -v python3 &>/dev/null; then
    python3 - "$cfg" <<'PYEOF'
import json, sys

try:
    data = json.load(open(sys.argv[1]))
    members = data.get("members", [])
    active = sum(1 for m in members if m.get("status") == "active")
    print(active)
except Exception:
    print(0)
PYEOF
  else
    # Fallback: count "status": "active" occurrences (rough but safe)
    grep -c '"status"[[:space:]]*:[[:space:]]*"active"' "$cfg" 2>/dev/null || echo "0"
  fi
}
