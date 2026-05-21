#!/bin/bash
# 快速安装 codex-pool
# 把 codex-pool.sh 加到 PATH，并设置 codex alias

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
POOL_SH="$SCRIPT_DIR/codex-pool.sh"
SHELLRC=""

# 检测用的 shell
case "$SHELL" in
    */zsh)  SHELLRC="$HOME/.zshrc" ;;
    */bash) SHELLRC="$HOME/.bashrc" ;;
    *)      echo "未知 shell: $SHELL"; exit 1 ;;
esac

echo ""
echo "  安装 codex-pool"
echo "  ────────────────"
echo ""

# 检查是否已安装
if grep -q "codex-pool.sh" "$SHELLRC" 2>/dev/null; then
    echo "  codex-pool 已存在于 $SHELLRC"
else
    echo "  将在 $SHELLRC 尾部添加 alias"
    echo ""

    cat >> "$SHELLRC" <<EOF

# === codex-pool: multi-account Codex manager ===
export PATH="$SCRIPT_DIR:\$PATH"
alias codex-pool='codex-pool.sh'
alias codex='codex-pool codex'
EOF

    echo "  ✓ 已添加到 $SHELLRC"
fi

echo ""
echo "  安装完成！运行以下命令生效："
echo -e "    ${BOLD}source $SHELLRC${NC}"
echo ""
echo "  然后就可以用:"
echo "    codex-pool add evan-plus-1"
echo "    codex-pool list"
echo "    codex exec '...'"
echo ""
