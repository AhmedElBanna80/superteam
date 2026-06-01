#!/usr/bin/env bash
# lib/multiplexer-spawn.sh — multiplexer-aware spawn logic for superteam teammates
#
# Provides three pure/side-effect-aware functions:
#   detect_multiplexer()                              → cmux|tmux|iterm2|none
#   get_spawn_commands <mux> <name> <cwd> <prompt>   → prints spawn commands (no side effects)
#   spawn_agent_in_tab <name> <cwd> <prompt>          → actually runs spawn via right backend
#
# Detection priority (highest → lowest):
#   1. $CMUX_WORKSPACE_ID set  → cmux
#   2. $TMUX set               → tmux
#   3. $TERM_PROGRAM=iTerm.app → iterm2
#   4. fallback                → none
#
# CLI usage (direct invocation):
#   bash lib/multiplexer-spawn.sh spawn <name> <cwd> <prompt_file>
#
# Environment overrides (used by tests):
#   CMUX_WORKSPACE_ID  — cmux workspace identifier (set by cmux runtime)
#   TMUX               — tmux socket path (set by tmux)
#   TERM_PROGRAM       — terminal program name (set by terminal emulator)
#
# This file is sourced by the test suite and invoked by agents/superteam-planner.md.

# ── _as_escape ────────────────────────────────────────────────────────────────
# Escapes a string for safe embedding in an AppleScript double-quoted string.
# Escapes: backslash → \\  and  double-quote → \"
_as_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

# ── detect_multiplexer ────────────────────────────────────────────────────────
# Checks environment variables to determine the active multiplexer.
# Returns: cmux | tmux | iterm2 | none
detect_multiplexer() {
  # Priority 1: cmux — CMUX_WORKSPACE_ID is set by the cmux runtime
  if [[ -n "${CMUX_WORKSPACE_ID:-}" ]]; then
    echo "cmux"
    return 0
  fi

  # Priority 2: tmux — TMUX socket path is set when inside a tmux session
  if [[ -n "${TMUX:-}" ]]; then
    echo "tmux"
    return 0
  fi

  # Priority 3: iTerm2 — TERM_PROGRAM is set by the terminal emulator
  if [[ "${TERM_PROGRAM:-}" == "iTerm.app" ]]; then
    echo "iterm2"
    return 0
  fi

  # Fallback: in-process (no external multiplexer)
  echo "none"
}

# ── get_spawn_commands ────────────────────────────────────────────────────────
# Prints the shell snippet that spawns a teammate in the right backend.
# Pure: no side effects — caller decides whether to eval or display.
#
# Usage: get_spawn_commands <multiplexer> <name> <cwd> <prompt_file>
#   multiplexer  — cmux|tmux|iterm2|none
#   name         — teammate pane title, e.g. "AUTH-1:impl"
#   cwd          — absolute working directory for the agent
#   prompt_file  — absolute path to the agent's prompt/CLAUDE.md
get_spawn_commands() {
  local mux="${1:-none}"
  local name="${2:-agent}"
  local cwd="${3:-$HOME}"
  local prompt_file="${4:-}"

  # Shell-quote paths so the emitted snippet is safe to run.
  local q_name q_cwd q_prompt
  q_name=$(printf '%q' "$name")
  q_cwd=$(printf '%q' "$cwd")
  q_prompt=$(printf '%q' "$prompt_file")

  case "$mux" in

    cmux)
      cat <<CMUX_SCRIPT
# multiplexer-spawn — cmux backend (native Agent tool)
# Under \`cmux claude-teams\`, agent teams work out of the box: spawning a
# teammate with the native Agent tool makes cmux render it as a split, with
# sidebar metadata + notifications. Do NOT script the undocumented cmux-native
# surface CLI — those commands are unsupported and fight the shim.
#
# Spawn teammate "${name}" via the Agent tool:
#
#   Agent(
#     name       = ${q_name},
#     cwd        = ${q_cwd},
#     prompt     = \$(cat ${q_prompt})
#   )
#
# cmux splits the new teammate automatically. Set the pane title from inside
# the teammate via the OSC escape it already runs on claim:
#   printf '\\033]0;${name}\\007'
echo "cmux: spawn ${q_name} via the Agent tool — cmux renders it as a native split"
echo "  cwd         : ${cwd}"
echo "  prompt_file : ${prompt_file}"
CMUX_SCRIPT
      ;;

    tmux)
      cat <<TMUX_SCRIPT
# multiplexer-spawn — tmux backend
# Spawns teammate ${q_name} in a new tmux window in the current session.

CURRENT_SESSION=\$(tmux display-message -p '#{session_id}' 2>/dev/null)

tmux new-window \\
  -t "\$CURRENT_SESSION" \\
  -n ${q_name} \\
  -c ${q_cwd} \\
  "claude --dangerously-skip-permissions --print \$(cat ${q_prompt}); exec bash"

# Set pane title via OSC escape (F14/F8 requirement)
tmux send-keys -t ${q_name} "printf '\\033]0;${name}\\007'" Enter
TMUX_SCRIPT
      ;;

    iterm2)
      # Escape values for AppleScript double-quoted string context (Issue 3 fix).
      local as_cwd as_name as_prompt
      as_cwd=$(_as_escape "$cwd")
      as_name=$(_as_escape "$name")
      as_prompt=$(_as_escape "$q_prompt")   # q_prompt is already shell-quoted

      cat <<ITERM2_SCRIPT
