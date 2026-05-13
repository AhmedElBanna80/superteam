#!/usr/bin/env bash
# lib/teardown-dispatch.sh — multiplexer-aware teardown logic for /superteam:teardown
#
# Provides three pure functions (no side-effects on source):
#   read_multiplexer   — reads multiplexer from config, returns "cmux|tmux|iterm2|none"
#   get_teardown_commands <mux> — prints the shell commands to close teammate panes
#   teardown_dispatch  — end-to-end: read config + print commands
#
# Environment overrides (used by tests):
#   SUPERTEAM_CONFIG   — path to config JSON (default: ~/.claude/superteam/config.json)
#
# This file is sourced by the test suite and by commands/teardown.md (via Bash).

# ── config path ───────────────────────────────────────────────────────────────
_superteam_config_path() {
  echo "${SUPERTEAM_CONFIG:-$HOME/.claude/superteam/config.json}"
}

# ── read_multiplexer ──────────────────────────────────────────────────────────
# Reads the "multiplexer" field from config.json.
# Falls back to "none" when the file is absent or the field is missing.
read_multiplexer() {
  local cfg
  cfg=$(_superteam_config_path)

  if [[ ! -f "$cfg" ]]; then
    echo "none"
    return 0
  fi

  local mux
  # Use Python3 if available (guaranteed on macOS); fall back to grep+sed.
  if command -v python3 &>/dev/null; then
    mux=$(python3 -c "
import json, sys
try:
    d = json.load(open('$cfg'))
    print(d.get('multiplexer', 'none'))
except Exception:
    print('none')
")
  else
    # Minimal grep fallback — works for the simple key-value format we write.
    mux=$(grep '"multiplexer"' "$cfg" | sed 's/.*"multiplexer"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')
    [[ -z "$mux" ]] && mux="none"
  fi

  echo "$mux"
}

# ── get_teardown_commands ─────────────────────────────────────────────────────
# Prints the shell snippet (as a string) that closes all teammate panes,
# skipping the lead pane.  Output is printed to stdout — caller decides
# whether to eval it or just display it.
#
# Usage: get_teardown_commands <multiplexer>
get_teardown_commands() {
  local mux="${1:-none}"

  case "$mux" in

    cmux)
      cat <<'CMUX_SCRIPT'
# /superteam:teardown — cmux backend
# List all pane surfaces, close every teammate surface (skip the lead pane).
# The lead pane is identified as the CURRENT cmux pane (the one running Claude
# Code as the session lead).  cmux list-pane-surfaces prints one surface ID
# per line; the current pane's surface ID is stored in $CMUX_SURFACE_ID by
# the cmux runtime.

LEAD_SURFACE="${CMUX_SURFACE_ID:-}"

surfaces=$(cmux list-pane-surfaces 2>/dev/null) || {
  echo "ERROR: cmux list-pane-surfaces failed. Is cmux running?" >&2
  exit 1
}

closed=0
skipped_lead=0

while IFS= read -r surface; do
  [[ -z "$surface" ]] && continue

  # Skip the lead pane
  if [[ -n "$LEAD_SURFACE" && "$surface" == "$LEAD_SURFACE" ]]; then
    skipped_lead=1
    echo "  [skip] lead pane: $surface"
    continue
  fi

  echo "  [close] cmux close-surface $surface"
  cmux close-surface "$surface" 2>/dev/null && ((closed++)) || \
    echo "  [warn] failed to close surface: $surface" >&2
done <<< "$surfaces"

echo "Teardown complete: $closed teammate pane(s) closed, lead pane skipped."
CMUX_SCRIPT
      ;;

    tmux)
      cat <<'TMUX_SCRIPT'
# /superteam:teardown — tmux backend
# Kill every pane in the current session except the lead pane.
# The lead pane is the CURRENT pane (the one running this command).

CURRENT_PANE=$(tmux display-message -p '#{pane_id}' 2>/dev/null) || {
  echo "ERROR: Not inside a tmux session." >&2
  exit 1
}
CURRENT_SESSION=$(tmux display-message -p '#{session_id}' 2>/dev/null)

# Collect all pane IDs in this session, excluding the lead pane.
panes=$(tmux list-panes -s -F '#{pane_id}' -t "$CURRENT_SESSION" 2>/dev/null | \
        grep -v "^${CURRENT_PANE}$") || true

closed=0

while IFS= read -r pane; do
  [[ -z "$pane" ]] && continue
  echo "  [close] tmux kill-pane -t $pane  (skip lead: $CURRENT_PANE)"
  tmux kill-pane -t "$pane" 2>/dev/null && ((closed++)) || \
    echo "  [warn] failed to kill pane: $pane" >&2
done <<< "$panes"

echo "Teardown complete: $closed teammate pane(s) closed, lead pane skipped."
TMUX_SCRIPT
      ;;

    iterm2)
      cat <<'ITERM2_SCRIPT'
# /superteam:teardown — iTerm2 backend
# Uses osascript (AppleScript) to close all iTerm2 split panes except the
# lead pane (the frontmost / active session).

osascript <<'APPLESCRIPT'
tell application "iTerm2"
  set _win to current window
  set _tab to current tab of _win
  set _lead to current session of _tab
  set _sessions to sessions of _tab

  set closedCount to 0
  repeat with _sess in _sessions
    if _sess is not equal to _lead then
      -- Skip lead pane; close all teammates
      tell _sess
        -- "close" terminates the session/pane
        close
      end tell
      set closedCount to closedCount + 1
    end if
  end repeat

  display notification "Teardown complete: " & closedCount & " teammate pane(s) closed." with title "superteam"
end tell
APPLESCRIPT
ITERM2_SCRIPT
      ;;

    none|*)
      cat <<'NONE_SCRIPT'
# /superteam:teardown — in-process (no multiplexer)
# Teammates are running in-process; there are no external panes to close.
# Instruct the user to end each teammate's session manually.

echo "Multiplexer: none (in-process mode)"
echo ""
echo "In-process teammates share this terminal and do not have separate panes."
echo "To stop a teammate: switch to it with Shift+Down and type /exit or Ctrl-C."
echo ""
echo "Lead pane is always skipped — this session is unaffected."
NONE_SCRIPT
      ;;
  esac
}

# ── teardown_dispatch ─────────────────────────────────────────────────────────
# End-to-end: reads multiplexer from config then prints the dispatch commands.
teardown_dispatch() {
  local mux
  mux=$(read_multiplexer)
  get_teardown_commands "$mux"
}
