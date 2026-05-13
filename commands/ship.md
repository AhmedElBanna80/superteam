# /superteam:ship

Finish and ship a completed ticket: verify all three pipeline tasks are approved, run the finishing-a-development-branch skill, optionally open a pull request, and optionally dispatch a ci-watcher agent.

**Usage:** `/superteam:ship <ticket>`

Where `<ticket>` is the ticket identifier (e.g. `TICKET-4`, `AUTH-2`).

---

## Step 1 — Resolve the task list

Locate the team's task directory:

```bash
TEAM_ID=$(basename "$(ls -1td ~/.claude/tasks/*/  2>/dev/null | head -1)")
TASKS_DIR="$HOME/.claude/tasks/$TEAM_ID"
echo "Tasks dir: $TASKS_DIR"
ls "$TASKS_DIR"
```

If `TASKS_DIR` is empty or missing, stop and tell the user: _"Cannot locate the task list. Make sure you are running inside an active superteam session."_

---

## Step 2 — Verify all three ticket tasks are approved

The pipeline for any ticket consists of exactly three tasks:

| Role | Subject pattern |
|---|---|
| Implementer | `impl(<ticket>)` |
| Spec reviewer | `spec-review(<ticket>)` |
| Code reviewer | `code-review(<ticket>)` |

For each of the three tasks, check that:
- `status == "completed"` (or `"done"`)
- `description` (first line) starts with `DONE` or `APPROVED`

```bash
TICKET="<ticket>"   # substitute the actual ticket argument
UNAPPROVED=()

for role in "impl" "spec-review" "code-review"; do
  task_file=$(grep -rl "\"$role($TICKET)\"" "$TASKS_DIR" 2>/dev/null | \
              sort -t/ -k1 -n | tail -1)

  if [ -z "$task_file" ]; then
    UNAPPROVED+=("$role($TICKET) — task not found")
    continue
  fi

  status=$(jq -r '.status // "unknown"' "$task_file")
  # Verdicts (DONE / APPROVED / ISSUES_FOUND) are written into the task's
  # .description field (first line).  Read that line to check approval.
  note=$(jq -r '.description // ""' "$task_file" | head -1)

  if [[ "$status" != "completed" && "$status" != "done" ]]; then
    UNAPPROVED+=("$role($TICKET) — status is '$status', not completed")
  elif ! echo "$note" | grep -qiE '^(DONE|APPROVED)'; then
    UNAPPROVED+=("$role($TICKET) — description does not start with DONE or APPROVED: $note")
  fi
done

if [ ${#UNAPPROVED[@]} -gt 0 ]; then
  echo "⛔  Cannot ship $TICKET — the following tasks are not approved:"
  for item in "${UNAPPROVED[@]}"; do
    echo "   • $item"
  done
  echo ""
  echo "Fix the outstanding tasks and re-run /superteam:ship $TICKET."
  exit 1
fi

echo "✓ All three tasks for $TICKET are approved."
```

If any task is missing or unapproved, **stop here**. Do not proceed to Step 3.

---

## Step 3 — Recover the branch and worktree

Extract the worktree path and branch from the impl task:

```bash
impl_file=$(grep -rl "\"impl($TICKET)\"" "$TASKS_DIR" 2>/dev/null | \
            sort -t/ -k1 -n | tail -1)
WORKTREE=$(jq -r '.description // ""' "$impl_file" | \
           grep '^WORKTREE:' | head -1 | sed 's/^WORKTREE: //')
BRANCH=$(jq -r '.description // ""' "$impl_file" | \
         grep '^BRANCH:' | head -1 | sed 's/^BRANCH: //')

if [ -z "$WORKTREE" ] || [ ! -d "$WORKTREE" ]; then
  echo "⚠  Could not resolve WORKTREE from the impl task. Falling back to current directory."
  WORKTREE="$(pwd)"
fi

echo "Worktree: $WORKTREE"
echo "Branch:   ${BRANCH:-<not recorded>}"
```

