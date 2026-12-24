#!/usr/bin/env bash
# asdf 插件的共享库 —— list-all / download / install 都 source 它。
#
# 零外部依赖：只用到 bash 3.2 自带的 sed/awk/grep/curl，不依赖 jq。
# 索引是 JSON，但格式由本仓的 tools/gen_meta.py 生成（逐行一个键），
# 所以 awk 能可靠地取字段，不用解析嵌套。
#
# 两种模式：
#   单工具模式 —— 插件目录名就是工具名，meta/<工具>.json 存在
#   集合模式   —— 插件目录名不是任何工具（如 x-cmd），此时本仓是「工具集」
set -euo pipefail

# 插件目录 = 插件仓的根；asdf plugin add <name> <url> 会克隆到 ~/.asdf/plugins/<name>
PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_NAME="${X_CMD_ASDF_PKG_NAME:-$(basename "$PLUGIN_DIR")}"

# 集合的共享目录：符号链接指向它时，物理路径才是真正的仓
SHARED_DIR="$(cd "${PLUGIN_DIR}" && pwd -P)"

# 索引源：主源 = GitHub Pages；镜像 = jsDelivr（走 repo 文件，不是 gh-pages）
PRIMARY_INDEX_BASE="${X_CMD_ASDF_INDEX_BASE:-https://x-cmd.github.io/asdf-pkg/meta}"
MIRROR_INDEX_BASE="${X_CMD_ASDF_MIRROR_BASE:-https://cdn.jsdelivr.net/gh/x-cmd/asdf-pkg@main/meta}"

# 日志走 stderr —— asdf 对 list-all 的 stdout 敏感
log_info() { printf "[x-cmd:%s] %s\n" "$PKG_NAME" "$*" >&2; }
log_err()  { printf "[x-cmd:%s] ERROR: %s\n" "$PKG_NAME" "$*" >&2; exit 1; }

# 统一平台标识：linux-amd64 / linux-arm64 / darwin-amd64 / darwin-arm64 / windows-amd64
detect_platform() {
    local os arch
    case "$(uname -s)" in
        Linux*)  os="linux" ;;
        Darwin*) os="darwin" ;;
        MINGW*|MSYS*|CYGWIN*) os="windows" ;;
        *) log_err "Unsupported OS: $(uname -s)" ;;
    esac
    case "$(uname -m)" in
        x86_64|amd64)  arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
        armv7l)        arch="armv7" ;;
        *) log_err "Unsupported architecture: $(uname -m)" ;;
    esac
    printf "%s-%s" "$os" "$arch"
}

# 取索引：
#   1) 插件目录里就有 meta/<工具>.json ⇒ 直接用（离线可用，国内不卡）
#   2) 否则走网络：X_CMD_ASDF_INDEX_URL 覆盖 > X_CMD_ASDF_MIRROR=cn 镜像优先 > 主源优先
#      （X_CMD_ASDF_INDEX_REMOTE=1 强制走网络拿最新的）
fetch_metadata() {
    local out_file="$1" url
    local urls=()

    if [ "${X_CMD_ASDF_INDEX_REMOTE:-0}" != "1" ] && [ -f "${SHARED_DIR}/meta/${PKG_NAME}.json" ]; then
        cp "${SHARED_DIR}/meta/${PKG_NAME}.json" "$out_file"
        log_info "use local index: meta/${PKG_NAME}.json"
        return 0
    fi
    if [ -n "${X_CMD_ASDF_INDEX_URL:-}" ]; then
        urls+=("${X_CMD_ASDF_INDEX_URL%/}/${PKG_NAME}.json")
    elif [ "${X_CMD_ASDF_MIRROR:-}" = "cn" ]; then
        urls+=("${MIRROR_INDEX_BASE%/}/${PKG_NAME}.json" "${PRIMARY_INDEX_BASE%/}/${PKG_NAME}.json")
    else
        urls+=("${PRIMARY_INDEX_BASE%/}/${PKG_NAME}.json" "${MIRROR_INDEX_BASE%/}/${PKG_NAME}.json")
    fi
    for url in "${urls[@]}"; do
        log_info "fetch index: $url"
        if curl -fsSL --connect-timeout 5 --max-time 30 "$url" -o "$out_file" 2>/dev/null && [ -s "$out_file" ]; then
            return 0
        fi
    done
    log_err "Failed to fetch index for '${PKG_NAME}' from all sources."
}

