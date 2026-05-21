# Codex Pool

> 多账号 Codex CLI 一键切换工具 — 额度用完？换个号继续干。

[English](./README_EN.md) | [使用帮助](./docs/help/HELP.md)

## 解决什么问题

### 背景：为什么不直接买 Pro？

| 方案 | 月费 | 额度 |
|------|-----:|------|
| Codex Pro | $100+ | 几乎无限 |
| Codex Plus | ~$20 | 有限额 |

很多人的实际用量就卡在中间 — 一个 Plus 不够用，Pro 又太贵。

> 一个季度的 Pro 费用 = 五个季度的 Plus 费用。

**最优解：买 2~4 个 Plus，总价 $40~$80，额度够用，还比 Pro 便宜。**

### 但多账号带来了新问题

```
额度用完 → codex logout → 输账号密码 → 收验证码 → 输验证码 → codex login → 继续干活
```

换一次就够烦了。两个账号？重复一遍。三个？崩溃。

**Codex Pool 把这个流程变成一条命令：**

```
codex-pool switch evan-plus-2
```

不需要密码，不需要验证码。秒切。

---

## 使用场景

- 🎯 你有 N 个 Codex Plus 会员，想把额度榨干
- 🔄 当前账号限额用完了，换个号继续同一个项目
- 📦 想统一管理多个账号的登录态，不用反复注销登录

---

## 特性

- ⚡ **一键切换** — `switch` 秒切账号，无需密码和验证码
- 🔒 **隔离登录** — 添加新账号不会撤销已有账号的 token
- 📂 **共享会话** — 切换后历史记录、配置、插件都还在
- 🧹 **零依赖** — 一个 Shell 脚本，不需要 Python、Node、Docker

---

## 快速开始

```bash
# 1. 安装
cd ~/codex-pool
source install.sh && source ~/.zshrc

# 2. 添加第一个账号（浏览器会弹出，输入密码 + 验证码）
codex-pool add evan-plus-1

# 3. 开工
codex exec "写一个 Python 爬虫"

# 4. 额度用完了？添加第二个账号
codex-pool add evan-plus-2

# 5. 一秒切换，继续干活
codex-pool switch evan-plus-2
codex exec "继续刚才的任务"
```

> 每个账号只需要在 `add` 时登录一次。之后 `switch` 完全无感。

---

## 命令

| 命令 | 说明 |
|------|------|
| `codex-pool add <name>` | 添加新账号（隔离登录，需浏览器验证） |
| `codex-pool re-add <name>` | 刷新已过期的 token |
| `codex-pool switch <name>` | 切换到指定账号 |
| `codex-pool list` | 列出所有账号 |
| `codex-pool status` | 显示当前账号详情 |
| `codex-pool rm <name>` | 删除账号 |
| `codex-pool codex <args>` | 用当前账号执行任意 codex 命令 |

详细用法和场景示例见 **[HELP.md](./docs/help/HELP.md)**。

---

## 安装

```bash
# 一键安装，自动配置 ~/.zshrc
source ~/codex-pool/install.sh
source ~/.zshrc
```

安装后可使用两个快捷命令：

```bash
codex-pool    # 等价于 codex-pool.sh
codex         # 智能包装版，自动切换 + 执行
```

### 无安装使用

```bash
cd ~/codex-pool
./codex-pool.sh add evan-plus-1
./codex-pool.sh switch evan-plus-1
```

---

## 原理

Codex CLI 的登录信息存储在 `~/.codex/auth.json`，其中包含长期有效的 `refresh_token`。

- **add 时**：在隔离的 `~/.codex/` 目录中执行 `codex login`，防止服务端撤销其他账号的 token
- **switch 时**：只替换 `auth.json` 一个文件，其余 `sessions/`、`config.toml`、`plugins/` 完全不动

因此切换账号后，你的聊天记录、配置、插件都在。

---

## 项目结构

```
codex-pool/                    # 项目代码（git clone）
├── codex-pool.sh              # 核心脚本
├── install.sh                 # 一键安装
├── README.md / README_EN.md   # 项目总览
│
├── docs/
│   ├── design/
│   │   ├── DESIGN.md
│   │   └── PHASE2_DESIGN.md
│   └── help/
│       ├── HELP.md
│       └── HELP_EN.md
│
└── .gitignore

~/.codex-pool/                 # 运行时数据（自动生成）
├── accounts/                  # 各账号 token 存储
│   ├── evan-plus-1/
│   │   ├── auth.json
│   │   └── meta.json
│   └── evan-plus-2/
│       └── ...
└── active                     # 当前活跃账号
```

---

## 文档

| 文档 | 内容 |
|------|------|
| [HELP.md](./docs/help/HELP.md) | 命令详解 + 7 个使用场景 + FAQ |
| [DESIGN.md](./docs/design/DESIGN.md) | 技术调研、认证机制分析、方案对比 |
| [PHASE2_DESIGN.md](./docs/design/PHASE2_DESIGN.md) | Phase 2：自动配额检测与轮转（规划中） |

---

## 路线图

- [x] v1 — 多账号管理 + 一键切换
- [x] v2 — 隔离登录，防止 token 互斥撤销
- [ ] Phase 2 — 自动检测配额耗尽并轮转（[设计文档](./docs/design/PHASE2_DESIGN.md)）

---

## License

MIT
