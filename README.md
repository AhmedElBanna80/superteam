# cmux-claude-team

> Four superpowers-disciplined subagent definitions for running a TDD-driven feature-development pipeline as a native [Claude Code Agent Team](https://code.claude.com/docs/en/agent-teams) — inside [cmux](https://cmux.com) via [`cmux claude-teams`](https://cmux.com/docs/agent-integrations/claude-code-teams).

This plugin ships nothing but four `~/.claude/agents/cmux-*.md` files. All the infrastructure — task list, dependency resolution, display panes, lifecycle hooks — comes from native Claude Code and native cmux. The agent definitions just encode the **workflow** on top: a planner that breaks features into tickets, an implementer that obeys red-green-refactor and verification-before-completion, and two reviewers that score against the spec and the code.

## Quickstart

```bash
# 1. Install the plugin (one time)
claude /plugin install cmux-claude-team@AhmedElBanna80/cmux-claude-team

# 2. Open any git repo and launch the team
cd ~/my-project
cmux claude-teams --dangerously-skip-permissions

# 3. Inside the session, tell the lead:
You are running as the cmux team lead. Spawn cmux-implementer,
cmux-spec-reviewer, and cmux-code-reviewer as my team. Then process
ticket AUTH-1: "add login form with email validation. Use TDD."
```

That's it. The lead provisions a worktree, drops three tasks into the shared list with dependencies, and the teammates self-claim and execute.

## The four agents

| Agent | Role | Tools | Model |
|---|---|---|---|
| `cmux-planner` | Lead. Provisions per-ticket worktrees, writes rich task descriptions, runs `superpowers:finishing-a-development-branch` when each ticket clears. | Read, Grep, Glob, Bash, TodoWrite | opus |
| `cmux-implementer` | Self-claims `impl(...)` tasks. References `superpowers:test-driven-development` + `verification-before-completion`. Hook bypass forbidden. | Read, Write, Edit, Bash, Grep, Glob, NotebookEdit | sonnet |
| `cmux-spec-reviewer` | Self-claims `spec-review(...)` tasks. Read-only. Verifies implementation against the original spec. | Read, Grep, Glob, Bash | sonnet |
| `cmux-code-reviewer` | Self-claims `code-review(...)` tasks. Read-only. Quality, security, conventions, TDD assessment, hook-bypass check. | Read, Grep, Glob, Bash | sonnet |

Each agent definition references the relevant superpowers skills rather than embedding them, so discipline stays in one place and updates upstream automatically.

## How the workflow runs

```
planner                            shared task list                     teammates
───────                            ─────────────────                    ─────────
"add login flow,                                                        cmux-implementer
 ticket AUTH-1"                                                         cmux-spec-reviewer
                                                                        cmux-code-reviewer
   │
   ├─► git worktree add
   │     ../worktrees/<repo>/AUTH-1 -b feat/AUTH-1
   │
   └─► creates 3 tasks:
         impl(AUTH-1)              [pending, no deps]    ──► cmux-implementer self-claims
         spec-review(AUTH-1)       [pending, deps: impl] ──► cmux-spec-reviewer self-claims
         code-review(AUTH-1)       [pending, deps: spec] ──► cmux-code-reviewer self-claims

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

| Setup | How | What you see |
|---|---|---|
| **cmux** (recommended) | `cmux claude-teams --dangerously-skip-permissions` | Each teammate appears as a native cmux split with sidebar metadata + notifications. Mechanism: cmux ships a tmux-compatible shim at `~/.cmuxterm/claude-teams-bin/tmux` that translates Claude Code's tmux commands into cmux socket API calls. Fully transparent — see [cmux's integration docs](https://cmux.com/docs/agent-integrations/claude-code-teams). |
| **tmux** | `tmux new && claude --agent cmux-planner` then *"Spawn the team"* | Each teammate gets a tmux pane. Native Agent Teams support. |
| **iTerm2** | Same as tmux, just inside iTerm2. | Native Agent Teams supports iTerm2's split panes. |
| **Anywhere else** (VS Code terminal, Windows Terminal, Ghostty without cmux, etc.) | `claude --agent cmux-planner` | Falls back to in-process display: teammates run inside the lead's terminal. Cycle with `Shift+Down`. Less visual; same workflow. |

## Prerequisites

- **[Claude Code](https://code.claude.com)** v2.1.139 or later (Agent Teams shipped in research preview).
- **[superpowers](https://github.com/anthropics/superpowers)** plugin installed — the agent definitions reference its skills (`test-driven-development`, `verification-before-completion`, `subagent-driven-development`, `writing-plans`, `finishing-a-development-branch`).
- **[cmux](https://cmux.com)** (any version with `cmux claude-teams`) — optional but recommended for the split-pane experience. Tested with cmux 0.64.4. Without cmux, the plugin still works under plain tmux, iTerm2, or in-process display.
- **Git** with `git worktree` support (Git 2.5+; you almost certainly already have it).

## Installation

```bash
# Via the Claude Code plugin marketplace
claude /plugin marketplace add AhmedElBanna80/cmux-claude-team
claude /plugin install cmux-claude-team
```

Or drop the four `.md` files directly into `~/.claude/agents/`:

```bash
git clone https://github.com/AhmedElBanna80/cmux-claude-team /tmp/cct
cp /tmp/cct/agents/cmux-*.md ~/.claude/agents/
```

Then `claude /agents` should list all four.

## Migrating from `cmux-tab-agents`

If you used the older [`cmux-tab-agents`](https://github.com/AhmedElBanna80/cmux-tab-agents) plugin (process-per-subagent dispatch, custom hooks, result files, progress JSONL streams): that plugin is archived. Native Claude Code Agent Teams + cmux's `claude-teams` cover its entire infrastructure layer. To migrate:

1. Uninstall `cmux-tab-agents`.
2. Install `cmux-claude-team` (this plugin).
3. Run `cmux claude-teams --dangerously-skip-permissions` instead of the old dispatch scripts.
4. Tell the lead to spawn the team and process your tickets.

All your existing tickets and workflow patterns transfer — only the dispatch grammar changes.

## License

MIT. See [LICENSE](LICENSE).

## Acknowledgments

- The discipline encoded in these agents stands on the shoulders of [Anthropic's superpowers plugin](https://github.com/anthropics/superpowers) — specifically `test-driven-development`, `verification-before-completion`, `subagent-driven-development`, and `finishing-a-development-branch`.
- The cmux integration is [manaflow-ai/cmux's `claude-teams` shim](https://cmux.com/docs/agent-integrations/claude-code-teams).
- This plugin is the spiritual successor to [`cmux-tab-agents`](https://github.com/AhmedElBanna80/cmux-tab-agents), reduced to its essential IP now that the platform handles the rest.