# multiplexer-spawn — iTerm2 backend
# Spawns teammate "${name}" in a new iTerm2 split pane via AppleScript.

osascript <<APPLESCRIPT
tell application "iTerm2"
  set _win to current window
  set _tab to current tab of _win
  -- Create a new split pane for the teammate
  tell _tab
    set _sess to (split horizontally with default profile)
    tell _sess
      -- Change to the working directory
      write text "cd \"${as_cwd}\""
      -- Set pane title (F14/F8 requirement)
      write text "printf '\\\\033]0;${as_name}\\\\007'"
      -- Launch Claude with the prompt
      write text "claude --dangerously-skip-permissions --print \\\$(cat ${as_prompt})"
    end tell
  end tell
end tell
APPLESCRIPT
ITERM2_SCRIPT
      ;;

    none|*)
      cat <<NONE_SCRIPT
# multiplexer-spawn — in-process fallback (multiplexer: none)
# No external multiplexer detected. Use the Agent tool instead of a pane spawn.
#
# Fallback: spawn teammate "${name}" via the Agent tool (in-process).
#
#   Agent(
#     agent_type = "claude-code",
#     prompt     = \$(cat ${q_prompt}),
#     cwd        = ${q_cwd}
#   )
#
# The Agent tool does not create a separate pane; the teammate shares this session.
echo "Multiplexer: none — use Agent tool to spawn ${q_name} in-process"
echo "  cwd         : ${cwd}"
echo "  prompt_file : ${prompt_file}"
NONE_SCRIPT
      ;;
  esac
}

# ── spawn_agent_in_tab ────────────────────────────────────────────────────────
# Detects the active multiplexer, then actually runs the spawn commands.
# This function has side effects (launches processes, creates panes).
#
# Usage: spawn_agent_in_tab <name> <cwd> <prompt_file>
#   name         — teammate pane title, e.g. "AUTH-1:impl"
#   cwd          — absolute working directory for the agent
#   prompt_file  — absolute path to the agent's prompt/CLAUDE.md
spawn_agent_in_tab() {
  local name="${1:?spawn_agent_in_tab requires a name}"
  local cwd="${2:?spawn_agent_in_tab requires a cwd}"
  local prompt_file="${3:?spawn_agent_in_tab requires a prompt_file}"

  local mux
  mux=$(detect_multiplexer)

  # Shell-quote paths to prevent injection when embedded in command strings (Issue 2 fix).
  local q_prompt
  q_prompt=$(printf '%q' "$prompt_file")

  echo "=== multiplexer-spawn: $name ($mux) ==="

  case "$mux" in
    cmux)
      # Native: cmux renders Agent-tool teammates as splits. No CLI scripting.
      echo "cmux — spawn '$name' via the Agent tool (rendered as a native split)"
      echo "  cwd         : $cwd"
      echo "  prompt_file : $prompt_file"
      echo ""
      echo "Use: Agent(name='$name', prompt=\$(cat $q_prompt), cwd='$cwd')"
      ;;

    tmux)
      local current_session
      current_session=$(tmux display-message -p '#{session_id}' 2>/dev/null) || {
        echo "ERROR: Not inside a tmux session." >&2
        return 1
      }
      tmux new-window \
        -t "$current_session" \
        -n "$name" \
        -c "$cwd" \
        "claude --dangerously-skip-permissions --print \$(cat $q_prompt); exec bash"
      tmux send-keys -t "$name" "printf '\\033]0;${name}\\007'" Enter
      ;;

    iterm2)
      # Escape values for AppleScript double-quoted string context (Issue 3 fix).
      local as_cwd as_name as_prompt
      as_cwd=$(_as_escape "$cwd")
      as_name=$(_as_escape "$name")
      as_prompt=$(_as_escape "$q_prompt")

      osascript <<APPLESCRIPT
tell application "iTerm2"
  set _win to current window
  set _tab to current tab of _win
  tell _tab
    set _sess to (split horizontally with default profile)
    tell _sess
      write text "cd \"${as_cwd}\""
      write text "printf '\\033]0;${as_name}\\007'"
      write text "claude --dangerously-skip-permissions --print \$(cat ${as_prompt})"
    end tell
  end tell
end tell
APPLESCRIPT
      ;;

    none|*)
      echo "Multiplexer: none — spawn '$name' via the Agent tool (in-process)"
      echo "  cwd         : $cwd"
      echo "  prompt_file : $prompt_file"
      echo ""
      echo "Use: Agent(agent_type='claude-code', prompt=\$(cat $q_prompt), cwd='$cwd')"
      ;;
  esac

  echo "Spawn complete: $name"
}

# ── CLI dispatch ──────────────────────────────────────────────────────────────
# Entrypoint when the script is run directly (not sourced).
# Usage: bash lib/multiplexer-spawn.sh spawn <name> <cwd> <prompt_file>
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  case "${1:-}" in
    spawn)
      if [[ $# -lt 4 ]]; then
        echo "Usage: $(basename "$0") spawn <name> <cwd> <prompt_file>" >&2
        exit 1
      fi
      spawn_agent_in_tab "$2" "$3" "$4"
      ;;
    *)
      echo "Usage: $(basename "$0") spawn <name> <cwd> <prompt_file>" >&2
      echo ""                                                          >&2
      echo "Subcommands:"                                              >&2
      echo "  spawn <name> <cwd> <prompt_file>  Spawn a teammate pane" >&2
      exit 1
      ;;
  esac
fi
