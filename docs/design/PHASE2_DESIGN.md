# Phase 2: 自动配额检测与轮转（设计规划）

> 状态：设计阶段，尚未实现

## 背景

当前 v2 已实现多账号 token 管理和一键切换，但配额耗尽仍需用户手动感知和切换。
Phase 2 的目标是让这个切换过程自动化。

---

## 命令设计

### auto — 自动检测 + 轮转（前台命令，非后台守护进程）

```
codex-pool auto -- "codex exec 的参数"
```

适用场景：`codex exec` 一次性任务。执行过程中检测配额耗尽并自动换账号重试。

**流程：**

```
auto -- "task"
  │
  ├─ 1. 从当前活跃账号开始
  ├─ 2. 执行 codex exec "task"，实时监控输出
  ├─ 3. 正常结束 → 报告完成，退出 ✓
  ├─ 4. 检测到配额耗尽信号（HTTP 429 / "rate limit exceeded" ...）
  │     │
  │     ├─ 标记当前账号: status=exhausted, exhausted_at=时间戳
  │     ├─ 从 pool 中找下一个可用账号（status != exhausted）
  │     ├─ 切换到该账号
  │     └─ 回到步骤 2（重试同一个 task）
  │
  └─ 5. 所有账号都 exhausted →
         报告: "全部账号配额用完。最早恢复时间: YYYY-MM-DD HH:MM"
         退出 ✗
```

### reset — 手动清除 exhausted 状态（可能不需要）

```
codex-pool reset <name>
```

将指定账号从 exhausted 恢复为 active。

**替代方案**（更优）：在 auto 逻辑中自动判断 — 如果 `exhausted_at` 距今超过 24 小时，自动认为配额已刷新。

---

## 配额耗尽检测策略

### 信号识别

需监控 Codex 的标准输出和标准错误，匹配以下模式：

| 模式 | 说明 |
|------|------|
| `HTTP 429` | OpenAI API 限流 |
| `rate limit` | 描述性限流提示 |
| `quota exceeded` | 配额耗尽 |
| `insufficient_quota` | API 返回的原始错误码 |
| `exceeded your current quota` | OpenAI 标准错误信息 |

### 数据结构扩展

`accounts/<name>/meta.json` 新增字段：

```json
{
  "name": "evan-plus-1",
  "added": "2026-05-21T10:00:00Z",
  "last_used": "2026-05-21T15:00:00Z",
  "account_id": "c84ca554-...",
  "status": "exhausted",
  "exhausted_at": "2026-05-21T15:30:00Z"
}
```

| 字段 | 类型 | 说明 |
|------|------|------|
| `status` | `active` / `exhausted` | 当前账号状态 |
| `exhausted_at` | ISO 8601 | 配额耗尽时间，用于自动恢复判断 |

---

## TUI 场景的局限性

`codex` 直接进入 TUI 交互式对话时，**无法在会话中途切换账号**：

1. TUI 进程持有当前 `~/.codex/auth.json` 的引用
2. 替换 auth.json 不会让已运行的 TUI 进程认新账号
3. 对话上下文（sessions）绑定在同一个进程中

**结论：Phase 2 不处理 TUI 中途切换，只处理 `codex exec` 一次性任务。**

对于 TUI 场景，可以在「进入 TUI 之前」做预防性检查（参见 PHASE3_CHECK.md，待规划）。

---

## 待解决问题

1. **auto 的重试次数上限**：如果任务本身有问题（不是配额耗尽，是真的出 bug），auto 会无限重试消耗所有账号的配额。需要设置最大重试次数。

2. **配额恢复时间的获取**：OpenAI Plus 的配额刷新周期是多久？是否可以从 API 响应中获取 "retry-after" 信息？如果取不到，需要用户手动配置。

3. **多个账号同时恢复**：如果按天刷新，所有 Plus 账号可能在同一天 00:00 UTC 同时恢复。auto 需要能够批量重置。

4. **选择哪种语言实现**：Shell（方案 A）或 Python（方案 B）。Shell 在 stdout 监控和模式匹配方面能力有限，Python 可能更适合 Phase 2。

---

## 与 Phase 1 (v2) 的关系

Phase 2 是叠加层，不修改现有的 add / switch / list / status / rm / codex 命令。
新增的 auto / reset 命令利用现有 pool 结构和 active 标记。
