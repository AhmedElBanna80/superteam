# Skill: superteam multiplexer-spawn

Spawn a new superteam teammate in the correct terminal pane for the active multiplexer. Reads the environment to detect `cmux`, `tmux`, `iTerm2`, or `none` (in-process), then opens a new surface/window/split and launches Claude Code inside it.

---

## When to invoke this skill

Explicit triggers:
- "spawn teammate `<name>`"
- "open a new pane for `<ticket>:<role>`"
- `/superteam:ticket <id>` — planner spawns 3 teammates per ticket

Implicit triggers (planner-owned — NO opt-out):
- **After `/superteam:ticket <id>`**: spawn impl, spec-review, code-review teammates.
- **After `ISSUES_FOUND`**: respawn the implementer in the same worktree.

---

## Detection logic

`lib/multiplexer-spawn.sh` uses the following priority order:

| Priority | Condition | Result |
|----------|-----------|--------|
| 1 | `$CMUX_WORKSPACE_ID` is non-empty | `cmux` |
| 2 | `$TMUX` is non-empty | `tmux` |
| 3 | `$TERM_PROGRAM == "iTerm.app"` | `iterm2` |
| 4 | (fallback) | `none` |

---

## Per-multiplexer cheat-sheet

### cmux — native (no CLI scripting)

Under `cmux claude-teams`, agent teams work out of the box: spawning a teammate
with the **native Agent tool** makes cmux render it as a split (with sidebar
metadata + notifications). Do **not** script the undocumented cmux-native surface
CLI — it is unsupported and fights the shim.

```text
# The planner spawns the teammate via the Agent tool:
Agent(name="AUTH-1:impl", cwd="/path/to/worktree", prompt=$(cat /path/to/prompt.md))
# cmux splits it automatically. The teammate sets its own pane title on claim:
#   printf '\033]0;AUTH-1:impl\007'
```

The `spawn` helper still prints this guidance for cmux:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/lib/multiplexer-spawn.sh" spawn "AUTH-1:impl" "/path/to/worktree" "/path/to/prompt.md"
```

### tmux

```bash
# Spawn a new window named AUTH-1:impl in current tmux session
bash "${CLAUDE_PLUGIN_ROOT}/lib/multiplexer-spawn.sh" spawn "AUTH-1:impl" "/path/to/worktree" "/path/to/prompt.md"

# Equivalent manual sequence:
SESSION=$(tmux display-message -p '#{session_id}')
tmux new-window -t "$SESSION" -n 'AUTH-1:impl' -c '/path/to/worktree' \
  "claude --dangerously-skip-permissions --print \$(cat '/path/to/prompt.md'); exec bash"
tmux send-keys -t 'AUTH-1:impl' "printf '\033]0;AUTH-1:impl\007'" Enter
```

### iTerm2

```bash
# Spawn a new split pane via AppleScript
bash "${CLAUDE_PLUGIN_ROOT}/lib/multiplexer-spawn.sh" spawn "AUTH-1:impl" "/path/to/worktree" "/path/to/prompt.md"

# Equivalent manual AppleScript:
osascript -e '
tell application "iTerm2"
  tell current window to tell current tab
    set _sess to (split horizontally with default profile)
    tell _sess
      write text "cd /path/to/worktree"
      write text "printf \"\\033]0;AUTH-1:impl\\007\""
      write text "claude --dangerously-skip-permissions ..."
    end tell
  end tell
end tell'
```

### none (in-process fallback)

When `multiplexer` is `none` (no external terminal mux detected), fall back to the
Agent tool. There are no separate panes; teammates share the lead session.

```
# Planner uses the Agent tool instead of a pane spawn:
Agent(
  agent_type = "claude-code",
  prompt     = $(cat '/path/to/prompt.md'),
  cwd        = '/path/to/worktree'
)
```

---

## Pane title discipline (F8 + F14)

Every spawned teammate **must** set its pane title to `<ticket>:<role>` immediately on
startup via OSC escape. This is required for `by-worktree` layout grouping.

```bash
printf '\033]0;<ticket>:<role>\007'
# Example:
printf '\033]0;AUTH-1:impl\007'
```

`lib/multiplexer-spawn.sh` emits this command automatically for cmux and tmux backends.
For iTerm2, the AppleScript `write text` call includes it. For `none`, the Agent tool
prompt includes the OSC instruction.

---

## Shell API

```bash
# Source the library to use individual functions
source "${CLAUDE_PLUGIN_ROOT}/lib/multiplexer-spawn.sh"

# Detect the active multiplexer (pure, no side effects)
mux=$(detect_multiplexer)   # → cmux | tmux | iterm2 | none

# Generate spawn commands without running them (pure, for display/audit)
get_spawn_commands "$mux" "AUTH-1:impl" "/worktree/path" "/prompt.md"

# Actually spawn (has side effects: creates panes, launches processes)
spawn_agent_in_tab "AUTH-1:impl" "/worktree/path" "/prompt.md"
```

---

## Direct invocation (from planner or shell)

```bash
bash "${CLAUDE_PLUGIN_ROOT}/lib/multiplexer-spawn.sh" spawn <name> <cwd> <prompt_file>
```

This is the canonical form used in `agents/superteam-planner.md` duty #1 (Naming).
