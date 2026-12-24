#!/usr/bin/env python3
"""把发布清单渲染成 asdf 索引 JSON。

输入 manifest/<pkg>.yml：
    name: zhhz
    homepage: https://github.com/ljh-sh/zhhz
    license: Apache-2.0
    releases:
      - version: "0.8.4"
        assets:
          darwin.arm64.0:
            url: https://.../zhhz-aarch64-apple-darwin.tar.xz
            sha256: b27740...
            mirror_url: https://...        # 可省

输出 meta/<pkg>.json —— **逐行一个键**的布局：asdf 插件用 awk 取字段，
不能依赖嵌套结构的解析器（不要求用户装 jq / python）。

用法：
    python3 tools/gen_meta.py manifest/zhhz.yml --out-dir meta
"""

import argparse
import json
import os
import sys

try:
    import yaml
except ImportError:
    sys.exit("需要 PyYAML：pip3 install pyyaml")

# 同一平台的变体（gnu / musl / any）—— asdf 取 gnu（常规）
VARIANT_PRIORITY = {"any": 0, "gnu": 1, "musl": 2}

# x-cmd tree 标识 → asdf 平台标识
TREE_TO_PLATFORM = {
    "darwin.arm64": "darwin-arm64",
    "darwin.x64": "darwin-amd64",
    "linux.arm64": "linux-arm64",
    "linux.x64": "linux-amd64",
    "win.x64": "windows-amd64",
    "windows.x64": "windows-amd64",
    "win.arm64": "windows-arm64",
    "windows.arm64": "windows-arm64",
}


def platform_of(tree):
    base = tree.split(".")[0:2]
    key = ".".join(base)
    if key not in TREE_TO_PLATFORM:
        sys.exit(f"未知 tree 标识：{tree}")
    return TREE_TO_PLATFORM[key]


def variant_of(tree):
    """tree 的第三段是变体（gnu / musl / any）；旧的「.0」当 any。"""
    parts = tree.split(".")
    if len(parts) < 3:
        return "any"
    v = parts[2]
    return "any" if v in ("0", "") else v


def render(pkg):
    """产出逐行一个键的 JSON 文本（awk 友好）。"""
    versions = [r["version"] for r in pkg["releases"]]
    out = []
    out.append("{")
    out.append(f'  "name": {json.dumps(pkg["name"])},')
    if pkg.get("homepage"):
        out.append(f'  "homepage": {json.dumps(pkg["homepage"])},')
    if pkg.get("license"):
        out.append(f'  "license": {json.dumps(pkg["license"])},')
    # versions 数组必须单行 —— list-all 用 awk 一次取完
    out.append(f'  "versions": {json.dumps(versions)},')
    out.append('  "artifacts": {')
    for i, rel in enumerate(pkg["releases"]):
        out.append(f'    {json.dumps(rel["version"])}: {{')
        # 同一平台可能有多个变体（gnu / musl）⇒ 按优先级挑一个
        plats = {}
        for tree, asset in rel.get("assets", {}).items():
            plat = platform_of(tree)
            pri = VARIANT_PRIORITY.get(variant_of(tree), 0)
            cur = plats.get(plat)
            if cur is None or pri > cur[0]:
                plats[plat] = (pri, asset)
        for j, (plat, (_, asset)) in enumerate(sorted(plats.items())):
            out.append(f'      {json.dumps(plat)}: {{')
            fields = [f'        "url": {json.dumps(asset["url"])}']
            if asset.get("mirror_url"):
                fields.append(f'        "mirror_url": {json.dumps(asset["mirror_url"])}')
            fields.append(f'        "sha256": {json.dumps(asset["sha256"])}')
            out.append(",\n".join(fields))
            out.append("      }" + ("," if j < len(plats) - 1 else ""))
        out.append("    }" + ("," if i < len(pkg["releases"]) - 1 else ""))
    out.append("  }")
    out.append("}")
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("manifest")
    ap.add_argument("--out-dir", default="meta")
    args = ap.parse_args()

    with open(args.manifest, encoding="utf-8") as f:
        pkg = yaml.safe_load(f) or {}

    os.makedirs(args.out_dir, exist_ok=True)
    out_path = os.path.join(args.out_dir, f"{pkg['name']}.json")
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(render(pkg))
    print(out_path)


if __name__ == "__main__":
    main()