# SHA256 校验：Linux 用 sha256sum，macOS 用 shasum
verify_sha256() {
    local file_path="$1" expected="$2" actual=""
    [ -n "$expected" ] || { log_info "no sha256 in index, skip verify"; return 0; }
    if command -v sha256sum >/dev/null 2>&1; then
        actual="$(sha256sum "$file_path" | awk '{print $1}')"
    elif command -v shasum >/dev/null 2>&1; then
        actual="$(shasum -a 256 "$file_path" | awk '{print $1}')"
    else
        log_err "neither sha256sum nor shasum found"
    fi
    [ "$actual" = "$expected" ] || log_err "sha256 mismatch: expected ${expected}, got ${actual}"
}

# 取某个版本/平台的字段（url / sha256 / mirror_url）
# 依赖 gen_meta.py 生成的布局：版本行、平台行、字段行各自独占一行。
# 用括号深度区分「平台对象结束」与「版本对象结束」——两者都是单独的 "}" 行。
parse_artifact_field() {
    local json_file="$1" target_ver="$2" target_plat="$3" target_key="$4"
    awk -v ver="\"${target_ver}\":" -v plat="\"${target_plat}\":" -v key="\"${target_key}\":" '
        function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
        {
            raw = $0
            t = trim(raw)
            c = raw; nopen = gsub(/\{/, "", c)
            c = raw; nclose = gsub(/\}/, "", c)

            if (!in_ver && index(t, ver) == 1) {
                in_ver = 1
                ver_depth = depth + nopen
            } else if (in_ver && !in_plat && index(t, plat) == 1) {
                in_plat = 1
                plat_depth = depth + nopen
            } else if (in_plat && index(t, key) == 1) {
                v = t
                sub(/^[^:]*:[ \t]*/, "", v)
                sub(/^"/, "", v)
                sub(/",?$/, "", v)
                print v
                exit
            }

            depth += nopen - nclose
            if (in_plat && depth < plat_depth) in_plat = 0
            if (in_ver && depth < ver_depth) { in_ver = 0; in_plat = 0 }
        }
    ' "$json_file"
}

# 版本列表 —— "versions" 数组可以单行，也可以跨行（取到 "]" 为止）
parse_versions() {
    awk '
        /"versions"[[:space:]]*:/ { started = 1; first = 1 }
        started {
            line = $0
            if (first) { sub(/^.*\[/, "", line); first = 0 }
            done = (index(line, "]") > 0)
            if (done) sub(/\].*$/, "", line)
            gsub(/[" ]/, "", line)
            gsub(/,/, " ", line)
            n = split(line, a, " ")
            for (i = 1; i <= n; i++) if (a[i] != "") print a[i]
            if (done) exit
        }
    ' "$1"
}

# 索引里的版本列表（去掉 "latest" 这个特殊值）
index_versions() {
    parse_versions "$1" | grep -v '^latest$'
}

# "latest" → 索引里最大的那个版本；其余原样返回
resolve_version() {
    local want="$1" json_file="$2"
    if [ "$want" != "latest" ]; then
        printf '%s\n' "$want"
        return 0
    fi
    local v
    v="$(index_versions "$json_file" | sort -V | tail -1)"
    [ -n "$v" ] || log_err "index has no version to resolve 'latest'"
    printf '%s\n' "$v"
}

# 本地索引里有没有这个工具（判定单工具 / 集合模式，零网络）
has_local_index() {
    [ -f "${SHARED_DIR}/meta/$1.json" ]
}

# 当前是不是集合模式（插件目录名不是任何工具）
is_collection() {
    ! has_local_index "$PKG_NAME"
}

# 仓里所有工具的名字（按 meta/*.json）
list_tools() {
    for f in "${SHARED_DIR}"/meta/*.json; do
        [ -e "$f" ] || continue
        basename "$f" .json
    done
}
