# asdf-pkg —— x-cmd 打包 CLI 的 asdf 插件集

> **加一次，装多个。** 一个仓管所有工具：`asdf plugin add x-cmd https://github.com/x-cmd/asdf-pkg`
> 之后 `spinip`、`token-actuary`、`zhhz`…… 都能直接 `asdf install`。

---

## 装

### 两步

```sh
asdf plugin add x-cmd https://github.com/x-cmd/asdf-pkg   # clone 一次
~/.asdf/plugins/x-cmd/bin/plugin-link                     # 注册全部工具
```

### 然后随便装

```sh
asdf install spinip latest            # 不记版本号：装索引里最大的那个
asdf install spinip 0.3.0             # 指定版本
asdf install token-actuary latest
asdf install zhhz 0.8.4

asdf global spinip 0.3.0
asdf global token-actuary 0.1.2
```

**为什么要有第二条命令？**
asdf 的插件是**一个目录**（`~/.asdf/plugins/<名字>`），不是一个仓。
一个仓里的多个工具要都能 `asdf install`，就得给每个工具一个指向同一仓的链接；
而 `asdf plugin add` 只 clone、**不跑插件脚本**，asdf 也没有「add 之后」的钩子
⇒ 注册这一步只能由 `plugin-link` 来做。

`plugin-link` 是幂等的：重跑不会坏；只想注册某一个工具就给它名字
（`plugin-link spinip`）。

**关于 `latest`**：asdf 的 `install` 不带版本时只查 `.tool-versions` 与环境变量，
不会替你挑最新的 —— 所以本插件提供 `bin/latest`（asdf 0.20 的标准约定），
`asdf install <工具> latest` 就是「装当前最新」，不用记版本号。
多个版本可以并存（asdf 按目录存版本，`asdf list all <工具>` 看得见）。

**asdf 0.20 的两个约定**（踩过）：
- `list-all` 的输出必须是**单行、空格分隔** —— asdf 0.20 会把整个输出当一个字符串
  塞给 awk，多行直接报 `awk: newline in string`。
- `latest` 要由 `bin/latest` 给出，**不能**混在 `list-all` 的版本列表里。


## 为什么是「加一次」

asdf 的插件目录是一仓一目录（`~/.asdf/plugins/<插件名>`），所以通常一个工具一个仓。
我们把 N 个工具放进同一个仓，于是：

| 做法 | clone 次数 | 结果 |
|---|---|---|
| 每个工具各 `asdf plugin add` | N 次 | 同一个仓被 clone N 遍 |
| **符号链接**（本仓的做法） | **1 次** | 每个工具一个插件名，共享一份仓 |

链接指向同一个目录，而插件脚本靠**插件目录名**认自己（`basename`），
所以链接名叫 `spinip` 时它就知道自己是 spinip。

```sh
~/.asdf/plugins/
├── x-cmd/          ← 真的仓（clone 一次）
├── spinip   -> x-cmd
├── token-actuary -> x-cmd
└── zhhz     -> x-cmd
```

`plugin-link` 也可以只注册指定的工具：

```sh
~/.asdf/plugins/x-cmd/bin/plugin-link spinip
```

## 仓里有什么工具

```sh
~/.asdf/plugins/x-cmd/bin/plugin-list
```

当前收录：

| 工具 | 版本 | 说明 |
|---|---|---|
| `spinip` | 0.3.0 | 把最快的边缘 IP 钉进 `/etc/hosts`（Zig，零守护进程）|
| `token-actuary` | 0.1.2 | 审计 LLM API token 与用量 |
| `zhhz` | 0.8.4 | 简繁转换（纯 Rust 重写的 OpenCC）|

## 索引长什么样

索引（`meta/<工具>.json`）由 GitHub Pages 提供：

```
https://x-cmd.github.io/asdf-pkg/meta/spinip.json
```

```json
{
  "name": "spinip",
  "versions": ["0.3.0"],
  "artifacts": {
    "0.3.0": {
      "darwin-arm64": {
        "url": "https://github.com/spinip/spinip/releases/download/v0.3.0/spinip-0.3.0-aarch64-macos.tar.xz",
        "sha256": "2360aa..."
      }
    }
  }
}
```

