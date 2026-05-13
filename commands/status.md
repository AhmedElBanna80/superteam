# /superteam:status

You are running the `/superteam:status` command. Produce a live, Slack-pasteable Markdown status table for the current superteam run.

**Do not modify any files.** This is a read-only command.

## Step 1 — Locate the task list

Find the superteam task files using the following strategy, in order:

### Strategy A — team config lookup (preferred)

1. Determine the current project root: run `git rev-parse --show-toplevel`.
2. Read every `~/.claude/teams/*/config.json`. For each config, check if any member's `cwd` matches (or is a parent of) the project root, **or** if the team's `description` mentions "superteam".
3. For the best-matching team, extract `leadSessionId`.
4. Read all JSON files in `~/.claude/tasks/{leadSessionId}/`.

### Strategy B — broad scan (fallback)

If no matching team config is found, scan **all** `~/.claude/tasks/*/` for `*.json` files whose `subject` field matches the pattern `^(impl|spec-review|code-review)\([A-Z]+-[0-9]+\)`.

Run the scan via Bash:
```bash
find ~/.claude/tasks -maxdepth 2 -name "*.json" -type f \
  | xargs grep -l '"subject"' 2>/dev/null \
  | xargs grep -l '"impl\|spec-review\|code-review"' 2>/dev/null
```
Then read each candidate file.

## Step 2 — Parse tasks into tickets

For every JSON file found, extract:

| Field | JSON key | Notes |
|-------|----------|-------|
| **ticket** | `subject` | Regex: `^(impl\|spec-review\|code-review)\(([A-Z]+-[0-9]+)\)` — group 2 |
| **stage** | `subject` | Regex group 1: `impl`, `spec-review`, or `code-review` |
| **status** | `status` | e.g. `pending`, `in-progress`, `completed`, `ISSUES_FOUND` |
| **completionNote** | `completionNote` | May be absent |
| **owner** | _(derived)_ | See Step 3 |

Group tasks by **ticket ID**. For each ticket determine the **current stage**: the lowest-pipeline stage (impl < spec-review < code-review) that is not `completed` or `cancelled`.

## Step 3 — Derive owner

Map stage → default owner label using the team config `members` array when available:

| Stage | `agentType` to look for | Default label |
|-------|------------------------|---------------|
| `impl` | `superteam-implementer` | `implementer` |
| `spec-review` | `superteam-spec-reviewer` | `spec-reviewer` |
| `code-review` | `superteam-code-reviewer` | `code-reviewer` |

Use the matched member's `name` field if present; otherwise use the default label. If the team config is unavailable, use the default label.

## Step 4 — Build the last-note headline

For the current stage's task, extract `completionNote`. If present, use the **first sentence** (up to the first `.` or newline, whichever comes first, max 60 characters). If absent, show `—`.

## Step 5 — Print the table

Output a Markdown table in this exact format:

```
| Ticket   | Stage       | Owner        | Status      | Last Note                          |
|----------|-------------|--------------|-------------|-------------------------------------|
| TICKET-1 | impl        | implementer-1 | in-progress | Writing session-start hook          |
| TICKET-2 | spec-review | spec-reviewer | pending     | —                                   |
```

Rules:
- One row per ticket (showing the current/active stage only).
- Sort rows by ticket ID (alphabetical).
- Truncate "Last Note" to 60 characters with `…` if longer.
- For tickets where **all** tasks are `completed`, show stage as `✅ done` and status as `completed`.

## Step 6 — Print the summary line

After the table, print a single summary line:

```
X ticket(s) open  ·  Y completed  ·  Z ISSUES_FOUND
```

Where:
- **open** = tickets with at least one non-completed, non-cancelled task
- **completed** = tickets where all tasks are completed
- **ISSUES_FOUND** = tasks with status `ISSUES_FOUND` (may be >1 per ticket)

## Step 7 — Stop

Do not take any further action. Do not modify files, create branches, or run any commands beyond what is needed to read the task list.
