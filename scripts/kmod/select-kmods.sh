#!/bin/bash
# select-kmods.sh <OpenWrt根目录> <输出目录> <白名单> [签名私钥]
#
# 从整棵构建树里找出白名单需要的包（自动补依赖闭包），重建签名索引，生成 index.json。
#
# 为什么要传根目录而不是单个 packages 目录：
#   OpenWrt 的 FeedPackageDir 规则会把带 subdir 的包（luci / packages / base 等 feed）
#   输出到 bin/packages/<arch>/<feed>/，只有内核模块和 core 包落在
#   bin/targets/<board>/<subtarget>/packages/。只扫后者会漏掉全部插件。
#
# CI 里通常这样调：
#   APK=staging_dir/host/bin/apk \
#   scripts/kmod/select-kmods.sh /mnt/work/openwrt out kmods.list private-key.pem
set -euo pipefail

TOP=${1:?用法: select-kmods.sh <OpenWrt根目录> <输出目录> <白名单> [私钥]}
OUT=${2:?}
LIST=${3:?}
KEY=${4:-}
APK=${APK:-apk}

[ -d "$TOP" ] || { echo "找不到目录 $TOP" >&2; exit 1; }
[ -s "$LIST" ] || { echo "缺少白名单 $LIST" >&2; exit 1; }

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# 相对路径先转绝对：后面会 cd 到输出目录，相对路径会失效
abspath() { case "$1" in /*) printf '%s' "$1" ;; *) printf '%s/%s' "$(cd "$(dirname "$1")" && pwd)" "$(basename "$1")" ;; esac; }
TOP=$(abspath "$TOP")
OUT=$(abspath "$OUT")
LIST=$(abspath "$LIST")
[ -n "$KEY" ] && KEY=$(abspath "$KEY")
APK=$(abspath "$(command -v "$APK" || printf '%s' "$APK")")

rm -rf "$OUT" && mkdir -p "$OUT"

# 1) 递归收集整棵树的 .apk
#    优先 bin/targets（内核模块所在），其次 bin/packages（各 feed），最后 staging_dir
# 只把存在的目录交给 find（pipefail 下 find 遇到不存在的路径会返回非 0 并中止脚本）
SEARCH=()
for d in "$TOP/bin/targets" "$TOP/bin/packages" "$TOP/staging_dir/packages"; do
  [ -d "$d" ] && SEARCH+=("$d")
done
[ "${#SEARCH[@]}" -gt 0 ] || { echo "找不到 $TOP/bin，构建树不对？" >&2; exit 1; }

find "${SEARCH[@]}" -type f -name '*.apk' 2>/dev/null | sort -u > "$TMP/all.txt" || true
TOTAL=$(wc -l < "$TMP/all.txt")
[ "$TOTAL" -gt 0 ] || { echo "整棵树里没有 .apk（编译没产出？）" >&2; exit 1; }
echo "扫描到 $TOTAL 个 apk"

mapfile -t APKS < "$TMP/all.txt"
"$APK" mkndx -o "$TMP/scan.adb" --allow-untrusted "${APKS[@]}" >/dev/null 2>&1 \
  || { echo "扫描索引失败" >&2; exit 1; }
"$APK" adbdump "$TMP/scan.adb" >"$TMP/index.txt" 2>/dev/null

# 2) 依赖闭包（白名单 → 实际要发的包集合）
HERE=$(cd "$(dirname "$0")" && pwd)
python3 "$HERE/kmod-closure.py" "$LIST" "$TMP/index.txt" >"$TMP/selected.txt"
COUNT=$(wc -l <"$TMP/selected.txt")
[ "$COUNT" -gt 0 ] || { echo "白名单解析后一个包都没有" >&2; exit 1; }
echo "白名单 + 依赖闭包：$COUNT 个包"

# 3) 名字 → 文件路径（用索引里的版本做精确匹配，避免 samba4 / samba4-server 这类前缀误配）
python3 - "$TMP/index.txt" "$TMP/all.txt" "$TMP/selected.txt" "$TMP/copy.txt" "$TMP/missing.txt" <<'PY'
import os
import re
import sys

index_path, all_path, sel_path, out_path, miss_path = sys.argv[1:6]

versions, cur = {}, None
for line in open(index_path, encoding="utf-8", errors="replace"):
    line = line.rstrip("\n")
    m = re.match(r"^  - name: (.+)$", line)
    if m:
        cur = m.group(1)
        continue
    if cur is None:
        continue
    m = re.match(r"^    version: (.+)$", line)
    if m:
        versions[cur] = m.group(1)
        continue

files = [l.strip() for l in open(all_path, encoding="utf-8") if l.strip()]
by_base = {}
for f in files:
    by_base.setdefault(os.path.basename(f), f)

wanted = [l.strip() for l in open(sel_path, encoding="utf-8") if l.strip()]
picked, missing = [], []
for name in wanted:
    ver = versions.get(name)
    cand = []
    if ver:
        cand.append(f"{name}-{ver}.apk")
    cand.append(f"{name}.apk")
    hit = next((by_base[c] for c in cand if c in by_base), None)
    if hit is None:
        # 兜底：同名前缀且后面紧跟版本分隔符
        pref = name + "-"
        for base, path in by_base.items():
            if base.startswith(pref):
                hit = path
                break
    if hit:
        picked.append(hit)
    else:
        missing.append(name)

open(out_path, "w", encoding="utf-8").write("\n".join(picked) + ("\n" if picked else ""))
open(miss_path, "w", encoding="utf-8").write("\n".join(missing) + ("\n" if missing else ""))
print(f"匹配到 {len(picked)} 个文件，缺 {len(missing)} 个")
PY

if [ -s "$TMP/missing.txt" ]; then
  echo "::warning::这些包没有找到 .apk：$(tr '\n' ' ' < "$TMP/missing.txt")"
fi

# 4) 复制包文件
while read -r f; do
    [ -n "$f" ] || continue
    cp "$f" "$OUT/"
done <"$TMP/copy.txt"

GOT_FILES=$(ls "$OUT"/*.apk 2>/dev/null | wc -l)
[ "$GOT_FILES" -gt 0 ] || { echo "一个包都没复制出来" >&2; exit 1; }

# 5) 重建索引并签名（必须用固件内置的那把私钥，否则设备上 UNTRUSTED）
SIGN=()
[ -n "$KEY" ] && SIGN=(--sign-key "$KEY")
( cd "$OUT" && "$APK" mkndx -o packages.adb --allow-untrusted "${SIGN[@]}" ./*.apk >/dev/null )

# 6) 生成 index.json（站点页面与工具读它）
"$APK" adbdump "$OUT/packages.adb" >"$TMP/final.txt" 2>/dev/null || true
python3 - "$TMP/final.txt" "$OUT/index.json" <<'PY'
import json
import re
import sys

src, dst = sys.argv[1], sys.argv[2]
names, cur = {}, None
arch = "aarch64_cortex-a53"
for line in open(src, encoding="utf-8", errors="replace"):
    line = line.rstrip("\n")
    m = re.match(r"^  - name: (.+)$", line)
    if m:
        cur = m.group(1)
        continue
    if cur is None:
        continue
    m = re.match(r"^    version: (.+)$", line)
    if m:
        names[cur] = m.group(1)
        continue
    m = re.match(r"^    arch: (.+)$", line)
    if m and arch == "aarch64_cortex-a53":
        arch = m.group(1)

with open(dst, "w", encoding="utf-8") as fh:
    json.dump({"version": 2, "architecture": arch, "packages": names},
              fh, ensure_ascii=False, indent=2, sort_keys=True)
    fh.write("\n")
print(f"index.json：{len(names)} 个包，arch={arch}")
PY

# 7) 自检：索引条数 == 复制进来的包数
GOT=$("$APK" adbdump "$OUT/packages.adb" | grep -c '^  - name: ')
echo "索引条目：$GOT"
[ "$GOT" = "$GOT_FILES" ] || { echo "索引条目 $GOT ≠ 包数 $GOT_FILES" >&2; exit 1; }

KMOD=$(ls "$OUT"/*.apk | grep -c '/kmod-' || true)
echo "OK：$OUT 共 $GOT 个包（kmod $KMOD / 其他 $((GOT - KMOD))），$(du -sh "$OUT" | cut -f1)"
