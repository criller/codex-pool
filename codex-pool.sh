#!/bin/bash
# -*- mode: shell-script -*-
# codex-pool — Multi-account Codex CLI token manager
#
# 核心原理：
#   Codex CLI 的认证存于 ~/.codex/auth.json，内含长期有效的 refresh_token。
#   每个账号只需登录一次保存 token，后续切换直接替换文件，无需密码/验证码。
#
# 关键设计（v2）：
#   add 时隔离 ~/.codex/ 目录，防止 OpenAI 撤销其他账号的 refresh token。
#   切换时只替换 auth.json，sessions/plugins/config 完全共享不受影响。
#
# 用法：
#   codex-pool add <name>      登录新账号并保存 token（需要浏览器验证）
#   codex-pool re-add <name>   刷新已过期/被撤销的 token（需要浏览器验证）
#   codex-pool switch <name>   切换到指定账号（秒级，不需要密码）
#   codex-pool list            列出所有账号
#   codex-pool status          显示当前活跃账号
#   codex-pool rm <name>       删除账号
#   codex-pool codex <args>    用当前账号执行 codex 命令（智能切换）

set -euo pipefail

POOL_DIR="${CODEX_POOL_DIR:-$(cd "$(dirname "$0")" && pwd)}"
ACCOUNTS_DIR="$POOL_DIR/accounts"
ACTIVE_FILE="$POOL_DIR/active"
CODEX_HOME="$HOME/.codex"
CODEX_AUTH="$CODEX_HOME/auth.json"
CODEX="codex"

# ─── colors ───────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

die()  { echo -e "${RED}✗${NC} $*" >&2; exit 1; }
ok()   { echo -e "${GREEN}✓${NC} $*"; }
info() { echo -e "${CYAN}→${NC} $*"; }
warn() { echo -e "${YELLOW}⚠${NC} $*"; }

# ─── helpers ──────────────────────────────────────

ensure_dir() {
    mkdir -p "$ACCOUNTS_DIR"
}

account_dir() {
    echo "$ACCOUNTS_DIR/$1"
}

auth_json_of() {
    echo "$ACCOUNTS_DIR/$1/auth.json"
}

meta_json_of() {
    echo "$ACCOUNTS_DIR/$1/meta.json"
}

active_name() {
    if [ -f "$ACTIVE_FILE" ]; then
        cat "$ACTIVE_FILE"
    else
        echo ""
    fi
}

set_active() {
    echo "$1" > "$ACTIVE_FILE"
}

# ─── add: 添加账号（v2 隔离版）────────────────────
#
# 核心设计：add / re-add 时，先将现有 ~/.codex/ 移走，
# 在干净的隔离目录中执行 codex login，拿到 auth.json 后
# 立即恢复原始 ~/.codex/。这样 login 不会触碰其他账号的
# 会话，OpenAI 不会触发 refresh token 撤销。切换时只替换
# auth.json，sessions / config / plugins 完全共享。

