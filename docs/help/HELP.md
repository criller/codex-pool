# Codex Pool — 使用帮助

[English](./HELP_EN.md) | [返回首页](../README.md)

## 当前命令一览

| 命令 | 作用 | 需要登录？ |
|------|------|:--:|
| `codex-pool add <name>` | 添加新账号（首次登录保存 token） | ✅ 仅一次 |
| `codex-pool re-add <name>` | 刷新已过期的 token | ✅ |
| `codex-pool switch <name>` | 切换到指定账号 | ❌ |
| `codex-pool list` | 列出所有账号及当前活跃 | - |
| `codex-pool status` | 显示当前活跃账号详情 | - |
| `codex-pool rm <name>` | 删除账号 | - |
| `codex-pool codex <args>` | 用当前活跃账号执行任意 codex 命令 | ❌ |

---

## 场景指南

### 场景 1：首次设置

你刚拿到工具，只有一个 Codex Plus 账号。

```bash
# 安装（只需一次）
source ~/codex-pool/install.sh
source ~/.zshrc

# 添加第一个账号 — 浏览器会弹出来让你登录
codex-pool add evan-plus-1

# 搞定，可以直接用了
codex exec "写一个 hello world"
```

### 场景 2：添加第二个账号

又买了一个 Plus，想加到池子里。

```bash
codex-pool add evan-plus-2
```

> `add` 会在隔离环境中登录，不会撤销第一个账号的 token。

### 场景 3：额度用完，切换账号

evan-plus-1 的额度用完了，换个号继续干活。

```bash
codex-pool switch evan-plus-2

# 然后继续做之前的事
codex exec "继续重构 auth 模块"
```

> sessions、config、plugins 都在，只是换了账号身份。刚才的聊天记录和历史都在。

### 场景 4：查看当前状态

```bash
codex-pool list
```

输出：

```
  NAME                 LAST USED             ACCOUNT ID
  ────                 ─────────             ──────────
  ● evan-plus-1       2026-05-21T15:30       c84ca554-a5
    evan-plus-2       2026-05-20T10:00       357666fb-ee

  ● = 当前活跃
```

```bash
codex-pool status
```

输出：

```
  当前活跃: evan-plus-1

    添加时间:   2026-05-21T10:00:00
    上次使用:   2026-05-21T15:30:00
    Account ID: c84ca554-a5a0-...
```

### 场景 5：Token 过期了，需要重新登录

过了一段时间，切换账号时报 "refresh token was revoked"。

```bash
# 不删账号，只刷新 token
codex-pool re-add evan-plus-1
```

> `re-add` 和 `add` 一样走隔离环境，不会影响其他账号。
> 元数据（添加时间、account_id）保留不变。

### 场景 6：进 TUI 之前确认用的是对的账号

```bash
# 先看看当前是谁
codex-pool status

# 不对就切
codex-pool switch evan-plus-2

# 然后进 TUI
codex
```

### 场景 7：直接用 codex 命令（装了 alias 后）

安装 `install.sh` 后，`codex` 已经被 alias 成智能版：

```bash
# 直接用，自动检测并切换到活跃账号
codex exec "review this PR"
codex review
codex --help

# 等价于 codex-pool switch xxx && codex ...
```

---

## 安装

```bash
# 一键安装，自动修改 ~/.zshrc
source ~/codex-pool/install.sh
source ~/.zshrc
```

安装后可使用两个快捷命令：

```bash
codex-pool               # → codex-pool.sh 的别名
codex                    # → 智能包装版，自动切换账号
```

## 无安装使用

不装也可直接跑脚本：

```bash
cd ~/codex-pool
./codex-pool.sh add <name>
./codex-pool.sh switch <name>
```

---

## 文件布局

```
~/.codex/                          ← Codex CLI 主目录（始终不变）
  ├── auth.json                    ← 唯一被替换的文件
  ├── sessions/                    ← 所有账号共享
  ├── config.toml                  ← 所有账号共享
  ├── plugins/                     ← 所有账号共享
  └── history.jsonl                ← 所有账号共享

~/.codex-pool/                     ← codex-pool 运行时数据
  ├── accounts/                    ← 各账号 auth.json 副本
  │   ├── evan-plus-1/auth.json
  │   └── evan-plus-2/auth.json
  └── active                       ← 当前活跃账号名称

~/codex-pool/                      ← 项目代码（git clone 目录）
  ├── codex-pool.sh
  ├── install.sh
  └── docs/
```

## 常见问题

### Q: 切换账号后聊天记录会丢吗？

不会。`switch` 只替换 `auth.json`，`sessions/`、`config.toml`、`plugins/` 等完全不动。

### Q: 为什么有时候切换后还是不能用？

可能是 refresh token 过期了。用 `codex-pool re-add <name>` 刷新一下。

### Q: 可以同时开两个 TUI 窗口用不同账号吗？

可以，但需要手动管理 `~/.codex/auth.json`。codex-pool 一次只追踪一个活跃账号。

### Q: Phase 2 的自动配额检测做了吗？

还在设计阶段，详见 [PHASE2_DESIGN.md](../design/PHASE2_DESIGN.md)。
