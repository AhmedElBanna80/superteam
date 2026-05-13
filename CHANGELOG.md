# Changelog

## [0.4.2](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.4.1...superteam-v0.4.2) (2026-05-13)


### Bug Fixes

* **plugin:** correct hooks schema (unbreaks plugin install) ([32f8063](https://github.com/AhmedElBanna80/superteam/commit/32f8063fef615486813a8f50ecc757920dd8e716))
* **plugin:** correct hooks schema to match Claude Code plugin format ([f878221](https://github.com/AhmedElBanna80/superteam/commit/f878221b8956bacaeb075fa09d6dd11fa085e282))

## [0.4.1](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.4.0...superteam-v0.4.1) (2026-05-13)


### Bug Fixes

* cd into a fresh mktemp dir for both no-state cases. ([7528ce8](https://github.com/AhmedElBanna80/superteam/commit/7528ce8c9dc9d6c0345e8166192dafe55ce566ee))

## [0.4.0](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.3.0...superteam-v0.4.0) (2026-05-13)


### Features

* **gc:** add /superteam:gc command with TDD tests ([00007e3](https://github.com/AhmedElBanna80/superteam/commit/00007e309551d0b9d44c223714361bf664b8880f))
* **ship:** add /superteam:ship command with TDD test ([50848cb](https://github.com/AhmedElBanna80/superteam/commit/50848cbdd9c1b898453cf7dea64ef91f88ce05c1))
* **TICKET-0:** add planner extra tools, layout prompt, CHANGELOG; patch plugin cache ([3c3c228](https://github.com/AhmedElBanna80/superteam/commit/3c3c228f553ca2c057c2b12c88cdee4978b94678))
* **TICKET-0:** F1-F4+F6 agent reliability fixes ([4790a67](https://github.com/AhmedElBanna80/superteam/commit/4790a675df3b73a10a46cfbd0b0b64929394c95e))
* **ticket-1:** add /superteam:status command and SessionStart hook (GREEN) ([b7e6596](https://github.com/AhmedElBanna80/superteam/commit/b7e6596a2ad13da2922cb700f4af31e65a1ddacb))
* **ticket-6:** add /superteam:teardown multiplexer-aware command ([e288c76](https://github.com/AhmedElBanna80/superteam/commit/e288c7639bb4de3dad1a67784daaebb36212c26a))


### Bug Fixes

* **ship:** read verdict from .description; fix heredoc variable expansion ([1d3df1f](https://github.com/AhmedElBanna80/superteam/commit/1d3df1f9ea986b188de970c9780c247dd1641fab))
* **ticket-1:** fix stage-detection bug, grep -E portability, and set -e ([1f2e777](https://github.com/AhmedElBanna80/superteam/commit/1f2e777b9a6155cdc839a1156375d0a4ada497e0))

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
