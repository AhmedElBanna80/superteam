#!/usr/bin/env bash
# lib/layout-dispatch.sh — Pure functions for superteam layout dispatch
#
# Sourced by commands/layout.md (via Bash) and tests/layout.sh.
# Also directly runnable: bash ${CLAUDE_PLUGIN_ROOT}/lib/layout-dispatch.sh <mode> [--dry-run]
# Zero dependencies beyond bash + standard POSIX tools.
#
# Public API:
#   validate_layout_mode <mode>           → exit 0 (valid) or 1 (invalid)
#   parse_ticket_groups  <pane-titles>    → "TICKET-N: agent-a agent-b ..." lines
#   get_layout_commands  <mode> <mux> <pane-titles>  → printable command list (display only)
#   layout_dispatch      <mode> <mux> <pane-titles>  → execute mux commands directly (no eval)
#
# Runnable entry point (when invoked directly, not sourced):
#   bash layout-dispatch.sh <mode> [--dry-run]
#     --dry-run   Print planned moves without executing. Reads pane titles from
#                 $SUPERTEAM_DRY_RUN_PANES env var (for testing) or live mux query.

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

      # Extract agent name: everything before the separator.
      # Separator is ONLY middle-dot (·) or ASCII dash (-) — no broader class.
      agent = $0
      # Remove " · TICKET-..." or " - TICKET-..." suffix (literal · or -)
      sub(/[[:space:]]+([·]|[-])[[:space:]]+TICKET-[A-Za-z0-9_-]+.*/, "", agent)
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
# _layout_dispatch_flat <multiplexer>
# No-op for flat mode — panes stay as-is.
# ---------------------------------------------------------------------------
_layout_dispatch_flat() {
  echo "Layout: flat (unchanged)"
}

# ---------------------------------------------------------------------------
# _layout_dispatch_by_worktree <multiplexer> <pane-titles>
# Calls mux commands directly — no eval, no string interpolation of
# user-controlled data into shell. Agent names and ticket IDs are passed
# as separate arguments to each command, never concatenated into a string
# that is then interpreted by a shell.
# ---------------------------------------------------------------------------
_layout_dispatch_by_worktree() {
  local mux="${1:-cmux}"
  local pane_titles="${2:-}"

  local groups_file
  groups_file=$(mktemp)
  parse_ticket_groups "$pane_titles" > "$groups_file"

  while IFS= read -r group_line; do
    [[ -z "$group_line" ]] && continue

    local ticket agents_str agent
    ticket=$(echo "$group_line" | cut -d: -f1)
    agents_str=$(echo "$group_line" | cut -d: -f2- | xargs)

    echo "# Grouping ticket: $ticket"

    case "$mux" in
      cmux)
        # Each argument is a separate word — no shell re-parsing of values.
        cmux new-split horizontal --name "${ticket}-group" 2>/dev/null || \
          echo "# (cmux new-split skipped — group may already exist)"
        for agent in $agents_str; do
          cmux move-surface --surface "${agent}" --pane "${ticket}-group" 2>/dev/null || \
            echo "# (cmux move-surface skipped for ${agent})"
        done
        ;;
      tmux)
        local anchor_pane_id=""
        for agent in $agents_str; do
          local pane_id
          pane_id=$(tmux list-panes -a -F '#{pane_title} #{pane_id}' 2>/dev/null \
            | awk -v a="$agent" '$1 == a {print $2; exit}')
          if [[ -z "$anchor_pane_id" ]]; then
            anchor_pane_id="$pane_id"
            echo "# $agent is anchor pane ($pane_id) for $ticket"
          elif [[ -n "$pane_id" && -n "$anchor_pane_id" ]]; then
            tmux join-pane -s "$pane_id" -t "$anchor_pane_id" 2>/dev/null || \
              echo "# (tmux join-pane skipped for ${agent})"
          fi
        done
        ;;
      iterm2)
        osascript -e 'tell application "iTerm2" to tell current window to create tab with default profile' \
          2>/dev/null || echo "# (iTerm2 tab creation skipped)"
        for agent in $agents_str; do
          osascript -e 'tell application "iTerm2" to tell current window to tell current tab to split horizontally with default profile' \
            2>/dev/null || echo "# (iTerm2 split skipped for ${agent})"
        done
        ;;
      *)
        echo "# Multiplexer '$mux' not supported for direct dispatch — skipping"
        ;;
    esac
  done < "$groups_file"

  rm -f "$groups_file"
}

