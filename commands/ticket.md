# /superteam:ticket

You are running the `/superteam:ticket <id> <raw-spec>` command as the superteam planner. Process the ticket end-to-end in **four sequential phases** described below. Do **not** skip a phase or reorder them.

**Parameters:**
- `<id>` — short ticket identifier (e.g. `AUTH-1`, `INFRA-7`).
- `<raw-spec>` — the user's raw feature description (may be a sentence or a paragraph).

---

## Phase 1 — Discovery

**Goal:** Understand the codebase context before refining the spec.

1. Read the files most relevant to the ticket scope. Typical reads:
   - `README.md` — for overall project orientation.
   - Any existing commands in `commands/` — for command conventions.
   - Any existing agents in `agents/` — for agent conventions.
   - Any prior specs in `.superteam/specs/` — for style reference.
2. Using the `AskUserQuestion` tool, ask the user **at least one clarifying question** to resolve ambiguity in the raw spec. Examples of useful questions:
   - "Should the feature be backward-compatible with existing commands?"
   - "Are there existing tests to extend, or should I write them from scratch?"
   - "What's the target model/tool budget for this ticket?"
3. Wait for the user's answers before proceeding to Phase 2.

---

## Phase 2 — Write the Refined Spec

**Goal:** Produce a structured, unambiguous spec that implementers and reviewers will reference throughout the ticket lifecycle.

Create the directory `.superteam/specs/` inside the current repository root if it does not already exist.

Write the refined spec to **`.superteam/specs/<id>.md`** using the following template exactly (replace bracketed placeholders):

```markdown
# Spec: <id>

> Source command: `/superteam:ticket <id> <raw-spec>`

## Context

[1–3 sentences describing the codebase context discovered in Phase 1 and how it relates to this ticket.]

## Goals

- [Bullet list of measurable outcomes the implementation must achieve.]

## Scope

[What IS in scope for this ticket. Be specific about files, behaviours, and interfaces.]

## Out-of-scope

[What is explicitly NOT expected from this ticket. Prevents scope creep.]

## Files-likely-touched

- [List of file paths or globs expected to be created or modified.]

## Verification

[The automated checks implementers must run and pass before marking the task done. Include: test command, lint command, build command if applicable.]
```

After writing the file, confirm it exists with `ls .superteam/specs/<id>.md`.

---

## Phase 3 — Provision the Git Worktree

**Goal:** Give every teammate for this ticket an isolated working directory on a dedicated branch.

Run the following Bash snippet (substitute `<id>` and `<slug>` — derive `<slug>` from the ticket id by lower-casing and replacing non-alphanumerics with hyphens):

```bash
ID="<id>"
SLUG=$(echo "$ID" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/-$//')
REPO_ROOT="$(git rev-parse --show-toplevel)"
WORKTREE="${REPO_ROOT}/../superteam-${ID}"
BRANCH="feat/${ID}-${SLUG}"

# Provision the worktree on a new branch off main
git worktree add "$WORKTREE" -b "$BRANCH" main
echo "WORKTREE: $WORKTREE"
echo "BRANCH:   $BRANCH"
```

Capture the absolute `WORKTREE` path printed by the snippet. You will embed it in every task description in Phase 4.

If the worktree already exists (re-run after partial failure), skip this step and re-use the existing path.

---

## Phase 4 — Drop Tasks into the Shared Task List

**Goal:** Create three tasks with a strict `blockedBy` dependency chain so teammates execute in order.

### Teammate naming convention (F14)

When spawning teammates for this ticket, use the `<ticket>:<role>` naming convention:

| Role | Name | Example |
|---|---|---|
| Implementer | `<id>:impl` | `AUTH-1:impl` |
| Spec-reviewer | `<id>:spec` | `AUTH-1:spec` |
| Code-reviewer | `<id>:review` | `AUTH-1:review` |

Each teammate will set its terminal pane title to this same string on first action, enabling `by-worktree` layout grouping. Respawning a teammate reuses the same name (idempotent).

Create the following three tasks using `TodoWrite` (or the equivalent task-creation mechanism for this Agent Team). Each task description must include:
- The `WORKTREE: <abs-path>` line from Phase 3.
- A pointer to `.superteam/specs/<id>.md` as the **authoritative spec** for this ticket.
- All context a teammate needs to start immediately without asking questions.

### Task 1 — `impl(<id>)`

```
subject: impl(<id>)
blockedBy: []

description:
WORKTREE: <abs-path from Phase 3>
BRANCH: <branch from Phase 3>
SPEC: .superteam/specs/<id>.md  ← authoritative spec for this ticket

<paste the full refined spec text from Phase 2>

DISCIPLINE:
- TDD: red-green-refactor. Write failing tests first.
- Run verification gate (tests + lint + build) before marking done.
- No hook-bypass (--no-verify forbidden).
- Conventional commits.

COMPLETION NOTE must include: Status, Summary, Files-touched, Verification evidence, Worktree path, Current SHA.
```

### Task 2 — `spec-review(<id>)`

```
subject: spec-review(<id>)
blockedBy: [impl(<id>)]

description:
WORKTREE: <abs-path from Phase 3>
SPEC: .superteam/specs/<id>.md  ← authoritative spec for this ticket

Read the completion note of impl(<id>) before scoring.

Score the implementation against every item in the spec's Goals, Scope, and Verification sections.
Verdict: APPROVED (all items satisfied) or ISSUES_FOUND (list specific gaps).
```

### Task 3 — `code-review(<id>)`

```
subject: code-review(<id>)
blockedBy: [spec-review(<id>)]

description:
WORKTREE: <abs-path from Phase 3>
SPEC: .superteam/specs/<id>.md  ← authoritative spec for this ticket

Read the completion notes of impl(<id>) AND spec-review(<id>) before scoring.

Check: code quality, security, naming, test coverage, TDD discipline (git log must show red→green commits), no hook-bypass flags in git history.
Verdict: APPROVED or ISSUES_FOUND (list specifics).
```

---

## Post-task notes

- **On `ISSUES_FOUND`:** re-dispatch `impl(<id>)` with the reviewer's feedback baked into the description. The dependency chain replays automatically.
- **On all three `APPROVED`:** invoke `superpowers:finishing-a-development-branch` in the ticket's worktree.
- The `.superteam/specs/<id>.md` file is the single source of truth. Do **not** modify it after tasks are dispatched; instead create a new revision and note the change in the re-dispatched impl task.
