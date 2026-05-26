# /superteam:teardown

You are running the `/superteam:teardown` command. Your job is to gracefully close all **teammate** panes in the current superteam session, leaving the **lead pane** (this session) untouched.

Teardown is multiplexer-aware: you read the user's persisted multiplexer choice from `~/.claude/superteam/config.json` (written by `/superteam:setup`) and dispatch the correct close commands for that backend.

---

## Step 1 — Source the dispatch library and read the multiplexer

Run the following Bash to load `lib/teardown-dispatch.sh` and identify the active multiplexer. The library resolves the config path, falls back to `"none"` if the file is absent, and never exits non-zero on a missing config.

```bash
# Locate the plugin's lib/ directory (same resolution logic as setup.md Step 0)
PLUGIN_BASE=$(ls -1dt ~/.claude/plugins/cache/superteam/superteam/*/lib 2>/dev/null | head -1)
USER_BASE="$HOME/.claude/agents/../lib"   # manual-install fallback (rare)

# Prefer plugin lib
if [ -n "$PLUGIN_BASE" ] && [ -f "$PLUGIN_BASE/teardown-dispatch.sh" ]; then
  LIB_DIR="$PLUGIN_BASE"
elif [ -f "$HOME/.claude/agents/../lib/teardown-dispatch.sh" ]; then
  LIB_DIR="$HOME/.claude/agents/../lib"
else
  # Last resort: look relative to this command file (worktree / dev mode)
  LIB_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}" 2>/dev/null || echo "$0")")/../lib"
fi

source "$LIB_DIR/teardown-dispatch.sh"

MUX=$(read_multiplexer)
echo "Detected multiplexer: $MUX"
echo "Config: ${SUPERTEAM_CONFIG:-$HOME/.claude/superteam/config.json}"
```

Print the detected multiplexer to the user so they can confirm it matches their environment before anything is closed.

---

## Step 2 — Confirm with the user

Before closing any panes, tell the user:

> "I detected multiplexer: **`<MUX>`**. I will now close all teammate panes in this session, skipping the lead pane. Proceed?"

If the user says **No** / **Cancel** / anything negative → abort and print: `"Teardown cancelled. No panes were closed."`

If the user says **Yes** / **OK** / **Go** / **Proceed** → continue to Step 3.

> **If the config file is missing** (`~/.claude/superteam/config.json` does not exist), inform the user:
> "No superteam config found at `~/.claude/superteam/config.json`. Run `/superteam:setup` first to persist your multiplexer choice. Falling back to in-process mode (no panes to close)."
> Then proceed with `MUX=none`.

---

## Step 3 — Execute the teardown

Run the dispatch library to obtain and execute the teardown commands for the detected multiplexer.

```bash
# Source the library (already done in Step 1, but shown here for clarity)
# get_teardown_commands prints the shell snippet; pipe into bash to execute it.
get_teardown_commands "$MUX" | bash
```

### Per-multiplexer behaviour

#### cmux
- Uses the **tmux shim** cmux installs under `cmux claude-teams` — only documented verbs (`list-panes`, `kill-pane`), not undocumented cmux-native CLI.
- Calls `tmux display-message -p '#{pane_id}'` to capture the **lead pane ID** (the current pane).
- Calls `tmux list-panes -s` to enumerate session panes, then `tmux kill-pane -t <id>` for each teammate (lead skipped).
- Prints a summary: `"Teardown complete: N teammate pane(s) closed, lead pane skipped."`

#### tmux
- Calls `tmux display-message -p '#{pane_id}'` to capture the **lead pane ID**.
- Calls `tmux list-panes -s -F '#{pane_id}'` to enumerate all panes in the session.
- Calls `tmux kill-pane -t <id>` for every pane **except** the lead pane.
- Prints a summary.

#### iTerm2
- Runs an `osascript` (AppleScript) block that:
  1. Gets the **current (lead) session** of the current iTerm2 tab.
  2. Iterates all sessions in the same tab.
  3. Calls `close` on every session **except** the lead.
  4. Shows a macOS notification: `"Teardown complete: N teammate pane(s) closed."`
- The lead pane is always skipped because it is the `current session` of the tab.

#### none / in-process
- Prints an informational message: teammate panes are in-process and must be exited manually.
- Instructs: "Switch to each teammate with Shift+Down and type `/exit` or Ctrl-C."
- The lead pane is always unaffected.

---

## Step 4 — Purge team config (F11)

After the multiplexer panes are closed, purge the persisted team config so that stale member state does not accumulate across sessions.

### 4a — Send shutdown_request to every active member

Before removing files, signal each active member to shut down gracefully.  Use `SendMessage` to every member listed in `~/.claude/teams/<team>/config.json` with `type: "shutdown_request"`, then wait up to **10 seconds** for each `shutdown_response`.  Members that do not acknowledge within the timeout are considered stale and will be purged anyway.

```jsonc
// Example shutdown_request (repeat for each active member)
{ "type": "shutdown_request" }
```

### 4b — Remove team directories once member count is zero

Once all members have acknowledged (or the timeout has elapsed), call `purge_team_config` to delete:

- `~/.claude/teams/<team>/` — team roster and config (`config.json`)
- `~/.claude/tasks/<team>/` — team task state

```bash
# Source the library if not already done (Step 1 normally handles this)
# source "$LIB_DIR/teardown-dispatch.sh"

TEAM_NAME=$(python3 -c "
import json, sys
try:
    d = json.load(open('${SUPERTEAM_CONFIG:-$HOME/.claude/superteam/config.json}'))
    print(d.get('team', ''))
except Exception:
    print('')
" 2>/dev/null)

if [[ -n "$TEAM_NAME" ]]; then
  purge_team_config "$TEAM_NAME"
else
  echo "No team name found in config — skipping directory purge."
fi
```

`purge_team_config` is **idempotent**: if `~/.claude/teams/<team>/` and `~/.claude/tasks/<team>/` are already absent it exits cleanly with a "already purged" message.

---

## Step 5 — Final summary

After the teardown and purge run, print a one-line summary:

> "✓ Teardown complete. Multiplexer: `<MUX>`. Lead pane preserved. Team config purged."

If any pane failed to close, list the failures and suggest the user close them manually.
If the purge step failed, warn: "Could not remove team config directories — check permissions on `~/.claude/teams/` and `~/.claude/tasks/`."

---

## Error handling

| Situation | Action |
|---|---|
| `cmux` binary not found | Print error: "cmux not found. Is cmux installed and in PATH?" Abort. |
| Not inside a `tmux` session when mux=tmux | Print error: "Not inside a tmux session." Abort. |
| iTerm2 not running when mux=iterm2 | AppleScript will emit an error; print: "iTerm2 does not appear to be running." Abort. |
| Config missing | Fall back to `none` mode, inform user (see Step 2). |
| Partial failure (some panes closed, some not) | Print summary of what succeeded, list failures. Do NOT re-attempt automatically. |
| Member does not send `shutdown_response` within 10 s | Mark member as stale; proceed to purge anyway. |
| `purge_team_config` cannot remove directories (permission error) | Warn user: "Could not remove `~/.claude/teams/<team>` — check permissions." Do NOT abort the overall teardown. |

---

## Notes

- **Never close the lead pane.** The lead is the Claude Code session running this command. Closing it would terminate the user's entire session.
- **No `--no-verify` or hook bypass.** This command runs only shell primitives; no git hooks are involved.
- The config path can be overridden via the `SUPERTEAM_CONFIG` environment variable (used by tests and CI).
- The dispatch library (`lib/teardown-dispatch.sh`) is the single source of truth for all multiplexer logic — do not duplicate dispatch logic in this file.
