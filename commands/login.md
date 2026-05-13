---
description: Interactive login command with email validation (max 3 attempts).
---

# /superteam:login

You are running the `/superteam:login` command. Prompt the user for their email address and password, validate the email format client-side, and on success print a masked confirmation. You have a maximum of **3 attempts** before aborting.

**Do not skip steps.** Each prompt uses the `AskUserQuestion` tool.

## Step 1 — Collect credentials (up to 3 attempts)

Set `ATTEMPTS=0`.

Repeat up to 3 times:

1. Increment `ATTEMPTS`.
2. Use `AskUserQuestion` to ask:
   - **Question:** "Please enter your email address."
   - **Header:** "Login — email (attempt {{ATTEMPTS}} of 3)"
3. Use `AskUserQuestion` to ask:
   - **Question:** "Please enter your password."
   - **Header:** "Login — password"

### Email validation

After collecting the email, validate it inline using a shell regex (RFC 5322 simple pattern). Run this via Bash — no external dependencies required:

```bash
EMAIL="<the-email-entered>"
if echo "$EMAIL" | grep -qE '^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$'; then
  echo "VALID"
else
  echo "INVALID"
fi
```

- If the result is `VALID` → proceed to Step 2 (success path).
- If the result is `INVALID`:
  - Print a user-friendly error message: `Invalid email address: "{{EMAIL}}". Please use the format user@example.com.`
  - If `ATTEMPTS < 3` → loop back and re-prompt.
  - If `ATTEMPTS == 3` → print `Login failed: too many invalid email attempts. Please try again later.` and stop.

## Step 2 — Success confirmation

On successful email validation, print a masked confirmation. Mask the local part of the email (everything before `@`) so only the first character is visible, followed by `***`. For example:

- `alice@example.com` → `Logged in as a***@example.com`
- `bob.smith@corp.io` → `Logged in as b***@corp.io`

Compute the masked email via Bash:

```bash
LOCAL="${EMAIL%%@*}"
DOMAIN="${EMAIL#*@}"
MASKED="${LOCAL:0:1}***@${DOMAIN}"
echo "Logged in as ${MASKED}"
```

Print the masked confirmation and stop.
