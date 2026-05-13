# Spec: AUTH-1

> Source command: `/superteam:ticket AUTH-1 "add login form with email validation"`

## Context

The superteam plugin currently ships no authentication layer. This ticket adds a login form command (`/superteam:login`) that validates email format client-side before submitting. The existing `commands/setup.md` establishes the pattern for interactive command markdown files.

## Goals

- A new `commands/login.md` slash command that prompts for email and password via `AskUserQuestion`.
- Email must be validated against the RFC 5322 simple pattern before proceeding.
- On validation failure the command prints a user-friendly error and re-prompts (max 3 attempts).
- On success the command prints a masked confirmation (e.g. `Logged in as a***@example.com`).

## Scope

- New file `commands/login.md` only.
- Email validation logic inline in the command markdown (shell regex, no external deps).
- Tests in `tests/login-cmd.sh` following the same pattern as `tests/ticket-cmd.sh`.

## Out-of-scope

- Actual authentication backend integration (tokens, sessions, OAuth).
- Password hashing or secure storage.
- Changes to existing agent definitions.

## Files-likely-touched

- `commands/login.md` (new)
- `tests/login-cmd.sh` (new)
- `README.md` (add usage example under "Commands")

## Verification

```bash
# Run tests
bash tests/login-cmd.sh

# Lint (markdown lint if available, otherwise skip)
markdownlint commands/login.md 2>/dev/null || echo "markdownlint not installed, skip"

# Confirm file is valid markdown with frontmatter
head -3 commands/login.md | grep -q "^---$" && echo "frontmatter OK"
```

All three checks must exit 0 (or print `skip` / `OK`) before marking the task done.
