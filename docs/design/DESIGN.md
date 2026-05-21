# Codex Pool — 多账号统一管理方案

## 背景

Evan 拥有多个 Codex Plus 会员账号，每个账号有使用额度限制。
当前痛点：额度用完后需要手动切换账号，每次都要重新输入账号密码 + 验证码，流程繁琐。

## 目标

构建一个统一工具平台，实现：
- 一键切换账号（无需重新输入密码/验证码）
- 自动检测额度耗尽并轮转账号
- 多账号统一管理，无需关心当前用的是哪个

---

## 技术调研：Codex CLI 认证机制

Codex CLI 的认证信息存储在 `~/.codex/auth.json`，核心字段：

```json
{
  "auth_mode": "chatgpt",
  "tokens": {
    "refresh_token": "rt_xxx...",
    "access_token":  "eyJhbG...",
    "id_token":      "eyJhbG...",
    "account_id":    "c84ca554-..."
  },
  "last_refresh": "2026-05-21T14:14:02Z"
}
```

### auth.json 字段分析

| 字段 | 作用 | 重要性 |
|------|------|:------:|
| `access_token` | 每次 API 请求的短期凭证（~1 小时有效） | ⭐⭐⭐ |
| `refresh_token` | 用来自动刷新 access_token，**不需要重新登录** | ⭐⭐⭐ |
| `account_id` | UUID 标识哪个 OpenAI 账号，用于智能切换检测 | ⭐⭐ |
| `last_refresh` | token 上次刷新时间戳，定位过期问题 | ⭐ |
| `id_token` | OpenID Connect 的 JWT，告诉客户端"用户是谁"，不影响 API 调用 | ⭐ |

**关键发现**：
- refresh token 是长期有效的（通常数周~数月），切换账号时只需要替换它
- 首次 `codex login` 需要浏览器 + 密码 + 验证码，但之后用 refresh token 换取 access token 不需要

---

## v2 核心发现：Token 撤销问题

### 问题

实验证实：在同一台机器上，对同一个 Codex CLI OAuth 客户端先后执行 `codex login` 登录两个不同的 OpenAI 账号，**OpenAI 服务端会撤销第一个账号的 refresh token**。

```
时间线：
  codex login 账号A → refresh_token_A 有效 ✓
  codex login 账号B → refresh_token_A 被撤销 ✗
  switch 到账号A → "refresh token revoked" 错误
```

### 根因

OpenAI 的 OAuth 安全策略可能是：同一机器 + 同一客户端 ID → 单会话互斥，新登录撤销旧会话。
`codex login` 写入 `~/.codex/auth.json` 时通知了服务端，服务端判定为"设备切换账号"而撤销前一会话。

---

## v2 方案：隔离登录 + 共享使用

### 核心思路

**只在「add / re-add（登录）」时隔离 `~/.codex/` 目录，日常使用时完全共享。**

| 阶段 | 操作 | `.codex/` 状态 |
|------|------|---------------|
| **add/re-add** | 把 `.codex/` 移走 → 干净目录 login → 取出 auth.json → 恢复原 `.codex/` | 临时隔离，不触发撤销 |
| **switch** | 只替换 `auth.json` | 共享不变 |
| **codex exec** | 正常使用 | 所有 sessions/config/plugins 共享 |

### add 流程（详细）

```
┌─────────────────────────────────────────────────────┐
│  codex-pool add evan-plus-2                         │
├─────────────────────────────────────────────────────┤
│                                                     │
│  1. mv ~/.codex → /tmp/codex-pool-backup-XXXXXX/   │  ← 保护现有会话
│                                                     │
│  2. mkdir ~/.codex          ← 空目录               │  ← 隔离环境
│     codex login             ← OAuth 回调到此       │
│                                                     │
│  3. cp ~/.codex/auth.json → accounts/evan-plus-2/  │  ← 收藏 token
│                                                     │
│  4. rm -rf ~/.codex                                 │  ← 恢复原始
│     mv /tmp/backup/codex → ~/.codex/                │     sessions/
│                                                     │     config.toml
│  结果：                                             │     plugins/
│  • evan-plus-2 的 refresh token 已保存到 pool       │     history.jsonl
│  • evan-plus-1 的 refresh token 未被撤销            │     → 一条不少
│  • ~/.codex/ 回到 add 之前的状态                    │
└─────────────────────────────────────────────────────┘
```

### switch 流程

```
┌─────────────────────────────────────────────────────┐
│  codex-pool switch evan-plus-2                      │
├─────────────────────────────────────────────────────┤
│                                                     │
│  1. 回存：把当前账号的最新 access_token 写回 pool   │
│  2. 替换：cp accounts/evan-plus-2/auth.json →       │
│           ~/.codex/auth.json                        │
│  3. 标记：echo "evan-plus-2" > active               │
│                                                     │
│  其余文件不变：sessions/ config.toml plugins/ ...   │
└─────────────────────────────────────────────────────┘
```

### 你的顾虑 —— 已解决

| 顾虑 | 实际情况 |
|------|---------|
| "切账号后历史记录没了？" | ✅ 不会。`.codex/sessions/` 始终是同一个目录 |
| "配置/插件要维护两份？" | ✅ 不需要。`config.toml` 和 `plugins/` 完全共享 |
| "token 会被撤销？" | ✅ 不会。login 在隔离目录中完成，互不干扰 |
| "切换需要验证码？" | ✅ 不需要。pool 里存的就是 refresh token |

---

## 三种实现方案对比（历史记录）

### 方案 A：Shell 脚本 Wrapper（已实现）

| 项目 | 内容 |
|------|------|
| 复杂度 | ★★☆☆☆ — 约 350 行 bash |
| 核心机制 | 隔离目录 login + symlink/auth.json 切换 |
| 优点 | 零依赖，立刻能用，验证码只需一次 |

### 方案 B：Python CLI 工具（后续计划）

| 项目 | 内容 |
|------|------|
| 复杂度 | ★★★☆☆ |
| 核心机制 | argparse CLI + SQLite 配额追踪 + 自动重试 |
| 优点 | 完整状态管理、配额历史、自动轮转 |

### 方案 C：集成到 Hermes Agent 的 credential_pool

依赖 Hermes 架构支持，待评估。

---

## 下一步（Phase 2 计划）

当前 v2 已解决核心痛点。后续可叠加：
- 自动检测配额耗尽并轮转
- 额度用量追踪面板
- 与 Hermes credential_pool 集成
