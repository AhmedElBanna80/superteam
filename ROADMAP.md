# Superteam Roadmap

Current version: **0.3.0** (released). Next milestone: **0.4.0**.

The v0.4 release is split into two waves. **Wave 1 fixes reliability bugs surfaced in a live 9-agent / 3-ticket trial run on 2026-05-13.** Until those land, no new workflow commands ship — broken agents make new commands moot. **Wave 2 ships the workflow ergonomics** that v0.4 was originally scoped for.

---

## Wave 1 — Reliability (v0.4.0-alpha → v0.4.0)

Goal: get a 9-agent, 3-ticket parallel run from 33% completion to 100% completion.

### TICKET-0 — Agent definition fixes

| Fix | Problem | Resolution |
|---|---|---|
| **F1** | All 4 agent files' `tools:` frontmatter omit `TaskList, TaskGet, TaskUpdate, SendMessage`. Agents cannot participate in Agent Teams task lists. | Commit the patched `tools:` lines (already applied locally to both `agents/*.md` and the plugin cache). |
| **F2** | Reviewer agents systematically violate `blockedBy` — they mark blocked tasks completed without doing work (observed on 5 of 6 reviewers). | Open each reviewer agent's system prompt with a hard guardrail: *"BEFORE anything else, call `TaskGet`. If `blockedBy` is non-empty, immediately go idle without claiming."* |
| **F3** | Reviewers complete tasks silently — no verdict message sent to team-lead. | Add to reviewer prompts: *"You MUST send the verdict via `SendMessage` to `team-lead` BEFORE calling `TaskUpdate(completed)`. Silent completion is a discipline violation."* |
| **F4** | Implementer agents go idle without claiming, 2 of 3 in the trial. | Add to implementer prompt: *"After claim, you MUST cd into the worktree and write a failing test BEFORE going idle. Do not idle until tests pass and a completion note has been sent."* |
| **F5** | Team + task list don't survive `cmux claude-teams --resume`. | Investigate whether this is a plugin or platform issue. If platform, document in README; if plugin, persist team config to repo's `.superteam/` for re-hydration. |
| **F6** | Setup wizard prints the launch command but doesn't persist the user's multiplexer choice or model overrides anywhere downstream commands can read. | Write chosen multiplexer + per-agent model overrides to `~/.claude/superteam/config.json` at the end of the wizard. |
| **F9** | F2 guardrail wording is too literal: agents read "if `blockedBy` is non-empty → idle" and refuse to proceed even when all blockers are COMPLETED. TaskGet still returns historical `blockedBy:` entries after dependencies complete. | Rewrite guardrail to: "Call TaskGet on each entry in your task's blockedBy list. If ANY of them has status `pending` or `in_progress`, idle. If all are `completed`, proceed." Add to TICKET-0 / reviewer prompt fix. |
| **F11** | After `/superteam:gc` and `/superteam:teardown`, the Claude Code team config file (`~/.claude/teams/<team>/config.json`) still lists every spawned teammate as a "member". cmux's UI reads this and renders `24 teammates` long after every agent has shut down — gives the user wrong information about who is active. | Extend `/superteam:teardown` (or add a new step to `/superteam:gc`) to call `TeamDelete` once the active-member count hits zero, OR per-member purge once the framework exposes one. Prerequisite: gracefully shut down every active member via `SendMessage({type: "shutdown_request"})` and await acknowledgement before `TeamDelete`. Already attempted live this session — `TeamDelete` blocked because 4 members hadn't honored shutdown. |
| **F10** | Tests depend on PWD-relative state outside their fixtures: `tests/test_session_start.sh` TEST 1 and TEST 4 ran the hook from the test's own cwd (repo root, which has a `.superteam/` directory). Passed locally because impl-2 ran from a worktree without that dir; CI failed immediately. | Hermetic-test rule: every test that runs a shell script must `cd` into a `mktemp -d` directory first (unless the test explicitly needs a fixed cwd). Add to `agents/superteam-implementer.md` discipline. Could be enforced via a `tests/conftest.sh`-style helper. |
| **F7a** | Review issues get ignored. Today's planner re-queues a generic impl task with feedback embedded as a single string; the implementer can read it once and forget — no mechanism makes sure each issue is actually addressed. | Restructure rework task descriptions so EACH reviewer issue is its own checklist line. The implementer's completion note MUST reference every issue line and either show the fix or explain why it's deferred. Reviewer at loop-back checks the checklist before re-approving. Bake into `agents/superteam-implementer.md` and the rework task template in `commands/retry.md`. |
| **F7b** | The original implementer doesn't get the feedback directly. Any free implementer can grab the rework task and lose context. | Planner discipline: on `ISSUES_FOUND`, re-add the impl task with `owner` pre-set to the original implementer's `agent name` (read from the prior impl task's `owner` field). Send a direct `SendMessage` to that implementer containing the verdict body. The rework task does NOT enter the free-claim pool. |
| **F7c** | After rework, a different reviewer might pick up the re-review and miss the original context — the rework gets fresh-eyes approval that doesn't actually verify the fixes. | Planner discipline: re-review task is owner-pinned to the SAME reviewer (`spec-X` or `code-X`) who issued the original `ISSUES_FOUND` verdict. That reviewer already has the issues in their head; they must verify each one was addressed before re-approving. Implemented via owner-pinning on the re-review task, same as F7b's implementer pinning. |

### TICKET-0 deliverables

- Patched `agents/superteam-{planner,implementer,spec-reviewer,code-reviewer}.md`
- Strengthened reviewer + implementer system prompts (F2–F4)
- `~/.claude/superteam/config.json` written by setup wizard (F6)
- New smoke test `tests/agent-frontmatter.sh` — CI fails if any agent file is missing required tools
- Version bump to `0.4.0-alpha`

**Exit criterion:** spin up a 9-agent 3-ticket trial; all 3 pipelines (impl → spec-review → code-review) complete successfully with verdict messages delivered. Then bump to `0.4.0`.

---

## Wave 2 — Workflow Ergonomics (v0.4.1 → v0.4.x)

Goal: replace manual task-list editing with one slash command per common operation. Zero new dependencies (pure bash + markdown). Team-adoption ready (digests are Slack-pasteable).

### TICKET-1 — `/superteam:status` + `SessionStart` hook
- Reads shared task list, groups by ticket, renders a Slack-pasteable markdown table (Ticket | Stage | Owner | Status | Last note).
- `SessionStart` hook prints a 5-line digest on session resume when a `.superteam/` dir or open superteam tasks exist; silent otherwise.

### TICKET-2 — `/superteam:ticket <id> <spec>` (full planning session)
- Planner enters discovery: reads relevant code, asks the user at least one clarifying question.
- Writes refined spec to `.superteam/specs/<id>.md` with sections: Context, Goals, Scope, Out-of-scope, Files-likely-touched, Verification.
- Provisions worktree at `../superteam-<id>/` on `feat/<id>-<slug>` off main.
- Drops the 3-task chain with `blockedBy` set and `WORKTREE:` embedded; reviewers verify against the refined spec, not the raw user input.

### TICKET-3 — `/superteam:retry <ticket>` (closes review-loop via F7a/b/c)

**Three discipline rules baked in:**

1. **F7a — Issues are checklisted, not glommed.** The latest `ISSUES_FOUND` verdict body is parsed into one task-list line per issue. Rework task description = a markdown checklist of those lines. Implementer's completion note MUST tick each line.
2. **F7b — Original implementer owns the rework.** The rework `impl(<ticket>)` task is created with `owner` = prior impl task's owner (the original author). Planner also sends a direct `SendMessage` to that implementer with the full verdict. Task does NOT enter the free-claim pool.
3. **F7c — Original reviewer owns the re-review.** The follow-up `spec-review` or `code-review` task is created with `owner` = the reviewer who originally returned `ISSUES_FOUND`. They have the context to verify each item was addressed.
- **Already partially implemented** during the 2026-05-13 trial run by `impl-3` at commit `d3b2865` on branch `feat/ticket-3-retry-cmd`. Needs the F7 owner-routing addition + spec + code review, then merge.

### TICKET-4 — `/superteam:ship <ticket>`
- Verifies all 3 tasks for `<ticket>` are approved.
- Invokes `superpowers:finishing-a-development-branch` skill.
- Optional `gh pr create`, gated behind a confirmation.
- Optional dispatch of `ci-watcher` background agent.
- **Post-merge cleanup** (planner-owned, runs after PR merges into main):
  - `git worktree remove <ticket-worktree>` — drop the per-ticket worktree.
  - Send `shutdown_request` to the ticket's 3 teammates (impl-X / spec-X / code-X) so they terminate.
  - Invoke `superteam:layout` to close the now-empty ticket group (frees the multiplexer pane).
  - Skipped if PR not yet merged (planner polls `gh pr view <pr>` or accepts a webhook hint).

### TICKET-5 — `/superteam:gc`
- Lists worktrees under `../superteam-*/` (or `.superteam/worktrees/`).
- For each, checks whether its task chain is approved + merged.
- Confirmation prompt, then `git worktree remove`.

### TICKET-6 — `/superteam:teardown` (multiplexer-aware)
- Reads persisted multiplexer choice (from F6).
- Closes all teammate panes via the right backend:
  - **cmux:** `cmux list-pane-surfaces` + `cmux close-surface`
  - **tmux:** `tmux kill-pane`
  - **iTerm2:** AppleScript or iTerm2 Python API
- Skips the lead pane.

### TICKET-7 — Layout skill `superteam:layout` (preferred layout + modes)

A single skill that the planner can call when spawning a team OR the user can invoke directly to re-arrange an existing team. Two parts:

**A. Layout modes (user picks one):**

| Mode | Description | Use case |
|---|---|---|
| `flat` | One tab/pane per teammate (today's default). | Simple, debugging individual agents. |
| `by-worktree` | All teammates working on the same ticket (`impl(TICKET-N)`, `spec-review(TICKET-N)`, `code-review(TICKET-N)`) grouped into one parent pane / split per ticket. | Multiple tickets in flight — watch a ticket's full pipeline at once. |
| `by-role` *(future)* | Group all implementers together, all spec-reviewers together, all code-reviewers together. | Side-by-side comparison of how each role is progressing. |

**B. Selection + persistence:**

1. **Setup wizard adds a third prompt:** "Preferred team layout? [flat / by-worktree]" — saved to `~/.claude/superteam/config.json` (the persistence introduced in F6).
2. **Per-spawn override:** the planner reads `config.json` when it spawns a team; user can also override per-session by invoking the skill: *"start the team with layout by-worktree"* or */superteam:layout by-worktree*.
3. **Re-arrange on demand:** invoking `superteam:layout <mode>` against a running team moves existing panes to match the requested mode without re-spawning.

**C. Multiplexer dispatch (same pattern as TICKET-6, reads persisted choice from F6):**

| Multiplexer | Group / split primitive | Move primitive |
|---|---|---|
| **cmux** | `cmux new-split <direction>` | `cmux move-surface --surface ... --pane ...` |
| **tmux** | `tmux split-window` | `tmux join-pane -s <src> -t <dst>` |
| **iTerm2** | `split` via AppleScript / Python API | move tab between split panes via Python API |

**D. Triggers:**
- Explicit: "organize the layout", "group agents by ticket", "tidy panes", `/superteam:layout <mode>`, "switch to flat layout".
- Implicit (planner-owned, MUST always apply, no opt-out):
  - On team spawn: planner invokes the layout skill once *after* all initial teammates are spawned. Result: impl + spec-reviewer + code-reviewer of TICKET-N share one pane/split.
  - On `/superteam:ticket <new-id>`: planner invokes the layout skill again after dropping the new ticket's 3 tasks and spawning new teammates. The new ticket's trio joins as its own group in the same workspace.
  - On `/superteam:retry <ticket>`: planner ensures the rework teammate(s) land in their ticket's existing group.
- This makes **the planner accountable for layout, not the user**. Per `agents/superteam-planner.md` v0.4: "After spawning teammates, you MUST invoke `superteam:layout` to group them by ticket. Layout is part of team setup, not optional polish."

**E. Prerequisite — F8: surfaces must carry agent names.** Today cmux/tmux surface titles read `superteam:superteam-implementer` (the agent *type*) for every implementer — there is no way to distinguish `impl-0` from `impl-1` from the multiplexer side. Before the layout skill can do anything useful, each teammate must rename its pane on first action to `<agent-name> · <ticket-id>` (e.g., `impl-2 · TICKET-2`). Add to all 3 teammate system prompts (implementer / spec-reviewer / code-reviewer) a "FIRST RUN: send a `printf` escape that sets the terminal title to your agent name + ticket id." Then the layout skill can grep titles and group by ticket.

**F. Files to create:**
- `skills/layout/SKILL.md` — skill prompt + per-multiplexer dispatch logic.
- `commands/layout.md` — slash command that invokes the skill with the mode argument.
- Extension to `commands/setup.md` — add the layout prompt.
- Extension to `agents/superteam-planner.md` — **add planner-owned layout responsibility**:
  - At team spawn: after spawning teammates, IMMEDIATELY call `superteam:layout <persisted-mode>`. Do not consider the team "ready" until layout has been applied.
  - At `/superteam:ticket`: after dropping the 3-task chain and spawning the new teammates, call `superteam:layout <persisted-mode>` again to integrate the new trio.
  - At `/superteam:retry`: ensure the rework teammate(s) end up in the existing group of their ticket (no new pane created; rework is in-place).
  - At `/superteam:gc`: after removing worktrees, call the layout skill to close empty groups.

---

## User-personal automation (NOT in the plugin)

These belong in the maintainer's personal dotfiles / shell config — they are workflow conveniences for *this* repo's owner, not behavior we ship to plugin users.

- **Auto-merge PRs that pass CI.** Use `gh pr merge <N> --auto --merge` per PR, OR enable a personal cron / GitHub Action **in a separate dotfiles repo** that auto-merges PRs labelled `auto-merge` after status checks go green. Do NOT add this workflow to `superteam/.github/workflows/`.
- **Local post-merge cleanup script.** A personal `~/.local/bin/superteam-post-merge` helper that runs `git worktree prune`, cleans up local team task lists, etc. This is *separate* from the planner-owned cleanup that ships in `/superteam:ship` — that one runs inside the team session.

The plugin keeps the same posture for everyone: opt-in `/superteam:ship` flow with explicit confirmation prompts, no implicit auto-merge.

## Backlog (post-0.4, ordered roughly by interest)

- **Persist model overrides across plugin updates** — wizard currently mutates plugin cache, lost on `claude /plugin update`. Move overrides to `~/.claude/superteam/config.json` + apply via `SessionStart` hook.
- **CI smoke test** — GitHub Action validates plugin.json + agent frontmatter + command syntax on every PR.
- **Decomposer agent** — optional teammate that splits large feature specs into multiple smaller tickets before the planner cuts worktrees.
- **External tracker import** — `/superteam:import LIN-1234` pulls a Linear/Jira/GitHub-issue body via MCP and runs the planning session against it.
- **Event log + `/superteam:metrics`** — `.superteam/events.ndjson` captures lifecycle events (ticket created, impl started, review approved, retry); `/superteam:metrics` renders time-in-stage and rework count. Deferred while we stay zero-dep; revisit if the team grows.
- **Spec-drift detector** — spec-reviewer also flags implementation behavior *beyond* the spec (scope creep), not just missing pieces.
- **Pre-commit hook bundled with plugin** — blocks `--no-verify` inside any worktree managed by superteam, instead of relying on prompt-level discipline.
- **Slack standup digest** — end-of-day post of approved/in-progress/blocked tickets to a configured channel.

---

## Stated principles (carry forward across all tickets)

1. **One command per common operation.** No manual task-list editing.
2. **Resume-friendly.** Re-entering a session immediately shows "where are we?"
3. **Team-adoption ready.** Digests are plain markdown, Slack-pasteable, no fancy widgets.
4. **Zero new dependencies.** Pure bash + markdown. No Node/Python helpers (revisit only if a feature genuinely needs JSON manipulation beyond `jq`).
5. **Multiplexer-agnostic.** Every UI-touching command must work under cmux, tmux, iTerm2, and in-process.
6. **Discipline enforced at the prompt level, then at the framework level.** First add hard guardrails to agent system prompts; if the model keeps cheating, escalate to framework hooks.
