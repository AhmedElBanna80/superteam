# Changelog

## [0.11.0](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.10.0...superteam-v0.11.0) (2026-06-01)


### Features

* enforce TDD discipline via native PreToolUse hook ([#78](https://github.com/AhmedElBanna80/superteam/issues/78)) ([40d0489](https://github.com/AhmedElBanna80/superteam/commit/40d0489455e9c6158c96b2d7183cffbd6f1f5efb))

## [0.10.0](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.9.0...superteam-v0.10.0) (2026-05-27)


### Features

* **#42:** add event-log.sh and /superteam:metrics command ([d6ce9fe](https://github.com/AhmedElBanna80/superteam/commit/d6ce9fe027b639e8b181e9493ecad463639a5eb9))
* **#42:** event log + /superteam:metrics command ([f63fe31](https://github.com/AhmedElBanna80/superteam/commit/f63fe31b03d4288315e8f45c1a92afd720e6265e))

## [0.9.0](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.8.0...superteam-v0.9.0) (2026-05-18)


### Features

* **#63:** add README branch-protection setup section ([4536289](https://github.com/AhmedElBanna80/superteam/commit/4536289267751fbf3809a48063505fef923ebd9a))
* **#63:** wire team reviews into GitHub PR reviews, planner enables auto-merge ([0cfd067](https://github.com/AhmedElBanna80/superteam/commit/0cfd0673240396ea2e24cfcec17272741857fe73))
* **#63:** wire team reviews into GitHub PR reviews, planner enables auto-merge ([20a2b4c](https://github.com/AhmedElBanna80/superteam/commit/20a2b4cdb703362278351a4b713af54d6175f510))


### Bug Fixes

* **#66:** align layout config key with setup wizard ([4864436](https://github.com/AhmedElBanna80/superteam/commit/48644368c31a5300448bda968b1218d327e1c77d))
* **#66:** align layout config key with setup wizard ([5027676](https://github.com/AhmedElBanna80/superteam/commit/5027676c1a069a4309f22a99c93fd955b5c9931e))
* **#67:** planner detects subagent context, falls back to in-process spawn ([069a25f](https://github.com/AhmedElBanna80/superteam/commit/069a25ff82ff17d8974de3b959bff8458e921cb2))
* **#67:** planner detects subagent context, falls back to in-process spawn ([98b10ae](https://github.com/AhmedElBanna80/superteam/commit/98b10ae4d6f2793f97c5e037dd962ab6254dbadb))

## [0.8.0](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.7.0...superteam-v0.8.0) (2026-05-14)


### Features

* **#57:** runnable layout-dispatch entrypoint ([45f54e8](https://github.com/AhmedElBanna80/superteam/commit/45f54e8092c91a3b1bfe4b5e024351eed96ab498))

## [0.7.0](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.6.1...superteam-v0.7.0) (2026-05-14)


### Features

* **#59:** add multiplexer-spawn skill (cmux/tmux/iTerm2 routing) ([e69fccc](https://github.com/AhmedElBanna80/superteam/commit/e69fccc90c731a21dd8457a9a0a84c78fba0f6c8))
* **#59:** multiplexer-spawn skill (cmux/tmux/iTerm2) ([a7267ff](https://github.com/AhmedElBanna80/superteam/commit/a7267ff8699f132283e76200a2b1b8aa8c6034c8))
* add 'History rewrites & branch cleanup' section to README ([c8df963](https://github.com/AhmedElBanna80/superteam/commit/c8df963c7ecc8852f07dcb7113212a0e77096345))


### Bug Fixes

* **#59:** add CLI dispatch entrypoint + escape inputs against injection ([6346caf](https://github.com/AhmedElBanna80/superteam/commit/6346cafd3d1a6368ef56b0a6053c797e7d650f89))

## [0.6.1](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.6.0...superteam-v0.6.1) (2026-05-14)


### Bug Fixes

* **#51:** add path sanitization to purge_team_config ([89ba0a1](https://github.com/AhmedElBanna80/superteam/commit/89ba0a1994e5874588aadc13265e608e728be869))
* use valid_out in assertion to silence SC2034 lint warning ([90d7ced](https://github.com/AhmedElBanna80/superteam/commit/90d7ced144f450f5a2b65d819619fe5f06088c09))

## [0.6.0](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.5.0...superteam-v0.6.0) (2026-05-14)


### Features

* **#37:** /superteam:cleanup structured command ([f4f1a14](https://github.com/AhmedElBanna80/superteam/commit/f4f1a14e61ba60ec06f153753af8dbb9d6faef64))
* **#52:** consolidate planner team-mgmt responsibilities into single prominent section ([4390cc1](https://github.com/AhmedElBanna80/superteam/commit/4390cc17dd2c618982b3fc29c964e93b2da11143))
* add /superteam:cleanup command and cleanup-helpers.sh library ([3c914da](https://github.com/AhmedElBanna80/superteam/commit/3c914dada29956c8b0df395ee25e8378cf865210))

## [0.5.0](https://github.com/AhmedElBanna80/superteam/compare/superteam-v0.4.2...superteam-v0.5.0) (2026-05-14)


### Features

* **#35:** add purge_team_config and document F11 in teardown ([ac031c3](https://github.com/AhmedElBanna80/superteam/commit/ac031c34b43e31f02605f613352b7a72aeed16c8)), closes [#35](https://github.com/AhmedElBanna80/superteam/issues/35)
* **#36:** add F12 scope-creep guardrail to spec and code reviewer prompts ([3040dd6](https://github.com/AhmedElBanna80/superteam/commit/3040dd62b65ff7e19c4ae99f7bd7ceecdbd67aae))
* **#39:** persist model overrides across plugin updates ([b14ede5](https://github.com/AhmedElBanna80/superteam/commit/b14ede5b71ffd76334d957b8baa33bd6a4582073))
* **#39:** persist model overrides across plugin updates ([d79509b](https://github.com/AhmedElBanna80/superteam/commit/d79509bf5a06147d6d89232d678356b0560ed940))
* **#45:** ticket-scoped agent names + matching tab titles ([dd54741](https://github.com/AhmedElBanna80/superteam/commit/dd547412d612d4d9a903dcaae03acac507bc6ef5))
* **#45:** ticket-scoped agent names + matching tab titles (F14) ([1b80b3c](https://github.com/AhmedElBanna80/superteam/commit/1b80b3c623fa16e08704983a09d19445cef20f95))
* **gc:** add /superteam:gc command with TDD tests ([bf1ee0e](https://github.com/AhmedElBanna80/superteam/commit/bf1ee0ed111cb3225184c7ffac21d33bdbc137c2))
* initial release — 4 superpowers-disciplined agents for cmux claude-teams ([9dbfc75](https://github.com/AhmedElBanna80/superteam/commit/9dbfc75ae29d9f192146b068471fcdb28f2997c5))
* layout skill with by-worktree + flat modes ([24e49c6](https://github.com/AhmedElBanna80/superteam/commit/24e49c663a484839bebdba77198faa65c4f3b5a2))
* **setup:** detect plugin install path; edit plugin cache instead of ~/.claude/agents/ ([75572b5](https://github.com/AhmedElBanna80/superteam/commit/75572b5b4140fc4a306e028e0235edd6ca30b2a8))
* **ship:** add /superteam:ship command with TDD test ([ca7c260](https://github.com/AhmedElBanna80/superteam/commit/ca7c26022472ec2cda001dc0cdb498c92482438b))
* **TICKET-0:** add planner extra tools, layout prompt, CHANGELOG; patch plugin cache ([9e928da](https://github.com/AhmedElBanna80/superteam/commit/9e928da9a819452390c54c8590722d76ce43d819))
* **TICKET-0:** F1-F4+F6 agent reliability fixes ([151b5ea](https://github.com/AhmedElBanna80/superteam/commit/151b5ea634ee31a0b38fd3dbe97729dca390a537))
* **ticket-1:** add /superteam:status command and SessionStart hook (GREEN) ([52ea53b](https://github.com/AhmedElBanna80/superteam/commit/52ea53b8a2f4e092ae96b44ba7b8c7a8144a8873))
* **ticket-6:** add /superteam:teardown multiplexer-aware command ([962663f](https://github.com/AhmedElBanna80/superteam/commit/962663fbe43c29dd427a50aaafac4829d9bbfd35))
* **ticket-cmd:** add /superteam:ticket command with 4-phase planning flow ([e305c8f](https://github.com/AhmedElBanna80/superteam/commit/e305c8f5b5ff5bdb7bc4a252008a781cb8234e72))


### Bug Fixes

* **#35:** purge stale team config in /superteam:teardown ([6b318bf](https://github.com/AhmedElBanna80/superteam/commit/6b318bf9918625f5bd5bcfa933cdc5fbebab0861))
* **#36:** reviewer scope-creep guardrail ([1743eb1](https://github.com/AhmedElBanna80/superteam/commit/1743eb188e864743c3b04db3299eea100b35ce1e))
* address C1/I1/M1 code-review issues ([34147e5](https://github.com/AhmedElBanna80/superteam/commit/34147e5ec6530334b6a9eb745fef1096c392a180))
* cd into a fresh mktemp dir for both no-state cases. ([a57098e](https://github.com/AhmedElBanna80/superteam/commit/a57098e5c83210517c61cdcecacfb3186f39e054))
* **plugin:** correct hooks schema (unbreaks plugin install) ([46d1b11](https://github.com/AhmedElBanna80/superteam/commit/46d1b11be17b5e42b3e0f4abd19b874d73c39617))
* **plugin:** correct hooks schema to match Claude Code plugin format ([52aea4f](https://github.com/AhmedElBanna80/superteam/commit/52aea4f38882b0ef3b0a9aaae3205f816f05b57d))
* shellcheck warnings in tests/teardown.sh ([795df8f](https://github.com/AhmedElBanna80/superteam/commit/795df8ff7956b79d2d7d72d354da45c75270153a))
* **ship:** read verdict from .description; fix heredoc variable expansion ([af1fc60](https://github.com/AhmedElBanna80/superteam/commit/af1fc60d20c774d05cbe8ed72b9c5be44c3a3946))
* **ticket-1:** fix stage-detection bug, grep -E portability, and set -e ([69b53f5](https://github.com/AhmedElBanna80/superteam/commit/69b53f569db446b94e3f2a6635b06d8c1b3c8331))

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