cmd_add() {
    local name="${1:-}"
    if [ -z "$name" ]; then
        die "用法: codex-pool add <name>"
    fi

    local adir
    adir="$(account_dir "$name")"

    if [ -d "$adir" ]; then
        die "账号 '$name' 已存在。如果 token 过期请用 codex-pool re-add $name；否则先 rm 删除。"
    fi

    echo ""
    echo -e "${BOLD}════════════════════════════════════════════${NC}"
    echo -e "  添加账号: ${BOLD}${YELLOW}$name${NC}"
    echo -e "${BOLD}════════════════════════════════════════════${NC}"
    echo ""
    info "即将在隔离环境中启动 codex login..."
    info "浏览器会自动打开，请完成登录（唯一一次需要密码和验证码）"
    echo ""

    # ── 隔离登录流程 ──
    local backup_dir=""
    local need_restore=false

    # Step 1: 保护现有 ~/.codex/
    if [ -d "$CODEX_HOME" ]; then
        backup_dir="$(mktemp -d /tmp/codex-pool-backup-XXXXXX)"
        mv "$CODEX_HOME" "$backup_dir/codex"
        need_restore=true
    fi

    # Step 2: 隔离目录 + 登录
    mkdir -p "$CODEX_HOME"

    local login_ok=false
    if $CODEX login; then
        login_ok=true
    fi

    # Step 3: 登录成功后，在恢复前保存 auth.json
    if $login_ok && [ -f "$CODEX_AUTH" ]; then
        ensure_dir
        mkdir -p "$adir"
        cp "$CODEX_AUTH" "$(auth_json_of "$name")"
        ok "token 已保存到 pool"
    fi

    # Step 4: 恢复原始 ~/.codex/
    rm -rf "$CODEX_HOME"
    if $need_restore; then
        mv "$backup_dir/codex" "$CODEX_HOME"
        rm -rf "$backup_dir"
        ok "原始 Codex 会话已恢复（sessions/plugins/config 完好无损）"
    fi

    # Step 5: 检查结果
    if ! $login_ok; then
        die "codex login 失败"
    fi

    # ── 写 meta ──
    local account_id
    account_id=$(python3 -c "import json; d=json.load(open('$(auth_json_of "$name")')); print(d.get('tokens',{}).get('account_id','unknown'))" 2>/dev/null || echo "unknown")

    cat > "$(meta_json_of "$name")" <<JSON
{
  "name": "$name",
  "added": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "last_used": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "account_id": "$account_id"
}
JSON

    set_active "$name"

    echo ""
    ok "账号 '${YELLOW}$name${NC}${GREEN}' 添加成功！${NC}"
    info "Account ID: $account_id"
    echo ""
    echo -e "  切换到其他账号: ${CYAN}codex-pool switch <name>${NC}"
    echo -e "  所有账号共享同一份 sessions / config / plugins"
    echo ""
}

# ─── re-add: 刷新已失效的 token ──────────────────

cmd_reaad() {
    local name="${1:-}"
    if [ -z "$name" ]; then
        die "用法: codex-pool re-add <name>"
    fi

    local adir
    adir="$(account_dir "$name")"

    if [ ! -d "$adir" ]; then
        die "账号 '$name' 不存在，请用 codex-pool add $name 创建"
    fi

    echo ""
    echo -e "${BOLD}════════════════════════════════════════════${NC}"
    echo -e "  刷新账号: ${BOLD}${YELLOW}$name${NC}（token 过期或已被撤销）"
    echo -e "${BOLD}════════════════════════════════════════════${NC}"
    echo ""
    info "将在隔离环境中重新登录，不影响其他账号..."

    # ── 隔离登录（与 add 相同的流程）──
    local backup_dir=""
    local need_restore=false

    if [ -d "$CODEX_HOME" ]; then
        backup_dir="$(mktemp -d /tmp/codex-pool-backup-XXXXXX)"
        mv "$CODEX_HOME" "$backup_dir/codex"
        need_restore=true
    fi

    mkdir -p "$CODEX_HOME"

    local login_ok=false
    if $CODEX login; then
        login_ok=true
    fi

    if $login_ok && [ -f "$CODEX_AUTH" ]; then
        cp "$CODEX_AUTH" "$(auth_json_of "$name")"
        ok "新的 refresh token 已保存"
    fi

    rm -rf "$CODEX_HOME"
    if $need_restore; then
        mv "$backup_dir/codex" "$CODEX_HOME"
        rm -rf "$backup_dir"
        ok "原始 Codex 会话已恢复"
    fi

    if ! $login_ok; then
        die "codex login 失败"
    fi

    # 更新 meta
    local meta_file
    meta_file="$(meta_json_of "$name")"
    if [ -f "$meta_file" ]; then
        python3 -c "
import json
d = json.load(open('$meta_file'))
d['last_refreshed'] = '$(date -u +%Y-%m-%dT%H:%M:%SZ)'
json.dump(d, open('$meta_file', 'w'), indent=2)
" 2>/dev/null || true
    fi

    echo ""
    ok "账号 '${YELLOW}$name${NC}${GREEN}' token 已刷新${NC}"
}

# ─── switch / list / status / rm / codex ──────────