# ---------------------------------------------------------------------------
# layout_dispatch <mode> <multiplexer> <pane-titles>
# Executes layout without eval: calls mux binaries directly with quoted args.
# User-controlled pane titles never flow through shell string interpretation.
# ---------------------------------------------------------------------------
layout_dispatch() {
  local mode="${1:-flat}"
  local mux="${2:-cmux}"
  local pane_titles="${3:-}"

  validate_layout_mode "$mode" || return 1

  echo "=== superteam:layout $mode ($mux) ==="
  echo ""

  case "$mode" in
    flat)
      _layout_dispatch_flat "$mux"
      ;;
    by-worktree)
      _layout_dispatch_by_worktree "$mux" "$pane_titles"
      ;;
  esac

  echo ""
  echo "Layout applied: $mode"
}

# ---------------------------------------------------------------------------
# _layout_main — Top-level entry point when script is invoked directly.
# Usage: bash layout-dispatch.sh <mode> [--dry-run]
#
# Reads multiplexer from ~/.claude/superteam/config.json (falls back to cmux).
# In --dry-run mode: uses $SUPERTEAM_DRY_RUN_PANES env var if set, otherwise
# queries the live multiplexer. Prints planned moves; does NOT execute them.
# ---------------------------------------------------------------------------
_layout_main() {
  local mode="${1:-}"
  local dry_run=0

  # Parse flags
  local -a remaining=()
  for arg in "$@"; do
    case "$arg" in
      --dry-run) dry_run=1 ;;
      *) remaining+=("$arg") ;;
    esac
  done
  mode="${remaining[0]:-}"

  # Validate mode (exits non-zero on invalid)
  validate_layout_mode "$mode" || exit 1

  # Read config
  local config="$HOME/.claude/superteam/config.json"
  local mux="cmux"
  if [[ -f "$config" ]]; then
    mux=$(jq -r '.multiplexer // "cmux"' "$config" 2>/dev/null || echo "cmux")
  fi

  echo "=== superteam:layout $mode ($mux) ==="
  echo ""

  if [[ "$dry_run" -eq 1 ]]; then
    # Dry-run: show planned moves without executing
    local pane_titles="${SUPERTEAM_DRY_RUN_PANES:-}"

    if [[ -z "$pane_titles" ]]; then
      # Try to discover from live multiplexer
      case "$mux" in
        cmux)
          pane_titles=$(cmux list-pane-surfaces --format '{{.Title}}' 2>/dev/null || echo "")
          ;;
        tmux)
          pane_titles=$(tmux list-panes -a -F '#{pane_title}' 2>/dev/null || echo "")
          ;;
        iterm2)
          pane_titles=$(osascript -e \
            'tell application "iTerm2" to tell current window to get name of every session of every tab' \
            2>/dev/null | tr ',' '\n' | xargs 2>/dev/null || echo "")
          ;;
        *)
          pane_titles=""
          ;;
      esac
    fi

    echo "# Dry-run: planned moves for '$mode' layout"
    echo ""
    get_layout_commands "$mode" "$mux" "$pane_titles"
    echo ""
    echo "Layout (dry-run): $mode — no commands executed"
  else
    # Live execution: query multiplexer and apply layout
    local pane_titles=""
    case "$mux" in
      cmux)
        pane_titles=$(cmux list-pane-surfaces --format '{{.Title}}' 2>/dev/null || echo "")
        ;;
      tmux)
        pane_titles=$(tmux list-panes -a -F '#{pane_title}' 2>/dev/null || echo "")
        ;;
      iterm2)
        pane_titles=$(osascript -e \
          'tell application "iTerm2" to tell current window to get name of every session of every tab' \
          2>/dev/null | tr ',' '\n' | xargs 2>/dev/null || echo "")
        ;;
      none|*)
        echo "Multiplexer '$mux' does not support pane manipulation — layout is a no-op."
        echo ""
        echo "Layout applied: $mode"
        exit 0
        ;;
    esac

    case "$mode" in
      flat)
        _layout_dispatch_flat "$mux"
        ;;
      by-worktree)
        _layout_dispatch_by_worktree "$mux" "$pane_titles"
        ;;
    esac

    echo ""
    echo "Layout applied: $mode"
  fi
}

# Run main only when the script is invoked directly (not sourced)
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  _layout_main "$@"
fi
