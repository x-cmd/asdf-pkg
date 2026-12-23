#!/usr/bin/env bash
# 一次把 x-cmd 的工具集装进 asdf：clone 一次 + 注册全部工具。
#
#   curl -fsSL https://raw.githubusercontent.com/x-cmd/asdf-pkg/main/tools/asdf-setup.sh | sh
#   # 或者已经 clone 过：
#   ~/.asdf/plugins/x-cmd/bin/plugin-link
#
# 用法：asdf-setup.sh [工具...]     不给参数 = 注册全部
set -euo pipefail

REPO="${X_CMD_ASDF_REPO:-https://github.com/x-cmd/asdf-pkg}"
PLUGINS_DIR="${ASDF_PLUGINS_DIR:-$HOME/.asdf/plugins}"
COLLECTION="${X_CMD_ASDF_COLLECTION:-x-cmd}"

mkdir -p "$PLUGINS_DIR"

if [ ! -d "${PLUGINS_DIR}/${COLLECTION}" ]; then
    echo "clone ${REPO} -> ${PLUGINS_DIR}/${COLLECTION}"
    git clone --depth=1 "$REPO" "${PLUGINS_DIR}/${COLLECTION}"
else
    echo "已存在：${PLUGINS_DIR}/${COLLECTION}"
fi

"${PLUGINS_DIR}/${COLLECTION}/bin/plugin-link" "$@"