cmd_switch() {
    local name="${1:-}"
    if [ -z "$name" ]; then
        die "用法: codex-pool switch <name>"
    fi

    local adir src_file
    adir="$(account_dir "$name")"
    src_file="$(auth_json_of "$name")"

    if [ ! -d "$adir" ]; then
        die "账号 '$name' 不存在，先 codex-pool add $name 添加"
    fi

    if [ ! -f "$src_file" ]; then
        die "账号 '$name' 缺少 auth.json，请 codex-pool re-add $name 刷新"
    fi

    # 回存当前活跃账号的最新 token（Codex 可能已刷新 access_token）
    if [ -f "$CODEX_AUTH" ]; then
        local cur_active
        cur_active=$(active_name)
        if [ -n "$cur_active" ] && [ "$cur_active" != "$name" ] && [ -d "$(account_dir "$cur_active")" ]; then
            cp "$CODEX_AUTH" "$(auth_json_of "$cur_active")"
        fi
    fi

    # 切换到目标账号
    cp "$src_file" "$CODEX_AUTH"
    set_active "$name"

    local meta_file
    meta_file="$(meta_json_of "$name")"
    if [ -f "$meta_file" ]; then
        python3 -c "
import json
d = json.load(open('$meta_file'))
d['last_used'] = '$(date -u +%Y-%m-%dT%H:%M:%SZ)'
json.dump(d, open('$meta_file', 'w'), indent=2)
" "$meta_file" 2>/dev/null || true
    fi

    ok "已切换到 ${BOLD}${YELLOW}$name${NC}"
    info "sessions / config / plugins 不受影响，可以继续之前的工作"
}