---

## Step 4 — Invoke `superpowers:finishing-a-development-branch`

Switch into the worktree and invoke the finishing skill. This skill handles final cleanup, squash/tidy commit history, and branch hygiene.

```bash
cd "$WORKTREE"
```

Now invoke the **`superpowers:finishing-a-development-branch`** skill. Follow all steps that skill prescribes (run tests, lint, build, commit any cleanup changes). The skill takes over from here until the branch is in a clean, shippable state.

> **If the skill reports any failures** (test failures, lint errors, build errors), **stop**. Do not open a PR or dispatch ci-watcher. Fix the failures, re-run the failing step of the skill, then re-run `/superteam:ship <ticket>` to re-attempt.

---

## Step 5 — Optional: open a pull request

Ask the user whether to create a GitHub pull request now. Use `AskUserQuestion`:

- **Question:** "Create a GitHub pull request for `<ticket>` (`$BRANCH` → main)?"
- **Header:** "Pull Request"
- **Options:**
  - **Yes — create PR now** — "Runs `gh pr create` with a conventional title and summary body."
  - **No — skip for now** — "Leave the branch pushed; you can run `gh pr create` manually later."

If the user picks **Yes**:

```bash
cd "$WORKTREE"

# Build a conventional commit-style title from the branch slug.
SLUG=$(echo "$BRANCH" | sed 's|feat/[^-]*-||')
PR_TITLE="feat($TICKET): $SLUG"

gh pr create \
  --title "$PR_TITLE" \
  --body "$(cat <<EOF
## Summary
- Implements $TICKET as specified.
- All three pipeline tasks (impl, spec-review, code-review) are approved.

## Test plan
- [ ] CI passes (lint + unit tests).
- [ ] Spec reviewer approved implementation matches spec.
- [ ] Code reviewer found no blocking issues.

🤖 Shipped via /superteam:ship
EOF
)" \
  --base main \
  --head "$BRANCH"
```

Print the PR URL after creation. If `gh pr create` fails (e.g. branch not pushed, no GitHub remote), show the error and continue — do not abort the whole ship sequence.

---

## Step 6 — Optional: dispatch ci-watcher

Ask the user whether to start a background ci-watcher agent:

- **Question:** "Dispatch a `ci-watcher` background agent to monitor CI for `<ticket>`?"
- **Header:** "CI Watcher"
- **Options:**
  - **Yes — dispatch ci-watcher** — "Spawns a background agent that polls CI status and notifies you when it passes or fails."
  - **No — skip** — "You can monitor CI manually in the GitHub Actions UI."

If the user picks **Yes**, dispatch the agent:

```bash
claude --agent ci-watcher --dangerously-skip-permissions -- \
  "Monitor CI for branch $BRANCH. Notify the team-lead when all checks pass or any check fails."
```

If the `ci-watcher` agent is not installed or the `claude --agent` call fails, print a warning and continue — this step is optional.

---

## Step 7 — Final summary

Print a completion summary:

```
✓ $TICKET shipped successfully.

  Branch:    $BRANCH
  Worktree:  $WORKTREE
  PR:        <PR URL or "skipped">
  CI watcher: <dispatched | skipped>

Next steps:
  • Watch CI at https://github.com/<owner>/<repo>/actions
  • After merge, run /superteam:gc to remove the worktree.
```

---

## Hard rules

- **Never proceed if any task is unapproved.** Stop at Step 2 and list the blocking tasks.
- **Never use `--no-verify`, `--force-push`, or hook-bypass flags.** If the finishing skill or push fails due to a hook, fix the underlying issue.
- **Never push to main directly.** Always push to the feature branch and open a PR.
- **Must stop if Step 4 (finishing skill) reports failures.** Do not open a PR against a broken branch.
- This command is idempotent: re-running it after a failed Step 5 is safe — it will re-confirm approval and re-attempt the PR/ci-watcher steps.