**布局是逐行一个键**（`tools/gen_meta.py` 生成）—— 插件只用 `awk` 取字段，
所以用户不装 `jq`、不装 `python` 也能装东西。

平台标识：`linux-amd64` / `linux-arm64` / `darwin-amd64` / `darwin-arm64` /
`windows-amd64` / `windows-arm64`。

## 索引从哪来

插件目录里**自带索引**（`meta/<工具>.json` 就在仓里）⇒ `asdf list all` 与
`asdf install` 都直接读本地，**不联网**（国内也不卡）。

想要线上最新版：`git -C ~/.asdf/plugins/x-cmd pull`（或 `X_CMD_ASDF_INDEX_REMOTE=1` 强制走网络）。

## 国内加速

```sh
export X_CMD_ASDF_MIRROR=cn
```

需要联网取索引时，镜像优先（jsDelivr 走仓文件，不是 Pages），失败再回主源。

## 环境变量

| 变量 | 作用 |
|---|---|
| `X_CMD_ASDF_INDEX_URL` | 索引基址（整地址覆盖）|
| `X_CMD_ASDF_INDEX_BASE` | 索引基址（默认 GitHub Pages）|
| `X_CMD_ASDF_INDEX_REMOTE=1` | 强制走网络取索引（默认用本地那份）|
| `X_CMD_ASDF_MIRROR=cn` | 镜像优先 |
| `X_CMD_ASDF_PKG_NAME` | 覆盖工具名（默认取插件目录名）|
| `ASDF_PLUGINS_DIR` | asdf 插件目录（默认 `~/.asdf/plugins`）|

## 加一个包

1. 在 `manifest/<工具>.yml` 写清单（版本 + 各平台 url + sha256）：

```yaml
name: spinip
homepage: https://github.com/spinip/spinip
license: MIT
releases:
  - version: "0.3.0"
    assets:
      darwin.arm64.0:
        url: https://github.com/spinip/spinip/releases/download/v0.3.0/spinip-0.3.0-aarch64-macos.tar.xz
        sha256: 2360aa...
```

2. 生成索引并提交：

```sh
python3 tools/gen_meta.py manifest/spinip.yml --out-dir meta
```

3. 插件脚本一个字都不用改 —— 它按插件目录名认工具。

清单本身由母版仓的渲染器生成（`x-cmd-pkg/mneme/tools/render_manifest.py`）：
包描述 + release 清单 ⇒ 各生态仓里的 `manifest/<工具>.yml`。

## 目录

```
bin/            asdf 插件脚本
  _common.sh      共享库（取索引、校验、解析）
  list-all        列出可用版本（集合模式下列出全部工具）
  download        下载产物到 $ASDF_DOWNLOAD_PATH
  install         解包装进 $ASDF_INSTALL_PATH
  plugin-list     列出仓里的工具
  plugin-link     把工具注册成 asdf 插件（符号链接）
manifest/       清单（人写的源，渲染器生成）
meta/           索引（生成的，GitHub Pages 发布的就是它）
tools/
  gen_meta.py     清单 → 索引
```

## 其他生态

同一个包也在这几个地方：

| 生态 | 装法 |
|---|---|
| conda / mamba / micromamba / pixi | `conda install -c https://x-cmd.github.io/conda-pkg <工具>` |
| Debian / Ubuntu | `apt install <工具>`（源 `https://www.x-cmd.com/deb`）|
| Rocky / RHEL | `dnf install <工具>`（源 `https://www.x-cmd.com/rpm`）|
| Alpine | `apk add <工具>`（源 `https://www.x-cmd.com/apk`）|
| Arch | `pacman -S <工具>`（源 `https://www.x-cmd.com/pacman`）|
| Homebrew | `brew install x-cmd/pkg/<工具>` |
| Scoop | `scoop install <工具>` |
| Nix | `nix run nixpkgs#<工具>` / flake |