cmd_list() {
    ensure_dir

    local active
    active=$(active_name)

    if [ ! -d "$ACCOUNTS_DIR" ] || [ -z "$(ls -A "$ACCOUNTS_DIR" 2>/dev/null)" ]; then
        echo "没有保存的账号。用 codex-pool add <name> 添加第一个。"
        return
    fi

    echo ""
    printf "  %-20s  %-20s  %-s\n" "NAME" "LAST USED" "ACCOUNT ID"
    printf "  %-20s  %-20s  %-s\n" "────" "─────────" "──────────"

    for dir in "$ACCOUNTS_DIR"/*/; do
        local name marker last_used acid
        name=$(basename "$dir")

        if [ "$name" = "$active" ]; then
            marker="${GREEN}●${NC}"
        else
            marker=" "
        fi

        last_used=""; acid=""
        if [ -f "$dir/meta.json" ]; then
            last_used=$(python3 -c "import json; d=json.load(open('$dir/meta.json')); print(d.get('last_used','')[:16])" 2>/dev/null || echo "-")
            acid=$(python3 -c "import json; d=json.load(open('$dir/meta.json')); print(d.get('account_id','')[:12])" 2>/dev/null || echo "-")
        fi

        printf " %s %-19s  %-20s  %-s\n" "$marker" "$name" "${last_used:--}" "${acid:--}"
    done
    echo ""
    echo -e "  ${GREEN}●${NC} = 当前活跃"
    echo ""
}

cmd_status() {
    local active
    active=$(active_name)

    if [ -z "$active" ]; then
        echo "当前没有活跃账号。用 codex-pool add <name> 或 codex-pool switch <name>。"
        return
    fi

    local meta_file
    meta_file="$(meta_json_of "$active")"

    echo ""
    echo -e "  当前活跃: ${BOLD}${GREEN}$active${NC}"
    if [ -f "$meta_file" ]; then
        echo ""
        python3 -c "
import json
d = json.load(open('$meta_file'))
print(f'    添加时间:   {d.get(\"added\",\"?\")[:19]}')
print(f'    上次使用:   {d.get(\"last_used\",\"?\")[:19]}')
print(f'    Account ID: {d.get(\"account_id\",\"?\")}')
if 'last_refreshed' in d:
    print(f'    token刷新:   {d[\"last_refreshed\"][:19]}')
" 2>/dev/null
    fi
    echo ""
}

cmd_rm() {
    local name="${1:-}"
    if [ -z "$name" ]; then
        die "用法: codex-pool rm <name>"
    fi

    local adir
    adir="$(account_dir "$name")"

    if [ ! -d "$adir" ]; then
        die "账号 '$name' 不存在"
    fi

    local active
    active=$(active_name)

    echo -n "确认删除账号 '${YELLOW}$name${NC}'？(y/N) "
    read -r confirm
    if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
        echo "已取消"
        return
    fi

    rm -rf "$adir"

    if [ "$name" = "$active" ]; then
        rm -f "$ACTIVE_FILE"
        warn "已删除当前活跃账号。请 codex-pool switch <name> 切换到其他账号。"
    fi

    ok "已删除 '$name'"
}

cmd_codex() {
    local active
    active=$(active_name)

    if [ -z "$active" ]; then
        die "没有活跃账号。先 codex-pool add <name> 或 codex-pool switch <name>。"
    fi

    local src_file
    src_file="$(auth_json_of "$active")"

    if [ ! -f "$src_file" ]; then
        die "账号 '$active' 的 auth.json 丢失，请 codex-pool re-add $active 刷新。"
    fi

    # 检查 ~/.codex/auth.json 是否匹配当前活跃账号
    local need_switch=false
    if [ ! -f "$CODEX_AUTH" ]; then
        need_switch=true
    else
        local cur_acid pool_acid
        cur_acid=$(python3 -c "import json; d=json.load(open('$CODEX_AUTH')); print(d.get('tokens',{}).get('account_id',''))" 2>/dev/null || echo "")
        pool_acid=$(python3 -c "import json; d=json.load(open('$src_file')); print(d.get('tokens',{}).get('account_id',''))" 2>/dev/null || echo "")
        if [ "$cur_acid" != "$pool_acid" ]; then
            need_switch=true
        fi
    fi

    if $need_switch; then
        cp "$src_file" "$CODEX_AUTH"
    fi

    exec $CODEX "$@"
}

cmd_help() {
    echo ""
    echo -e "${BOLD}codex-pool${NC} — 多账号 Codex CLI 管理工具 (v2)"
    echo ""
    echo "  命令:"
    echo -e "    ${CYAN}add <name>${NC}          登录新账号（隔离环境，不撤销其他 token）"
    echo -e "    ${CYAN}re-add <name>${NC}       刷新已过期/被撤销的 token"
    echo -e "    ${CYAN}switch <name>${NC}       切换到指定账号（秒级，仅替换 auth.json）"
    echo -e "    ${CYAN}list${NC}                列出所有账号"
    echo -e "    ${CYAN}status${NC}              显示当前活跃账号信息"
    echo -e "    ${CYAN}rm <name>${NC}           删除账号"
    echo -e "    ${CYAN}codex <args>${NC}        用当前活跃账号执行 codex 命令"
    echo ""
    echo "  核心设计（v2）:"
    echo "    add/re-add → 隔离 ~/.codex/ 目录登录，保护其他账号的 refresh token"
    echo "    switch      → 仅替换 ~/.codex/auth.json，sessions/plugins/config 共享不变"
    echo ""
    echo "  安装到 shell（加到 ~/.zshrc 尾部）："
    echo -e "    ${BOLD}alias codex='$(realpath "$0") codex'${NC}"
    echo ""
    echo "  快速入门:"
    echo -e "    codex-pool add evan-plus-1       → 首次登录（隔离环境）"
    echo -e "    codex-pool add evan-plus-2       → 添加第二个（不会撤销第一个）"
    echo -e "    codex-pool switch evan-plus-2    → 一键切，session 不丢"
    echo -e "    codex exec '...'                 → 直接用当前账号干活"
    echo ""
}

# ─── main ─────────────────────────────────────────

CMD="${1:-help}"
ARG="${2:-}"
shift 2>/dev/null || true

case "$CMD" in
    add)     ensure_dir; cmd_add "$ARG" ;;
    re-add)  ensure_dir; cmd_reaad "$ARG" ;;
    switch)  ensure_dir; cmd_switch "$ARG" ;;
    list)    ensure_dir; cmd_list ;;
    status)  ensure_dir; cmd_status ;;
    rm)      ensure_dir; cmd_rm "$ARG" ;;
    codex)   cmd_codex "$@" ;;
    help|--help|-h) cmd_help ;;
    *)
        echo -e "${RED}未知命令: $CMD${NC}"
        cmd_help
        exit 1
        ;;
esac
