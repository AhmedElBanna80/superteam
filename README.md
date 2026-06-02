# superteam

> Four superpowers-disciplined Claude Code subagent definitions for running a TDD-driven feature-development pipeline as a native [Agent Team](https://code.claude.com/docs/en/agent-teams). Multiplexer-agnostic — runs under [cmux](https://cmux.com), [tmux](https://github.com/tmux/tmux), iTerm2's split panes, or in-process (spawned via the Agent tool, no multiplexer pane per teammate; full lifecycle still works).

This plugin ships nothing but four agent definitions and one setup wizard. All the infrastructure — task list, dependency resolution, display panes, lifecycle hooks — comes from native Claude Code. The agent definitions encode the **workflow** on top: a planner that breaks features into tickets, an implementer that obeys red-green-refactor and verification-before-completion, and two reviewers that score against the spec and the code.

## Quickstart

```bash
# 1. Install the plugin
claude /plugin marketplace add AhmedElBanna80/superteam
claude /plugin install superteam

# 2. Run the setup wizard (choose multiplexer + model per agent)
claude /superteam:setup

# 3. Follow the launch command the wizard prints. Then tell the lead:
You are running as the superteam lead. Spawn superteam-implementer,
superteam-spec-reviewer, and superteam-code-reviewer as my team.
Then process ticket AUTH-1: "add login form with email validation. Use TDD."
```

That's it. The lead provisions a per-ticket worktree, drops three tasks into the shared list with dependencies, and the teammates self-claim and execute.

## Roadmap

Active work and known findings are tracked as GitHub Issues with a Kanban view:

- **Issues** — https://github.com/AhmedElBanna80/superteam/issues
- **Kanban board** — https://github.com/AhmedElBanna80/superteam/projects?query=is%3Aopen

Labels:
- `f-finding` — live-run findings (`F1`–`F12`)
- `ticket` — feature work
- `discipline` — agent prompt / process rules
- `v0.4` (shipped) / `v0.5` (planned)
- `status:done` / `status:in-progress` / `status:todo`

The Project board filters by status label and provides Todo / In Progress / Done columns. Closed issues link back to the PR that shipped them.

## The four agents

| Agent | Role | Tools | Default model |
|---|---|---|---|
| `superteam-planner` | Lead. Provisions per-ticket worktrees, writes rich task descriptions, runs `superpowers:finishing-a-development-branch` when each ticket clears. | Read, Grep, Glob, Bash, TodoWrite | opus |
| `superteam-implementer` | Self-claims `impl(...)` tasks. References `superpowers:test-driven-development` + `verification-before-completion`. Hook bypass forbidden. | Read, Write, Edit, Bash, Grep, Glob, NotebookEdit | sonnet |
| `superteam-spec-reviewer` | Self-claims `spec-review(...)` tasks. Read-only. Verifies against the original spec. | Read, Grep, Glob, Bash | sonnet |
| `superteam-code-reviewer` | Self-claims `code-review(...)` tasks. Read-only. Quality, security, conventions, TDD assessment, hook-bypass check. | Read, Grep, Glob, Bash | sonnet |

Each agent definition references the relevant superpowers skills rather than embedding them, so discipline stays in one place and updates upstream automatically. The `/superteam:setup` wizard lets you override the default model per agent.

### Planner subagent mode

When the planner is invoked via the `Agent` tool from another Claude session (rather than as a top-level `claude --agent superteam-planner`), it cannot open multiplexer panes — tasks would sit pending indefinitely. The planner detects this automatically on startup:

1. **Env-var check** — if `CLAUDE_SUBAGENT=1` or `CLAUDE_AGENT_ID` is set, the planner classifies the session as a subagent.
2. **Pane-count fallback** — after `TeamCreate`, if the configured multiplexer reports 0 panes, the planner infers it is running in-process and falls back to the Agent tool for spawning.

In subagent mode the planner prints:

> Running in subagent mode — teammates spawn in-process, no multiplexer pane per teammate; full lifecycle still works.

**In-process** means there is no visible split-pane per teammate — the teammate shares this session — but all tasks are created, claimed, and completed in the normal `impl → spec-review → code-review` sequence. (Under cmux or tmux the same `Agent` call would have been rendered as a native split or window instead.) Use this mode when superteam is itself a step inside a larger orchestration.

## The ticket command

`/superteam:ticket <id> <raw-spec>` is a structured ticket-intake command for the planner. It runs four phases automatically:

1. **Discovery** — reads relevant codebase context and asks the user at least one clarifying question via `AskUserQuestion`.
2. **Refined spec** — writes `.superteam/specs/<id>.md` (sections: Context, Goals, Scope, Out-of-scope, Files-likely-touched, Verification).
3. **Worktree provisioning** — creates `../superteam-<id>/` on a new branch `feat/<id>-<slug>` off main.
4. **Task dispatch** — drops `impl(<id>)`, `spec-review(<id>)`, `code-review(<id>)` into the shared task list with a `blockedBy` chain; every task description embeds `WORKTREE: <abs-path>` and a pointer to the authoritative spec.

**Example:**

```
/superteam:ticket AUTH-1 "add login form with email validation. Use TDD."
```

The planner will:
1. Ask a clarifying question (e.g. "Should this integrate with an existing auth backend, or is a UI-only stub acceptable for this ticket?").
2. Write `.superteam/specs/AUTH-1.md`.
3. Run `git worktree add ../superteam-AUTH-1 -b feat/AUTH-1-auth-1 main`.
4. Drop three tasks into the shared list — implementer can self-claim `impl(AUTH-1)` immediately.

## The status command

`/superteam:status` reads the shared task list and renders a live, Slack-pasteable Markdown table showing every ticket's current stage, owner, and last completion-note headline.

**Example output:**

```
| Ticket   | Stage       | Owner         | Status      | Last Note                          |
|----------|-------------|---------------|-------------|-------------------------------------|
| AUTH-1   | impl        | AUTH-1:impl   | in-progress | Writing email validation tests      |
| INFRA-7  | spec-review | INFRA-7:spec  | pending     | —                                   |

2 ticket(s) open  ·  0 completed  ·  0 ISSUES_FOUND
```

This command is read-only — it never modifies files or creates tasks.

## The SessionStart hook

The `SessionStart` hook (`hooks/session-start.sh`) prints a compact 5-line digest automatically at the start of every Claude Code session when:

- the current working directory contains a `.superteam/` subdirectory, **or**
- there are open (non-completed) superteam-named tasks in `~/.claude/tasks/`.

It is **silent** when no superteam state is detected — no noise on unrelated projects.

**Example digest:**

```
🔖 superteam digest ──────────────────────────────
   Open tickets : 2
   AUTH-1  stage=impl  status=in-progress
   INFRA-7  stage=spec-review  status=pending
   ✓  No ISSUES_FOUND
```

If any task carries `ISSUES_FOUND` status, the digest flags it:

```
   ⚠  ISSUES_FOUND on: AUTH-1
```

The hook is registered in `.claude-plugin/plugin.json` under `hooks.SessionStart` and fires automatically — no manual invocation needed.

## The discipline-enforcement hook

`hooks/pretooluse-guard.sh` is a `PreToolUse` hook (matcher `Bash`) that turns superteam's TDD rules from *prose the agents may ignore* into **enforcement the agent cannot bypass**. Because plugin `PreToolUse` hooks fire for teammate/subagent tool calls too, this gate reaches an **implementer teammate's `git commit`**, not just the main session.

It enforces two rules:

1. **Hook-bypass ban** — any Bash command containing `--no-verify`, `--no-gpg-sign`, or `gpgsign=false` is denied.
2. **RED-before-GREEN (hard gate)** — a behavioral `git commit` is denied unless a failing/RED test exists for the branch. The commit that *introduces* the test is allowed (detected via a staged test file); once any test exists on the branch vs its merge-base, behavioral commits flow normally. `test:`/`docs:`/`chore:`/`ci:`/`style:`/`build:` commits are never gated.

When a call is denied, the agent receives a reason and must fix the underlying issue:

```json
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny",
 "permissionDecisionReason":"superteam discipline (RED-before-GREEN): no failing test recorded …"}}
```

**Non-invasive scoping:** the hook only enforces in **superteam context** — when the calling agent is a `superteam-*` teammate, or the project contains a `.superteam/` directory. In every other repo and session it is a silent no-op, so it never blocks your ordinary commits. Zero-dep: bash + jq + git.

## The setup wizard

`/superteam:setup` is an interactive command that asks:

1. **Which multiplexer will you launch under?** — cmux (recommended), tmux, iTerm2, or none (in-process).
2. **Which model for each of the four agents?** — opus, sonnet, haiku, or keep current.

It then writes your choices to `~/.claude/superteam/config.json` under the `models` key, and the `hooks/apply-overrides.sh` hook re-applies those overrides to the agent files on every session start.

**Model overrides survive plugin updates.** Running `claude /plugin update superteam` resets the plugin cache files to their shipped defaults, but the next session start automatically re-applies your saved choices from `config.json`. You never need to re-run `/superteam:setup` just because you updated the plugin.

Run `/superteam:setup` once after install, or anytime you want to switch models (e.g., dropping the implementer to haiku for cheap mechanical work).

## How the workflow runs

```
planner                            shared task list                     teammates
───────                            ─────────────────                    ─────────
"add login flow,                                                        @AUTH-1:impl
 ticket AUTH-1"                                                         @AUTH-1:spec
                                                                        @AUTH-1:review
   │
   ├─► git worktree add
   │     ../worktrees/<repo>/AUTH-1 -b feat/AUTH-1
   │
   └─► creates 3 tasks:
         impl(AUTH-1)              [pending, no deps]    ──► implementer self-claims
         spec-review(AUTH-1)       [pending, deps: impl] ──► spec-reviewer self-claims
         code-review(AUTH-1)       [pending, deps: spec] ──► code-reviewer self-claims

implementer claims impl(AUTH-1):
  → cd $WORKTREE (path in task description)
  → red: write failing test
  → green: minimal code to pass
  → refactor
  → verification gate: tests + lint + build all green
  → mark task done with structured completion note

spec-review(AUTH-1) auto-unblocks. spec-reviewer claims:
  → cd $WORKTREE
  → reads implementer's completion note
  → verdict: APPROVED  → marks done

code-review(AUTH-1) auto-unblocks. code-reviewer claims:
  → cd $WORKTREE
  → reads both prior completion notes
  → re-runs verification, checks git history for TDD + hook bypass
  → verdict: APPROVED  → marks done

all three approved → planner invokes superpowers:finishing-a-development-branch
```

On `ISSUES_FOUND` from either reviewer, the planner re-adds an `impl(AUTH-1)` task with the reviewer's feedback in the description. The dependency cascade replays. Iteration cap is at your discretion (typically 3 rounds).

## Per-ticket worktree model

**One git worktree per ticket.** All three task types for a single ticket share that worktree. Parallel tickets get parallel worktrees automatically — no file conflicts, no rebases, no surprises.

The planner provisions worktrees as a Bash call (`git worktree add ../worktrees/<repo>/<TICKET> -b feat/<TICKET>`) when it creates a ticket's tasks. The absolute worktree path is embedded in every task description as `WORKTREE: <path>`. Teammates `cd` there as their first action.

This is intentionally **not** the `isolation: worktree` subagent frontmatter field — that gives a fresh worktree per spawn, which is the wrong granularity for our pipeline (we want spec-reviewer to see the implementer's changes, not a clean tree).

## How context flows between teammates

Native Agent Teams **does not** automatically share context between teammates — each is an independent Claude Code session with its own context window. Context flows via three channels, in priority order:

1. **Shared task list** (`~/.claude/tasks/{team}/`) — the planner writes rich task descriptions including spec + worktree path + pointers to prerequisite completion notes. Reviewers explicitly read the prerequisite's completion note before scoring.
2. **Team config** (`~/.claude/teams/{team}/config.json`) — used for membership discovery (`members` array), not content.
3. **Direct messaging** — `Shift+Down` (in-process) or click into pane (split). Escape hatch for mid-flight redirection.

The planner's body documents this pattern and produces task descriptions that include everything a teammate needs to start work.

## Display setup

The `/superteam:setup` wizard configures this for you, but if you skip the wizard, here's the manual story.

| Setup | Launch | What you see |
|---|---|---|
| **cmux** (recommended) | `cmux claude-teams --dangerously-skip-permissions` | Each teammate appears as a native cmux split with sidebar metadata + notifications. Mechanism: cmux ships a tmux-compatible shim at `~/.cmuxterm/claude-teams-bin/tmux` that translates Claude Code's tmux commands into cmux socket API calls. Fully transparent — see [cmux's integration docs](https://cmux.com/docs/agent-integrations/claude-code-teams). **The plugin spawns and groups teammates via the native Agent tool — it does not script cmux-native CLI, so `/superteam:layout by-worktree` is a no-op under cmux (grouping is automatic).** |
| **tmux** | `tmux new && claude --agent superteam-planner` | Each teammate gets a tmux pane. Native Agent Teams support. |
| **iTerm2** | `claude --agent superteam-planner` inside iTerm2 | Each teammate gets an iTerm2 pane. Native Agent Teams support. |
| **In-process** (anywhere else) | `claude --agent superteam-planner` | Teammates run inside the lead's terminal. Cycle with `Shift+Down`. Less visual; same workflow. Works in VS Code's terminal, Windows Terminal, Ghostty without cmux, etc. |

## Prerequisites

- **[Claude Code](https://code.claude.com)** v2.1.139 or later (Agent Teams shipped in research preview).
- **[superpowers](https://github.com/anthropics/superpowers)** plugin installed — the agent definitions reference its skills (`test-driven-development`, `verification-before-completion`, `subagent-driven-development`, `writing-plans`, `finishing-a-development-branch`).
- **Git** with `git worktree` support (Git 2.5+; you almost certainly already have it).
- **A terminal multiplexer** if you want split-pane teammate visibility: [cmux](https://cmux.com) (recommended), [tmux](https://github.com/tmux/tmux), or iTerm2. None required for in-process mode.

## Installation

```bash
# Via the Claude Code plugin marketplace
claude /plugin marketplace add AhmedElBanna80/superteam
claude /plugin install superteam

# Then run the setup wizard
claude /superteam:setup
```

Or drop the four `.md` files directly into `~/.claude/agents/` (skipping the plugin layer + wizard):

```bash
git clone https://github.com/AhmedElBanna80/superteam /tmp/st
cp /tmp/st/agents/superteam-*.md ~/.claude/agents/
```

Then `claude /agents` should list all four.

## Migrating from `cmux-tab-agents`

If you used the older [`cmux-tab-agents`](https://github.com/AhmedElBanna80/cmux-tab-agents) plugin (process-per-subagent dispatch, custom hooks, result files, progress JSONL streams): that plugin is archived. Native Claude Code Agent Teams cover its entire infrastructure layer. To migrate:

1. Uninstall `cmux-tab-agents`.
2. Install `superteam` (this plugin).
3. Run `/superteam:setup` to configure your multiplexer + models.
4. Use the launch command the wizard prints (e.g., `cmux claude-teams --dangerously-skip-permissions`) instead of the old dispatch scripts.
5. Tell the lead to spawn the team and process your tickets.

All your existing tickets and workflow patterns transfer — only the dispatch grammar changes.

## Branch protection setup (one-time, per repo)

For the team-review workflow to gate auto-merge correctly, the `main` branch must require **2 approving reviews** before a PR can be merged. This maps to the two team reviewers (`superteam-spec-reviewer` and `superteam-code-reviewer`) each calling `gh pr review --approve`.

Run this **once** after forking or setting up the repo:

```bash
gh api -X PUT repos/:owner/:repo/branches/main/protection --input - <<EOF
{
  "required_status_checks": {"strict": true, "contexts": ["lint", "tests"]},
  "enforce_admins": false,
  "required_pull_request_reviews": {"required_approving_review_count": 2},
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
EOF
```

Replace `:owner/:repo` with your values (e.g. `AhmedElBanna80/superteam`).

**Why 2?** The `required_approving_review_count: 2` maps to the superteam's spec-reviewer and code-reviewer. Both must post `gh pr review --approve` before GitHub allows auto-merge to fire. The planner enables auto-merge (`gh pr merge --auto --merge`) only after both tasks complete with `APPROVED` verdicts — ensuring branch protection and team workflow are in sync.

## History rewrites & branch cleanup

### The problem

After running `git filter-repo` (or any other history-rewrite tool such as
`git filter-branch`), GitHub's **"Automatically delete head branches"**
(`delete_branch_on_merge`) setting **no longer fires** for branches that were
previously merged before the rewrite.  The reason is that the merge commits
are rewritten to new SHAs, so GitHub can no longer match them against the
open/closed pull-request records — and the automatic branch deletion is
silently skipped.

### Workaround

After completing a history rewrite, manually delete every known shipped branch
via the GitHub API:

```bash
# Replace :owner/:repo with your values, e.g. AhmedElBanna80/superteam
gh api repos/:owner/:repo/git/refs/heads/<branch-name> -X DELETE
```

Repeat for each branch that was previously merged but whose remote ref was
not cleaned up automatically.  You can list all remote refs first:

```bash
gh api repos/:owner/:repo/git/refs/heads --paginate \
  | jq -r '.[].ref'
```

### Best practice

**Avoid history rewrites on shared branches whenever possible.**  Rewrites
force-push new SHAs, break every collaborator's local clone, and — as
described above — silently disable GitHub's automatic branch cleanup.  If a
rewrite is unavoidable, coordinate with all contributors, complete the rewrite
in a single pass, and run the manual branch-deletion step above immediately
afterwards.

## License

MIT. See [LICENSE](LICENSE).

## Acknowledgments

- The discipline encoded in these agents stands on the shoulders of [Anthropic's superpowers plugin](https://github.com/anthropics/superpowers) — specifically `test-driven-development`, `verification-before-completion`, `subagent-driven-development`, and `finishing-a-development-branch`.
- The cmux integration is [manaflow-ai/cmux's `claude-teams` shim](https://cmux.com/docs/agent-integrations/claude-code-teams).
- This plugin is the spiritual successor to [`cmux-tab-agents`](https://github.com/AhmedElBanna80/cmux-tab-agents), reduced to its essential IP now that the platform handles the rest.
