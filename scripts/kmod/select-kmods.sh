#!/bin/bash
# select-kmods.sh <packages目录> <输出目录> <kmods.list> [签名私钥]
#
# 从构建产物的 packages 目录里只挑白名单里的 kmod（自动补齐依赖闭包），
# 在输出目录重建索引（可选签名），供 GitHub Pages 发布。
#
# CI 里通常这样调（apk 用构建树的那个，签名用固件同一把私钥）：
#   APK=staging_dir/host/bin/apk \
#   scripts/select-kmods.sh bin/targets/airoha/an7581/packages out \
#                           kmods.list private-key.pem
set -euo pipefail

PKGDIR=${1:?用法: select-kmods.sh <packages目录> <输出目录> <kmods.list> [私钥]}
OUT=${2:?}
LIST=${3:?}
KEY=${4:-}
APK=${APK:-apk}

[ -s "$PKGDIR/packages.adb" ] || { echo "缺少 $PKGDIR/packages.adb" >&2; exit 1; }
[ -s "$LIST" ] || { echo "缺少 $LIST" >&2; exit 1; }

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
rm -rf "$OUT" && mkdir -p "$OUT"

# 所有相对路径先转绝对：后面会 cd 到输出目录，相对路径会失效
abspath() { case "$1" in /*) printf '%s' "$1" ;; *) printf '%s/%s' "$(cd "$(dirname "$1")" && pwd)" "$(basename "$1")" ;; esac; }
PKGDIR=$(abspath "$PKGDIR")
LIST=$(abspath "$LIST")
[ -n "$KEY" ] && KEY=$(abspath "$KEY")
APK=$(abspath "$(command -v "$APK" || printf '%s' "$APK")")

# 1) 一次 adbdump 读出全部包的依赖关系
"$APK" adbdump "$PKGDIR/packages.adb" >"$TMP/index.txt" 2>/dev/null \
  || { echo "adbump 失败：$PKGDIR/packages.adb 解析不了" >&2; exit 1; }

# 2) 依赖闭包（白名单 → 实际要发的包集合）
HERE=$(cd "$(dirname "$0")" && pwd)
python3 "$HERE/kmod-closure.py" "$LIST" "$TMP/index.txt" >"$TMP/selected.txt"
COUNT=$(wc -l <"$TMP/selected.txt")
[ "$COUNT" -gt 0 ] || { echo "白名单解析后一个包都没有" >&2; exit 1; }
echo "白名单 + 依赖闭包：$COUNT 个包"

# 3) 复制包文件
while read -r p; do
    [ -n "$p" ] || continue
    f=$(ls "$PKGDIR/${p}-"*.apk 2>/dev/null | head -1)
    [ -n "$f" ] || { echo "找不到 $p 对应的 .apk" >&2; exit 1; }
    cp "$f" "$OUT/"
done <"$TMP/selected.txt"

# 4) 重建索引。签名必须用固件内置的那把私钥，否则设备上 UNTRUSTED
SIGN=()
[ -n "$KEY" ] && SIGN=(--sign-key "$KEY")
( cd "$OUT" && "$APK" mkndx -o packages.adb --allow-untrusted "${SIGN[@]}" ./*.apk >/dev/null )

# 5) 自检：索引条数 == 复制进来的包数
GOT=$("$APK" adbdump "$OUT/packages.adb" | grep -c '^  - name: ')
echo "索引条目：$GOT"
[ "$GOT" = "$COUNT" ] || { echo "索引条目 $GOT ≠ 包数 $COUNT" >&2; exit 1; }
echo "OK：$OUT 共 $GOT 个包，$(du -sh "$OUT" | cut -f1)"
