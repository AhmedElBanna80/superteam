# /superteam:setup

You are running the `/superteam:setup` command. Walk the user through an interactive setup for the superteam plugin. The goal is to (1) confirm which multiplexer they'll use, (2) let them assign a model per agent type, and (3) apply their choices by rewriting the four `~/.claude/agents/superteam-*.md` files' `model:` frontmatter fields.

**Do not skip steps.** Each step uses the `AskUserQuestion` tool. After the user answers all questions, apply the changes in a single batch, then print the tailored launch instructions.

## Step 1 — Multiplexer choice

Ask the user which terminal multiplexer they use. The four agents work under any of them — the only difference is the launch command + the visual layout of the teammates.

Use `AskUserQuestion` with:

- **Question:** "Which terminal multiplexer will you launch superteam under?"
- **Header:** "Multiplexer"
- **Options:**
  - **cmux (recommended)** — "Each teammate appears as a native cmux split with sidebar metadata + notifications. Uses `cmux claude-teams --dangerously-skip-permissions` which auto-translates to cmux splits via a tmux shim."
  - **tmux** — "Each teammate gets a tmux pane via Agent Teams' native tmux split-pane mode. Launch with `tmux new && claude --agent superteam-planner`."
  - **iTerm2** — "Each teammate gets an iTerm2 pane via Agent Teams' native iTerm2 support. Launch with `claude --agent superteam-planner` inside iTerm2."
  - **None / in-process** — "All teammates run inside the lead's terminal; cycle with Shift+Down. Works in VS Code's terminal, Windows Terminal, Ghostty, or anywhere else."

Save the answer as `MULTIPLEXER`.

## Steps 2–5 — Per-agent model choice

For each of the four agents below, ask the user which Claude model to assign. Use `AskUserQuestion` for each.

Use the same option set per question:

- **claude-opus-4-7** — "Highest quality. Recommended for complex reasoning + design. Slower + more expensive."
- **claude-sonnet-4-6 (recommended for most)** — "Balanced. Strong on mechanical TDD + reviewer work. Fast, cost-effective."
- **claude-haiku-4-5-20251001** — "Fastest + cheapest. Use only for trivial tasks. Limited reasoning."
- **Keep current setting** — "Don't change this agent's model from what's already on disk."

Ask in this order, with these question + header pairs:

1. **Question:** "Which model should `superteam-planner` use?"
   **Header:** "Planner model"
   *Recommendation hint to include in your message: opus, since the planner does deeper reasoning about decomposition + dependencies.*

2. **Question:** "Which model should `superteam-implementer` use?"
   **Header:** "Implementer model"
   *Hint: sonnet — strong on mechanical TDD.*

3. **Question:** "Which model should `superteam-spec-reviewer` use?"
   **Header:** "Spec reviewer model"
   *Hint: sonnet — fast, accurate for spec compliance.*

4. **Question:** "Which model should `superteam-code-reviewer` use?"
   **Header:** "Code reviewer model"
   *Hint: sonnet — fast, accurate for quality + security reviews.*

Save each answer as `MODEL_PLANNER`, `MODEL_IMPLEMENTER`, `MODEL_SPEC_REVIEWER`, `MODEL_CODE_REVIEWER`. If the user picks "Keep current setting" for any, skip that file in Step 6.

## Step 6 — Apply the model choices

For each of the four agents whose model the user changed, use the `Edit` tool on the corresponding file at `~/.claude/agents/superteam-<role>.md`. Replace the existing `model: ...` line in the YAML frontmatter with the chosen model.

The line to find and replace is in the frontmatter block (between the two `---` markers at the top of each file). Find the line that starts with `model:` and replace its value.

**Important:** Only edit the frontmatter's `model:` line. Do not modify any other content in the file. If a file does not exist at `~/.claude/agents/superteam-<role>.md`, surface a clear error (`The superteam plugin isn't installed at ~/.claude/agents/. Run `claude /plugin install` first.`) and abort.

## Step 7 — Print tailored launch instructions

Based on `MULTIPLEXER`, print one of the following to the user. Format as a code block they can copy.

- **cmux:**
  ```
  Setup complete. To launch your team:

      cd <your-repo>
      cmux claude-teams --dangerously-skip-permissions

  Inside the session, tell the lead:

      "Spawn superteam-implementer, superteam-spec-reviewer,
       and superteam-code-reviewer as my team. Then process ticket
       <YOUR-TICKET>: <spec>."
  ```

- **tmux:**
  ```
  Setup complete. To launch your team:

      cd <your-repo>
      tmux new -s superteam
      claude --agent superteam-planner

  Inside the session, tell the lead:

      "Spawn superteam-implementer, superteam-spec-reviewer,
       and superteam-code-reviewer as my team. Then process ticket
       <YOUR-TICKET>: <spec>."
  ```

- **iTerm2:**
  ```
  Setup complete. To launch your team:

      cd <your-repo>
      claude --agent superteam-planner

  iTerm2 split-pane mode kicks in automatically when the lead spawns
  teammates. Inside the session, tell the lead:

      "Spawn superteam-implementer, superteam-spec-reviewer,
       and superteam-code-reviewer as my team. Then process ticket
       <YOUR-TICKET>: <spec>."
  ```

- **None / in-process:**
  ```
  Setup complete. To launch your team:

      cd <your-repo>
      claude --agent superteam-planner

  Teammates will run inside this terminal. Cycle through them with
  Shift+Down. Inside the session, tell the lead:

      "Spawn superteam-implementer, superteam-spec-reviewer,
       and superteam-code-reviewer as my team. Then process ticket
       <YOUR-TICKET>: <spec>."
  ```

## Step 8 — Final confirmation

Print a one-line summary: which models are assigned to which agents, and which multiplexer was selected. Then stop. Do **not** auto-launch anything.
