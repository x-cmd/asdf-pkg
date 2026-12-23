# asdf-pkg —— x-cmd 打包 CLI 的 asdf 插件

> 一个仓管所有工具：`asdf plugin add <工具> https://github.com/x-cmd/asdf-pkg`

## 怎么用

```sh
asdf plugin add zhhz https://github.com/x-cmd/asdf-pkg
asdf list all zhhz
asdf install zhhz 0.8.4
asdf global zhhz 0.8.4
```

国内加速（索引走 jsDelivr 镜像）：

```sh
export X_CMD_ASDF_MIRROR=cn
```

## 原理

asdf 插件 = 一个仓根下有 `bin/list-all`、`bin/download`、`bin/install` 三个脚本。
`asdf plugin add <名字> <url>` 会把仓克隆到 `~/.asdf/plugins/<名字>` ⇒
**插件目录的 basename 就是工具名**，脚本据此去索引里找自己的版本与产物。

索引（`meta/<工具>.json`）由 GitHub Pages 提供：
`https://x-cmd.github.io/asdf-pkg/<工具>.json`

索引是 JSON，但布局是**逐行一个键**（`tools/gen_meta.py` 生成）——
插件只用 awk 取字段，不要求用户装 jq 或 python。

## 索引长什么样

```json
{
  "name": "zhhz",
  "versions": ["0.8.4"],
  "artifacts": {
    "0.8.4": {
      "darwin-arm64": {
        "url": "https://github.com/ljh-sh/zhhz/releases/download/v0.8.4/zhhz-aarch64-apple-darwin.tar.xz",
        "sha256": "b27740..."
      }
    }
  }
}
```

平台标识：`linux-amd64` / `linux-arm64` / `darwin-amd64` / `darwin-arm64` / `windows-amd64`。

## 加一个包

1. 在 `manifest/<工具>.yml` 写清单（版本 + 各平台 url + sha256）：

```yaml
name: zhhz
homepage: https://github.com/ljh-sh/zhhz
license: Apache-2.0
releases:
  - version: "0.8.4"
    assets:
      darwin.arm64.0:
        url: https://.../zhhz-aarch64-apple-darwin.tar.xz
        sha256: b27740...
```

2. 生成索引并提交：

```sh
python3 tools/gen_meta.py manifest/zhhz.yml --out-dir meta
```

3. 插件脚本不用改 —— 它按目录 basename 认工具。

## 目录

```
bin/            asdf 插件脚本（_common.sh / list-all / download / install）
manifest/       清单（人写的源）
meta/           索引（生成的，Pages 发布的就是它）
tools/gen_meta.py
```

## 环境变量

| 变量 | 作用 |
|---|---|
| `X_CMD_ASDF_INDEX_URL` | 索引基址（整地址覆盖）|
| `X_CMD_ASDF_MIRROR=cn` | 镜像优先 |
| `X_CMD_ASDF_INDEX_BASE` | 索引基址（默认 GitHub Pages）|
| `X_CMD_ASDF_PKG_NAME` | 覆盖工具名（默认取插件目录 basename）|
