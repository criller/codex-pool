# Codex Pool — Help

[中文](./HELP.md) | [Home](../README.md)

## Command Reference

| Command | Action | Login Required? |
|---------|--------|:---------------:|
| `codex-pool add <name>` | Add a new account (first-time login, saves token) | ✅ Once only |
| `codex-pool re-add <name>` | Refresh an expired/revoked token | ✅ |
| `codex-pool switch <name>` | Switch to a saved account | ❌ |
| `codex-pool list` | List all accounts + highlight active | — |
| `codex-pool status` | Show active account details | — |
| `codex-pool rm <name>` | Remove an account | — |
| `codex-pool codex <args>` | Run any codex command with the active account | ❌ |

---

## Scenarios

### 1. First-Time Setup

You just got the tool with one Codex Plus account.

```bash
# Install (once)
source ~/codex-pool/install.sh
source ~/.zshrc

# Add your first account — browser opens for login
codex-pool add evan-plus-1

# Done — start working
codex exec "write hello world"
```

### 2. Adding a Second Account

You bought another Plus subscription and want to add it to the pool.

```bash
codex-pool add evan-plus-2
```

> `add` runs `codex login` in an isolated directory — it will **not** revoke the first account's token.

### 3. Quota Exhausted — Switch Accounts

evan-plus-1 ran out. Switch to another.

```bash
codex-pool switch evan-plus-2

# Keep working on the same thing
codex exec "continue refactoring the auth module"
```

> Your sessions, config, and plugins stay intact. Only the account identity changes.

### 4. Check Current State

```bash
codex-pool list
```

Output:

```
  NAME                 LAST USED             ACCOUNT ID
  ────                 ─────────             ──────────
  ● evan-plus-1       2026-05-21T15:30       c84ca554-a5
    evan-plus-2       2026-05-20T10:00       357666fb-ee

  ● = currently active
```

```bash
codex-pool status
```

Output:

```
  Active: evan-plus-1

    Added:      2026-05-21T10:00:00
    Last used:  2026-05-21T15:30:00
    Account ID: c84ca554-a5a0-...
```

### 5. Token Expired — Re-Login

After some time, switching throws "refresh token was revoked."

```bash
# Refresh without removing the account
codex-pool re-add evan-plus-1
```

> `re-add` runs in an isolated environment just like `add`. Other accounts are unaffected.
> Metadata (added date, account ID) is preserved.

### 6. Confirm Account Before Entering TUI

```bash
# Check who's active
codex-pool status

# Switch if needed
codex-pool switch evan-plus-2

# Enter TUI
codex
```

### 7. Use the `codex` Alias Directly

After running `install.sh`, `codex` is aliased to the smart wrapper:

```bash
# Just use it — auto-detects and switches to the active account
codex exec "review this PR"
codex review
codex --help

# Equivalent to: codex-pool switch <active> && codex ...
```

---

## Installation

```bash
# One-command install, edits ~/.zshrc automatically
source ~/codex-pool/install.sh
source ~/.zshrc
```

Two shortcuts are added:

```bash
codex-pool    # alias for codex-pool.sh
codex         # smart wrapper — auto-switches + executes
```

### Use Without Installing

```bash
cd ~/codex-pool
./codex-pool.sh add evan-plus-1
./codex-pool.sh switch evan-plus-1
```

---

## File Layout

```
~/.codex/                          ← Codex CLI home directory (never changes)
  ├── auth.json                    ← the ONLY file that gets replaced
  ├── sessions/                    ← shared across all accounts
  ├── config.toml                  ← shared across all accounts
  ├── plugins/                     ← shared across all accounts
  └── history.jsonl                ← shared across all accounts

~/.codex-pool/                     ← codex-pool runtime data
  ├── accounts/                    ← per-account auth.json copies
  │   ├── evan-plus-1/auth.json
  │   └── evan-plus-2/auth.json
  └── active                       ← active account name

~/codex-pool/                      ← project code (git clone directory)
  ├── codex-pool.sh
  ├── install.sh
  └── docs/
```

---

## FAQ

### Q: Will my chat history be lost when switching accounts?

No. `switch` only replaces `auth.json`. `sessions/`, `config.toml`, and `plugins/` are untouched.

### Q: Why am I still getting errors after switching?

The refresh token may have expired. Run `codex-pool re-add <name>` to refresh it.

### Q: Can I run two TUI sessions with different accounts simultaneously?

Yes, but you'll need to manage `~/.codex/auth.json` manually. codex-pool tracks only one active account at a time.

### Q: Is Phase 2 (auto quota detection) implemented yet?

Not yet — it's in the design stage. See [PHASE2_DESIGN.md](../design/PHASE2_DESIGN.md) (Chinese).
