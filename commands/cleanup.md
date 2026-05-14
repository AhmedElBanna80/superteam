# /superteam:cleanup

You are running the `/superteam:cleanup` command — **full superteam session cleanup**.

This command composes `/superteam:gc`, `/superteam:teardown`, team config purge (F11), and merged branch deletion into a single end-to-end cleanup flow.

This command is **DESTRUCTIVE**: it permanently removes git worktrees, closes panes, purges team config, and deletes merged branches. You MUST require explicit confirmation before performing any destructive action.

---

## Step 0 — Source shared libraries

Resolve the repo root and source all required libraries:

```bash
REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
PARENT_DIR="$(dirname "$REPO_ROOT")"

# Locate lib/ — prefer plugin cache, fall back to repo-relative path
PLUGIN_BASE=$(ls -1dt ~/.claude/plugins/cache/superteam/superteam/*/lib 2>/dev/null | head -1)
if [ -n "$PLUGIN_BASE" ] && [ -f "$PLUGIN_BASE/teardown-dispatch.sh" ]; then
  LIB_DIR="$PLUGIN_BASE"
else
  LIB_DIR="$REPO_ROOT/lib"
fi

source "$LIB_DIR/teardown-dispatch.sh"
source "$LIB_DIR/cleanup-helpers.sh"
```

---

## Step 1 — Discovery

Collect a full inventory of what will be cleaned up across three dimensions:

### 1a — Managed worktrees

Use `discover_worktrees` from `lib/cleanup-helpers.sh` to list all `superteam-*` sibling directories:

```bash
WORKTREES=$(SUPERTEAM_PARENT_DIR="$PARENT_DIR" discover_worktrees)
```

Cross-reference with `git worktree list --porcelain` to confirm each directory is a real git worktree.

For each worktree, evaluate eligibility per `/superteam:gc` rules:
- **ELIGIBLE** — task chain fully approved (all impl/spec-review/code-review tasks `DONE` or `DONE_WITH_CONCERNS`) **and** branch merged into main.
- **WARN** — approved but branch not yet merged.
- **SKIP** — task chain still open or has `ISSUES_FOUND` / `BLOCKED`.

### 1b — Active team members

Read the team config to identify active teammates:

```bash
ACTIVE_MEMBERS=$(count_active_members)
echo "Active team members: $ACTIVE_MEMBERS"
```

The config is read from `~/.claude/superteam/config.json` (or `$SUPERTEAM_CONFIG`).

### 1c — Open multiplexer panes

Read the persisted multiplexer from config:

```bash
MUX=$(read_multiplexer)
echo "Multiplexer: $MUX"
```

The teardown dispatch library (`lib/teardown-dispatch.sh`) will handle all per-multiplexer pane enumeration in Step 4.

### Empty state — nothing to do

If there are no ELIGIBLE worktrees **and** no active members **and** the multiplexer is `none`:

```
Nothing to cleanup — no eligible worktrees, no active teammates, no open panes.
```

Then stop.

---

## Step 2 — Confirmation prompt (DESTRUCTIVE)

Show the user the full inventory and require explicit confirmation using `AskUserQuestion` before proceeding with any destructive action.

Build a summary of what will be acted on:

```
Cleanup inventory:

  Worktrees (ELIGIBLE for removal — approved + merged):
    • /path/to/superteam-ticket-3
    • /path/to/superteam-ticket-7

  Worktrees WARN (approved, branch not merged — will be SKIPPED):
    • /path/to/superteam-ticket-5

  Worktrees SKIP (task chain not complete — will be SKIPPED):
    • /path/to/superteam-ticket-8

  Active teammates to shut down: 2
  Multiplexer panes to close: <MUX>
  Team config to purge: ~/.claude/teams/<team>/  ~/.claude/tasks/<team>/
  Merged branches to delete: feat/issue-3-..., feat/issue-7-...
```

Then ask:

- **Question:** "The above inventory will be cleaned up. This is a DESTRUCTIVE operation — worktrees cannot be recovered without re-cloning, panes will be closed, and team config will be purged. Proceed with full cleanup?"
- **Header:** "Confirm cleanup — Destructive"
- **Options:**
  - **Yes — run full cleanup** — "Runs gc → teardown → purge → branch delete in sequence."
  - **No — cancel** — "Leaves everything untouched."

If the user selects **No**, print `Cleanup cancelled — nothing removed.` and stop.

---

## Step 3 — Invoke /superteam:gc logic (remove eligible worktrees)

Apply the gc logic from `/superteam:gc` to remove all ELIGIBLE worktrees (approved + merged). Do **not** duplicate the worktree-removal logic — run it as a composed step:

For each ELIGIBLE worktree:

```bash
git worktree remove "<path>" --force
```

Print progress:

```
[gc] Removing /path/to/superteam-ticket-3 … done.
[gc] Removing /path/to/superteam-ticket-7 … done.
```

If `git worktree remove` fails, print the error and continue to the next worktree. Do **not** abort the entire cleanup on a single failure.

