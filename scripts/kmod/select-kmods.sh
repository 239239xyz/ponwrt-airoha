#!/bin/bash
# select-kmods.sh <packages目录> <输出目录> <白名单> [签名私钥]
#
# 从构建产物里挑出白名单包（自动补依赖闭包），重建签名索引，并生成 index.json。
#
# CI 里通常这样调（apk 用构建树的那个，签名用固件同一把私钥）：
#   APK=staging_dir/host/bin/apk \
#   scripts/kmod/select-kmods.sh bin/targets/airoha/an7581/packages out \
#                           kmods.list private-key.pem
set -euo pipefail

PKGDIR=${1:?用法: select-kmods.sh <packages目录> <输出目录> <白名单> [私钥]}
OUT=${2:?}
LIST=${3:?}
KEY=${4:-}
APK=${APK:-apk}

[ -d "$PKGDIR" ] || { echo "找不到目录 $PKGDIR" >&2; exit 1; }
[ -s "$LIST" ] || { echo "缺少白名单 $LIST" >&2; exit 1; }

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# 相对路径先转绝对：后面会 cd 到输出目录，相对路径会失效
abspath() { case "$1" in /*) printf '%s' "$1" ;; *) printf '%s/%s' "$(cd "$(dirname "$1")" && pwd)" "$(basename "$1")" ;; esac; }
PKGDIR=$(abspath "$PKGDIR")
LIST=$(abspath "$LIST")
[ -n "$KEY" ] && KEY=$(abspath "$KEY")
APK=$(abspath "$(command -v "$APK" || printf '%s' "$APK")")

rm -rf "$OUT" && mkdir -p "$OUT"

# 1) 用实际存在的 .apk 文件建一份索引。
#    不用构建产物里那份 packages.adb：它可能因为构建顺序/被覆盖而与文件不同步，
#    以文件为准最可靠（漏掉一个文件比多一个包严重得多）。
shopt -s nullglob
APKS=("$PKGDIR"/*.apk)
shopt -u nullglob
[ "${#APKS[@]}" -gt 0 ] || { echo "$PKGDIR 里没有 .apk" >&2; exit 1; }
"$APK" mkndx -o "$TMP/scan.adb" --allow-untrusted "${APKS[@]}" >/dev/null 2>&1 \
  || { echo "扫描 $PKGDIR 失败" >&2; exit 1; }
"$APK" adbdump "$TMP/scan.adb" >"$TMP/index.txt" 2>/dev/null

# 2) 依赖闭包（白名单 → 实际要发的包集合）
HERE=$(cd "$(dirname "$0")" && pwd)
python3 "$HERE/kmod-closure.py" "$LIST" "$TMP/index.txt" >"$TMP/selected.txt"
COUNT=$(wc -l <"$TMP/selected.txt")
[ "$COUNT" -gt 0 ] || { echo "白名单解析后一个包都没有" >&2; exit 1; }
echo "白名单 + 依赖闭包：$COUNT 个包（源目录共 ${#APKS[@]} 个 apk）"

# 3) 复制包文件
while read -r p; do
    [ -n "$p" ] || continue
    f=$(ls "$PKGDIR/${p}-"*.apk 2>/dev/null | head -1)
    [ -n "$f" ] || { echo "找不到 $p 对应的 .apk" >&2; exit 1; }
    cp "$f" "$OUT/"
done <"$TMP/selected.txt"

# 4) 重建索引并签名（签名必须用固件内置的那把私钥，否则设备上 UNTRUSTED）
SIGN=()
[ -n "$KEY" ] && SIGN=(--sign-key "$KEY")
( cd "$OUT" && "$APK" mkndx -o packages.adb --allow-untrusted "${SIGN[@]}" ./*.apk >/dev/null )

# 5) 生成 index.json（站点页面与工具读它）
"$APK" adbdump "$OUT/packages.adb" >"$TMP/final.txt" 2>/dev/null || true
python3 - "$TMP/final.txt" "$OUT/index.json" <<'PY'
import json, re, sys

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

# 6) 自检：索引条数 == 复制进来的包数
GOT=$("$APK" adbdump "$OUT/packages.adb" | grep -c '^  - name: ')
echo "索引条目：$GOT"
[ "$GOT" = "$COUNT" ] || { echo "索引条目 $GOT ≠ 包数 $COUNT" >&2; exit 1; }
echo "OK：$OUT 共 $GOT 个包，$(du -sh "$OUT" | cut -f1)"
