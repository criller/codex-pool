# Codex Pool (English)

> One-command account switcher for Codex CLI — quota exhausted? Switch and keep working.

[中文](./README.md) | [Help](./docs/help/HELP_EN.md)

## The Problem

### Why not just buy Pro?

| Plan | Monthly | Quota |
|------|--------:|------|
| Codex Pro | $100+ | Nearly unlimited |
| Codex Plus | ~$20 | Limited |

Many users land in the gap: one Plus isn't enough, but Pro is overkill.

> One quarter of Pro = five quarters of Plus.

**The sweet spot: 2–4 Plus accounts at $40–$80/month — more quota than you need, cheaper than Pro.**

### But multiple accounts create a new headache

```
Quota exhausted → codex logout → enter credentials → 2FA code → codex login → resume work
```

Doing this once is annoying. Twice? Pain. Three times? Nightmare.

**Codex Pool turns that into a single command:**

```
codex-pool switch evan-plus-2
```

No password. No 2FA. Instant switch.

---

## Use Cases

- 🎯 You have multiple Codex Plus subscriptions and want to squeeze every drop
- 🔄 Current account hits the limit — switch and keep working on the same project
- 📦 Manage multiple account sessions without constant logout/login

---

## Features

- ⚡ **One-command switch** — `switch` is instant, no password or 2FA needed
- 🔒 **Isolated login** — adding a new account never revokes existing tokens
- 📂 **Shared sessions** — history, config, and plugins persist across switches
- 🧹 **Zero dependencies** — a single Shell script, no Python/Node/Docker

---

## Quick Start

```bash
# 1. Install
cd ~/codex-pool
source install.sh && source ~/.zshrc

# 2. Add your first account (browser will open for login + 2FA)
codex-pool add evan-plus-1

# 3. Get to work
codex exec "write a Python web scraper"

# 4. Quota exhausted? Add a second account
codex-pool add evan-plus-2

# 5. Switch and keep going
codex-pool switch evan-plus-2
codex exec "continue where I left off"
```

> Each account only needs to log in once during `add`. Subsequent `switch` is seamless.

---

## Commands

| Command | Description |
|---------|-------------|
| `codex-pool add <name>` | Add a new account (isolated login, requires browser) |
| `codex-pool re-add <name>` | Refresh an expired token |
| `codex-pool switch <name>` | Switch to a saved account |
| `codex-pool list` | List all accounts |
| `codex-pool status` | Show active account details |
| `codex-pool rm <name>` | Remove an account |
| `codex-pool codex <args>` | Run any codex command with the active account |

For detailed usage and scenario examples, see **[HELP.md](./docs/help/HELP.md)** (Chinese) or **[HELP_EN.md](./docs/help/HELP_EN.md)**.

---

## How It Works

Codex CLI stores authentication in `~/.codex/auth.json`, which contains a long-lived `refresh_token`.

- **On `add`** — launches `codex login` inside an isolated `~/.codex/` directory, preventing the server from revoking other accounts' tokens
- **On `switch`** — replaces only `auth.json`; `sessions/`, `config.toml`, and `plugins/` are left untouched

This means your chat history, config, and plugins survive every account switch.

---

## Project Structure

```
codex-pool/
├── codex-pool.sh      # Core script
├── install.sh         # One-command installer
├── README.md          # Project overview (Chinese)
├── README_EN.md       # Project overview (English)
│
├── docs/
│   ├── design/
│   │   ├── DESIGN.md           # Design doc (Chinese)
│   │   └── PHASE2_DESIGN.md    # Phase 2 roadmap (Chinese)
│   └── help/
│       ├── HELP.md             # Usage guide (Chinese)
│       └── HELP_EN.md          # Usage guide (English)
│
├── accounts/          # Per-account token storage
│   ├── evan-plus-1/
│   │   ├── auth.json
│   │   └── meta.json
│   └── evan-plus-2/
│       └── ...
└── active             # Currently active account name
```

---

## Documentation

| Document | Content |
|----------|---------|
| [HELP_EN.md](./docs/help/HELP_EN.md) | Command reference + 7 scenarios + FAQ |
| [HELP.md](./docs/help/HELP.md) | Same, in Chinese |
| [DESIGN.md](./docs/design/DESIGN.md) | Technical research, auth analysis, alternatives (Chinese) |
| [PHASE2_DESIGN.md](./docs/design/PHASE2_DESIGN.md) | Phase 2: auto quota detection & rotation (Chinese) |

---

## Roadmap

- [x] v1 — Multi-account management + one-command switch
- [x] v2 — Isolated login to prevent token revocation
- [ ] Phase 2 — Auto-detection of quota exhaustion with rotation ([design doc](./docs/design/PHASE2_DESIGN.md))

---

## License

MIT