Track removed count and any errors for the final summary.

---

## Step 4 — Invoke /superteam:teardown logic (close panes)

Apply the teardown logic from `/superteam:teardown` using `lib/teardown-dispatch.sh`. Do **not** duplicate dispatch logic — use the shared library:

```bash
source "$LIB_DIR/teardown-dispatch.sh"
MUX=$(read_multiplexer)
get_teardown_commands "$MUX" | bash
```

This will:
- **cmux**: close all teammate surfaces (skip lead pane).
- **tmux**: kill all teammate panes in the session (skip lead pane).
- **iTerm2**: close all sessions in the current tab except the lead session.
- **none**: print instructions for manual in-process teardown.

Print progress:

```
[teardown] Multiplexer: <MUX>. Closing teammate panes…
[teardown] Done.
```

---

## Step 5 — Purge team config (F11)

Once active teammate panes are closed, purge the persisted team config using `purge_team_config` from `lib/teardown-dispatch.sh`.

Before purging, check the active-member count:

```bash
ACTIVE_MEMBERS=$(count_active_members)
```

If `ACTIVE_MEMBERS` is zero (or all acknowledged shutdown), proceed with purge:

```bash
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
  echo "[purge] No team name found in config — skipping directory purge."
fi
```

`purge_team_config` removes:
- `~/.claude/teams/<team>/` — team member roster and config
- `~/.claude/tasks/<team>/` — team task state

It is **idempotent**: if directories are already absent it exits cleanly.

Print progress:

```
[purge] Team config purged: ~/.claude/teams/<team>/ ~/.claude/tasks/<team>/
```

---

## Step 6 — Delete merged feature branches

For each worktree that was successfully removed (ELIGIBLE + removed in Step 3), delete its local feature branch:

```bash
WORKTREE_BRANCH="<branch-name>"
MAIN_BRANCH="$(git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's|refs/remotes/origin/||' || echo 'main')"

# Only delete merged branches — guard against accidental data loss
if git branch -r --merged "$MAIN_BRANCH" 2>/dev/null | grep -q "$WORKTREE_BRANCH"; then
  git branch -D "$WORKTREE_BRANCH"
  echo "[branch] Deleted merged branch: $WORKTREE_BRANCH"
else
  echo "[branch] Skipping $WORKTREE_BRANCH — not confirmed merged into $MAIN_BRANCH"
fi
```

Do **not** delete branches for WARN or SKIP worktrees.

---

## Step 7 — Summary table

After all steps complete, print a summary table:

```
╔══════════════════════════════════════════════════════════════╗
║  /superteam:cleanup — Summary                                ║
╠══════════════════════════════════════════════════════════════╣
║  Worktrees removed:   2  [ticket-3, ticket-7]               ║
║  Worktrees skipped:   1  [ticket-8 — task chain incomplete]  ║
║  Worktrees warned:    1  [ticket-5 — branch not merged]      ║
║  Worktree errors:     0                                      ║
║  Panes closed:        <N> (multiplexer: <MUX>)              ║
║  Team config purged:  <team-name>                            ║
║  Branches deleted:    2  [feat/issue-3-..., feat/issue-7-...]║
║  Branch skip/errors:  0                                      ║
╚══════════════════════════════════════════════════════════════╝
```

If any step produced errors, list them after the table with remediation hints.

---

## Error handling

| Situation | Action |
|---|---|
| No eligible worktrees, no active members, no open panes | Print "Nothing to cleanup" and stop (see Step 1 empty state). |
| `git worktree remove` fails for a specific worktree | Print error, continue to next — do NOT abort entire cleanup. |
| `cmux` not found | Print error: "cmux not found. Is cmux installed and in PATH?" Skip teardown. |
| Not inside tmux when mux=tmux | Print error: "Not inside a tmux session." Skip teardown. |
| iTerm2 not running when mux=iterm2 | Print error: "iTerm2 does not appear to be running." Skip teardown. |
| Config missing | Fall back to `none` mode (see teardown.md Step 2). |
| `purge_team_config` permission error | Warn user: "Could not remove ~/.claude/teams/<team> — check permissions." Do NOT abort. |
| Branch not merged | Skip `git branch -D` — print skip message. |

---

## Notes

- **Never close the lead pane.** This command runs as the Claude Code lead session. The teardown dispatch library always protects the lead pane.
- **No `--no-verify` or hook bypass.** This command uses only shell primitives and git; no bypass flags are used.
- The config path can be overridden via `SUPERTEAM_CONFIG` (used by tests and CI).
- All multiplexer logic is handled by `lib/teardown-dispatch.sh` — do **not** duplicate dispatch logic here.
- All worktree discovery is handled by `lib/cleanup-helpers.sh` — do **not** duplicate discovery logic here.
- This command intentionally composes `/superteam:gc` and `/superteam:teardown` behaviour rather than duplicating it. Any bug fixes to those commands automatically benefit cleanup.
