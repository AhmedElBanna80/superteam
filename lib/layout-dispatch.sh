#!/usr/bin/env bash
# lib/layout-dispatch.sh — Pure functions for superteam layout dispatch
#
# Sourced by commands/layout.md (via Bash) and tests/layout.sh.
# Zero dependencies beyond bash + standard POSIX tools.
#
# Public API:
#   validate_layout_mode <mode>           → exit 0 (valid) or 1 (invalid)
#   parse_ticket_groups  <pane-titles>    → "TICKET-N: agent-a agent-b ..." lines
#   get_layout_commands  <mode> <mux> <pane-titles>  → shell commands to run
#   layout_dispatch      <mode> <mux> <pane-titles>  → execute commands

# ---------------------------------------------------------------------------
# validate_layout_mode <mode>
# Returns 0 if mode is supported, 1 otherwise.
# ---------------------------------------------------------------------------
validate_layout_mode() {
  local mode="${1:-}"
  case "$mode" in
    flat|by-worktree)
      return 0
      ;;
    *)
      echo "ERROR: unsupported layout mode '${mode}'. Valid modes: flat, by-worktree" >&2
      return 1
      ;;
  esac
}

# ---------------------------------------------------------------------------
# parse_ticket_groups <pane-titles>
# Input:  multi-line string, each line = "agent-name · TICKET-N" (or similar)
#         The separator can be · (U+00B7) or plain " - " or " - ".
# Output: one line per ticket: "TICKET-N: agent-a agent-b agent-c"
#
# Bash 3.2-compatible (macOS default): uses awk for grouping; no assoc arrays,
# no tmpdir, no trap — safe inside $() with set -euo pipefail.
# ---------------------------------------------------------------------------
parse_ticket_groups() {
  local pane_titles="${1:-}"
  # awk groups agents by ticket and emits sorted output.
  # Matches separator: middle-dot (U+00B7, UTF-8 0xC2 0xB7) or ASCII hyphen/dash.
  echo "$pane_titles" | awk '
    /TICKET-/ {
      # Extract ticket id
      ticket = ""
      if (match($0, /TICKET-[A-Za-z0-9_-]+/)) {
        ticket = substr($0, RSTART, RLENGTH)
      }
      if (ticket == "") next

      # Extract agent name: everything before the separator
      agent = $0
      # Remove " · TICKET-..." or " - TICKET-..." suffix
      sub(/[[:space:]]+([-]|[^[:space:]])[[:space:]]+TICKET-[A-Za-z0-9_-]+.*/, "", agent)
      # Trim leading/trailing whitespace
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", agent)
      if (agent == "") next

      # Accumulate
      if (groups[ticket] == "") {
        groups[ticket] = agent
        order[++count] = ticket
      } else {
        groups[ticket] = groups[ticket] " " agent
      }
    }
    END {
      # Sort ticket names (simple bubble sort for portability)
      n = count
      for (i = 1; i <= n; i++) {
        for (j = i+1; j <= n; j++) {
          if (order[i] > order[j]) {
            tmp = order[i]; order[i] = order[j]; order[j] = tmp
          }
        }
      }
      for (i = 1; i <= n; i++) {
        t = order[i]
        print t ": " groups[t]
      }
    }
  '
}

# ---------------------------------------------------------------------------
# get_layout_commands <mode> <multiplexer> <pane-titles>
# Returns shell commands (as a multi-line string) that arrange panes.
# Does NOT execute them — pure, safe to call in tests.
# ---------------------------------------------------------------------------
get_layout_commands() {
  local mode="${1:-flat}"
  local mux="${2:-cmux}"
  local pane_titles="${3:-}"

  case "$mode" in
    # ── FLAT ──────────────────────────────────────────────────────────────
    flat)
      # No structural changes; panes stay as-is.
      echo "# flat layout — no grouping required"
      echo "echo 'Layout: flat (unchanged)'"
      ;;

    # ── BY-WORKTREE ───────────────────────────────────────────────────────
    by-worktree)
      local groups
      groups=$(parse_ticket_groups "$pane_titles")

      case "$mux" in
        cmux)
          echo "# by-worktree layout via cmux"
          while IFS= read -r group_line; do
            [[ -z "$group_line" ]] && continue
            local ticket agents_str
            ticket=$(echo "$group_line" | cut -d: -f1)
            agents_str=$(echo "$group_line" | cut -d: -f2- | xargs)
            echo "# Group for $ticket"
            # Create a new cmux split for the ticket group
            echo "cmux new-split horizontal --name '${ticket}-group'"
            # Move each agent's surface into the group
            for agent in $agents_str; do
              echo "cmux move-surface --surface '${agent}' --pane '${ticket}-group'"
            done
          done <<< "$groups"
          ;;

        tmux)
          echo "# by-worktree layout via tmux"
          while IFS= read -r group_line; do
            [[ -z "$group_line" ]] && continue
            local ticket agents_str
            ticket=$(echo "$group_line" | cut -d: -f1)
            agents_str=$(echo "$group_line" | cut -d: -f2- | xargs)
            local first=1
            echo "# Group for $ticket"
            for agent in $agents_str; do
              if [[ $first -eq 1 ]]; then
                echo "# $agent is the anchor pane for $ticket"
                local anchor_agent="$agent"
                first=0
              else
                # join subsequent panes into the first pane's window
                echo "tmux join-pane -s \$(tmux list-panes -a -F '#{pane_title} #{pane_id}' | grep '^${agent} ' | awk '{print \$2}') -t \$(tmux list-panes -a -F '#{pane_title} #{pane_id}' | grep '^${anchor_agent} ' | awk '{print \$2}')"
              fi
            done
          done <<< "$groups"
          ;;

        iterm2)
          echo "# by-worktree layout via iTerm2 AppleScript"
          while IFS= read -r group_line; do
            [[ -z "$group_line" ]] && continue
            local ticket agents_str
            ticket=$(echo "$group_line" | cut -d: -f1)
            agents_str=$(echo "$group_line" | cut -d: -f2- | xargs)
            echo "# Group for $ticket"
            echo "osascript -e 'tell application \"iTerm2\" to tell current window to create tab with default profile'"
            for agent in $agents_str; do
              echo "osascript -e 'tell application \"iTerm2\" to tell current window to tell current tab to split horizontally with default profile'"
              echo "# send agent title: $agent · $ticket"
            done
          done <<< "$groups"
          ;;

        *)
          echo "# unknown multiplexer '$mux' — printing groups only"
          echo "$groups"
          ;;
      esac
      ;;
  esac
}

# ---------------------------------------------------------------------------
# layout_dispatch <mode> <multiplexer> <pane-titles>
# Executes the commands returned by get_layout_commands.
# ---------------------------------------------------------------------------
layout_dispatch() {
  local mode="${1:-flat}"
  local mux="${2:-cmux}"
  local pane_titles="${3:-}"

  validate_layout_mode "$mode" || return 1

  local cmds
  cmds=$(get_layout_commands "$mode" "$mux" "$pane_titles")

  echo "=== superteam:layout $mode ($mux) ==="
  echo "$cmds"
  echo ""
  echo "Executing layout commands..."
  eval "$cmds"
  echo "Layout applied: $mode"
}
