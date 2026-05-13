# /superteam:gc

You are running the `/superteam:gc` command — **garbage-collect stale superteam worktrees**.

This command is **DESTRUCTIVE**: it permanently removes git worktrees from disk. Removing a worktree cannot be undone without re-cloning. You MUST require explicit confirmation before deleting anything.

---

## Step 0 — Locate the repo root

Resolve the repo root (the directory that contains `.superteam/` or the parent of all `superteam-*` sibling worktrees):

```bash
REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
PARENT_DIR="$(dirname "$REPO_ROOT")"
```

---

## Step 1 — Discover managed worktrees

Find all superteam-managed worktrees. Check two sources and merge the results:

**Source A — sibling directories matching `../superteam-*/`:**

```bash
find "$PARENT_DIR" -maxdepth 1 -type d -name 'superteam-*' | sort
```

**Source B — `.superteam/worktrees/` registry (if it exists):**

```bash
REGISTRY="$REPO_ROOT/.superteam/worktrees"
if [ -d "$REGISTRY" ]; then
  ls "$REGISTRY"
fi
```

Also verify each discovered path is actually registered as a git worktree:

```bash
git worktree list --porcelain
```

Cross-reference: only include directories that appear in `git worktree list` output (i.e., are real git worktrees, not stray directories).

If no managed worktrees are found, print:

```
Nothing to gc — no superteam-* worktrees are currently registered.
```

Then stop.

---

## Step 2 — Check each worktree's ticket chain status

For each discovered worktree, determine the ticket ID from the directory name (e.g., `superteam-ticket-3` → `TICKET-3`).

For each ticket, evaluate **two conditions**:

### Condition A — Task chain is fully approved

Search the shared task list for all tasks matching the ticket ID (impl, spec-review, code-review). All three must be `completed` status with a verdict of `DONE` or `DONE_WITH_CONCERNS` (not `ISSUES_FOUND`, `BLOCKED`, or `NEEDS_CONTEXT`).

Use `TaskList` to enumerate tasks, then `TaskGet` for each relevant task to read the completion note and confirm the verdict.

### Condition B — Branch is merged

Check whether the worktree's branch has been merged into the main branch:

```bash
WORKTREE_PATH="<path>"
WORKTREE_BRANCH="$(git -C "$WORKTREE_PATH" rev-parse --abbrev-ref HEAD 2>/dev/null)"
MAIN_BRANCH="$(git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's|refs/remotes/origin/||' || echo 'main')"

# Check if the branch tip is reachable from main
git -C "$REPO_ROOT" branch -r --merged "$MAIN_BRANCH" 2>/dev/null | grep -q "$WORKTREE_BRANCH" && echo "MERGED" || echo "NOT_MERGED"
```

Alternatively, if a GitHub PR exists, use `gh pr list --head "$WORKTREE_BRANCH" --state merged` to confirm.

### Classification

| Condition A | Condition B | Classification |
|---|---|---|
| ✅ approved | ✅ merged | **ELIGIBLE** — safe to remove |
| ✅ approved | ❌ not merged | **WARN** — approved but branch not yet merged |
| ❌ not approved | any | **SKIP** — task chain still open or has issues |

---

## Step 3 — Print the worktree summary table

Print a table of all discovered worktrees and their status:

```
Superteam worktrees:

  Ticket     Path                                        Status
  ─────────  ──────────────────────────────────────────  ─────────────────────
  TICKET-3   /Users/…/superteam-ticket-3                 ELIGIBLE (approved + merged)
  TICKET-4   /Users/…/superteam-ticket-4                 SKIP (code-review: ISSUES_FOUND)
  TICKET-5   /Users/…/superteam-ticket-5                 WARN (approved, branch not merged)
```

If there are no **ELIGIBLE** worktrees, print:

```
Nothing to gc — no worktrees are both approved and merged.
Skipped: <list of skipped/warned worktrees with reason>
```

Then stop (no prompt needed).

---

## Step 4 — Confirmation prompt (DESTRUCTIVE)

Before removing anything, you MUST ask the user for explicit confirmation using `AskUserQuestion`:

- **Question:** "The following worktrees are eligible for removal (approved + merged):\n\n<list of ELIGIBLE paths>\n\nThis is a destructive operation — removed worktrees cannot be recovered without re-cloning. Remove them all?"
- **Header:** "Confirm gc — Destructive"
- **Options:**
  - **Yes — remove all eligible worktrees** — "Runs `git worktree remove <path>` for each ELIGIBLE worktree."
  - **No — cancel** — "Leaves all worktrees untouched."

If the user selects **No**, print `gc cancelled — nothing removed.` and stop.

Also show any WARN worktrees in the question with a note:

> ⚠ TICKET-X is approved but its branch is not yet merged. It will be **skipped** automatically even if you confirm.

---

## Step 5 — Remove eligible worktrees

For each ELIGIBLE worktree (approved + merged), run:

```bash
git worktree remove "<path>" --force
```

Print progress for each:

```
Removing /Users/…/superteam-ticket-3 … done.
```

If `git worktree remove` fails (e.g., the path has uncommitted changes), print the error and continue to the next worktree. Do **not** abort the entire gc on a single failure.

---

## Step 6 — Final summary

After processing all eligible worktrees, print a summary:

```
gc complete.
  Removed:  2 worktree(s)  [TICKET-1, TICKET-3]
  Skipped:  1 worktree(s)  [TICKET-4 — task chain not fully approved]
  Warned:   1 worktree(s)  [TICKET-5 — branch not yet merged]
  Errors:   0
```

Then stop.
