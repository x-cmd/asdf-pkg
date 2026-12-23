#!/usr/bin/env bash
# 一次把 x-cmd 的工具集装进 asdf：clone 一次 + 注册全部工具。
#
#   curl -fsSL https://raw.githubusercontent.com/x-cmd/asdf-pkg/main/tools/asdf-setup.sh | sh
#
# 为什么不能是 `asdf plugin add` 一条：
#   asdf 的插件是**一个目录**（~/.asdf/plugins/<名字>）不是一个仓，
#   一个仓里的多个工具要都能 `asdf install`，就得给每个工具一个指向同一仓的链接；
#   而 `asdf plugin add` 只 clone、不跑插件脚本，也没有 add 之后的钩子
#   ⇒ 注册这一步只能由本脚本（或 plugin-link）来做。
#
# 用法：asdf-setup.sh [工具...]     不给参数 = 注册全部
set -euo pipefail

REPO="${X_CMD_ASDF_REPO:-https://github.com/x-cmd/asdf-pkg}"
PLUGINS_DIR="${ASDF_PLUGINS_DIR:-$HOME/.asdf/plugins}"
COLLECTION="${X_CMD_ASDF_COLLECTION:-x-cmd}"
BIN_DIR="${X_CMD_ASDF_BIN_DIR:-$HOME/.local/bin}"

mkdir -p "$PLUGINS_DIR"

if [ ! -d "${PLUGINS_DIR}/${COLLECTION}" ]; then
    echo "clone ${REPO} -> ${PLUGINS_DIR}/${COLLECTION}"
    git clone --depth=1 "$REPO" "${PLUGINS_DIR}/${COLLECTION}"
else
    echo "已存在：${PLUGINS_DIR}/${COLLECTION}"
    # 已有的话顺手更新一下（索引会变）
    git -C "${PLUGINS_DIR}/${COLLECTION}" pull -q --ff-only 2>/dev/null || true
fi

"${PLUGINS_DIR}/${COLLECTION}/bin/plugin-link" "$@"

# 装一个短命令进 PATH，以后补注册不用再写长路径
mkdir -p "$BIN_DIR"
cat > "${BIN_DIR}/asdf-x-cmd" <<EOF
#!/usr/bin/env bash
# x-cmd 的 asdf 工具集 —— 补注册 / 看有哪些工具
exec "${PLUGINS_DIR}/${COLLECTION}/bin/plugin-link" "\$@"
EOF
chmod +x "${BIN_DIR}/asdf-x-cmd"
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) echo "提示：把 $BIN_DIR 加进 PATH，就能用 asdf-x-cmd 补注册" ;;
esac
