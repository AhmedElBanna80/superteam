# Changelog

## [0.4.0-alpha] — 2026-05-13 (TICKET-0 — Agent reliability fixes)

### Features

* **F1** — Add `TaskList, TaskGet, TaskUpdate, SendMessage` to all four agent `tools:` frontmatter so they can participate in Agent Teams task lists. Planner additionally gets `TaskCreate, TeamCreate, Agent`.
* **F2** — Reviewer agents (spec-reviewer, code-reviewer) open with a hard `blockedBy` guard: call `TaskGet` first; go idle immediately if any predecessor task is not yet completed.
* **F3** — Reviewer agents must call `SendMessage` to `team-lead` with verdict (`APPROVED`/`ISSUES_FOUND`) **before** calling `TaskUpdate(completed)`. Silent completion is a discipline violation.
* **F4** — Implementer agent carries a no-idle rule: after claim, must `cd` into worktree and write a failing test before going idle; must not stop until tests pass + completion note sent + `TaskUpdate` called.
* **F6** — Setup wizard (`commands/setup.md`) now includes a layout prompt (`flat` / `by-worktree`) and writes all user choices — multiplexer, layout, per-agent model overrides — to `~/.claude/superteam/config.json` for downstream command consumption.

### Tests

* `tests/agent-frontmatter.sh` — CI smoke test; fails if any agent file is missing required tools.
* `tests/setup-config.sh` — CI smoke test; fails if `commands/setup.md` is missing config persistence logic or required keys.

---

## [0.3.0](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.2.0...superteam-v0.3.0) (2026-05-13)


### Features

* **setup:** detect plugin install path; edit plugin cache instead of ~/.claude/agents/ ([32f803b](https://github.com/AhmedElBanna80/superteam/commit/32f803bff0684b76bf2e1e9c81011b48af2f0247))

## [0.2.0](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.1.0...superteam-v0.2.0) (2026-05-13)


### Features

* initial release — 4 superpowers-disciplined agents for cmux claude-teams ([738a974](https://github.com/AhmedElBanna80/superteam/commit/738a9747300f071119cb27d591418cde64ebbbc6))

## Changelog
