# /superteam:layout

Invoke the superteam layout skill to arrange running teammate panes. Supports two modes: `flat` (default — one pane per agent, no changes) and `by-worktree` (group impl + spec-reviewer + code-reviewer of the same ticket into one split/tab).

---

## Usage

```
/superteam:layout [mode]
/superteam:layout flat
/superteam:layout by-worktree
```

If `[mode]` is omitted, reads the persisted preference from `~/.claude/superteam/config.json` (`config.layout` field). Falls back to `flat` if the file is absent.

---

## What this command does

1. **Reads config** — loads `~/.claude/superteam/config.json` to get `multiplexer` and `config.layout`.
2. **Validates mode** — rejects anything other than `flat` or `by-worktree`.
3. **Collects pane titles** — queries the live multiplexer for currently open panes. Titles must be in the form `<agent-name> · <ticket-id>` (set by each teammate on first action per F8).
4. **Groups by ticket** — for `by-worktree`, parses titles to identify which agents belong to which ticket.
5. **Emits mux commands** — generates and runs the right multiplexer primitives to arrange panes.
6. **Reports result** — prints a summary of what was applied.

---

## Step-by-step execution

### Step 0 — Resolve mode

```bash
CONFIG="$HOME/.claude/superteam/config.json"
MODE="${1:-}"   # command argument, if any

if [[ -z "$MODE" ]]; then
  if [[ -f "$CONFIG" ]]; then
    MODE=$(jq -r '.["config.layout"] // "flat"' "$CONFIG")
  else
    MODE="flat"
  fi
fi

echo "Layout mode: $MODE"
```

### Step 1 — Validate

```bash
case "$MODE" in
  flat|by-worktree) ;;
  *)
    echo "ERROR: unknown layout mode '$MODE'. Valid: flat, by-worktree"
    exit 1
    ;;
esac
```

### Step 2 — Identify multiplexer

```bash
MUX="cmux"   # default
if [[ -f "$CONFIG" ]]; then
  MUX=$(jq -r '.multiplexer // "cmux"' "$CONFIG")
fi
```

### Step 3 — Collect live pane titles

```bash
case "$MUX" in
  cmux)
    PANE_TITLES=$(cmux list-pane-surfaces --format '{{.Title}}' 2>/dev/null || echo "")
    ;;
  tmux)
    PANE_TITLES=$(tmux list-panes -a -F '#{pane_title}' 2>/dev/null || echo "")
    ;;
  iterm2)
    PANE_TITLES=$(osascript -e \
      'tell application "iTerm2" to tell current window to get name of every session of every tab' \
      2>/dev/null | tr ',' '\n' | xargs || echo "")
    ;;
  none|*)
    echo "Multiplexer '$MUX' does not support pane manipulation — layout is a no-op."
    exit 0
    ;;
esac
```

### Step 4 — Dispatch

```bash
REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
source "$REPO_ROOT/lib/layout-dispatch.sh"
layout_dispatch "$MODE" "$MUX" "$PANE_TITLES"
```

---

## Mode descriptions

| Mode | Description |
|---|---|
| `flat` | One tab/pane per teammate (no structural changes). Default. |
| `by-worktree` | Group impl + spec-reviewer + code-reviewer of the same ticket into one split/pane per ticket. |

---

## Config schema

`~/.claude/superteam/config.json` fields used by this command:

| Field | Type | Default | Description |
|---|---|---|---|
| `config.layout` | string | `"flat"` | Preferred layout mode. Set by `/superteam:setup`. |
| `multiplexer` | string | `"cmux"` | Terminal multiplexer. Set by `/superteam:setup`. |

---

## Example — switch to by-worktree

```
/superteam:layout by-worktree
```

Output (cmux, 2 tickets in flight):

```
=== superteam:layout by-worktree (cmux) ===
# Group for TICKET-1
cmux new-split horizontal --name 'TICKET-1-group'
cmux move-surface --surface 'impl-0' --pane 'TICKET-1-group'
cmux move-surface --surface 'spec-1' --pane 'TICKET-1-group'
cmux move-surface --surface 'code-2' --pane 'TICKET-1-group'
# Group for TICKET-2
cmux new-split horizontal --name 'TICKET-2-group'
cmux move-surface --surface 'impl-3' --pane 'TICKET-2-group'
cmux move-surface --surface 'spec-4' --pane 'TICKET-2-group'

Executing layout commands...
Layout applied: by-worktree
```

---

## Planner integration

The planner calls this command automatically:

- After spawning all initial teammates (team spawn).
- After adding a new ticket's teammate trio (`/superteam:ticket`).
- After rework retry (`/superteam:retry`).
- After worktree cleanup (`/superteam:gc`).

The planner reads `config.layout` from `config.json` to determine which mode to use.
