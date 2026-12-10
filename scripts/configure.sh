#!/usr/bin/env bash
# 生成 .config：上游 configs/<平台>.config → configs/release.config
#                → configs/devices/<平台>.config（设备范围）→ configs/custom.config（自定义）
# 必须在 PonWrt 源码根目录（含 scripts/kconfig.pl 的那一层）执行。
#
#   cd ponwrt && bash /path/to/ponwrt-airoha/scripts/configure.sh an7581
#
# 注意：上游 kconfig.pl 的 "+" 只接受两个文件，多个文件要两两合并，所以下面用循环。
set -euo pipefail

TARGET="${1:-}"
case "$TARGET" in
  an7581|an7583) ;;
  *) echo "用法: $0 <an7581|an7583>" >&2; exit 1 ;;
esac

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

[ -f scripts/kconfig.pl ] || { echo "当前目录不是 PonWrt 源码根目录（找不到 scripts/kconfig.pl）" >&2; exit 1; }
[ -f "configs/$TARGET.config" ] || { echo "找不到 configs/$TARGET.config" >&2; exit 1; }

files=("configs/$TARGET.config" "configs/release.config")

# 设备范围：只编 configs/devices/<平台>.config 里列出的机型；没有该文件就沿用上游默认
devices="$REPO_ROOT/configs/devices/$TARGET.config"
if [ -f "$devices" ]; then
  files+=("$devices")
fi

# 自定义覆盖：有有效配置行才合并
# SKIP_CUSTOM=1 时跳过（kmod 软件源构建只关心包，不需要固件的 ONU/主题等覆盖层）
custom="$REPO_ROOT/configs/custom.config"
if [ -z "${SKIP_CUSTOM:-}" ] && [ -s "$custom" ] && grep -qvE '^[[:space:]]*(#|$)' "$custom"; then
  files+=("$custom")
  echo "已合并自定义配置：$custom"
fi

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

acc="${files[0]}"
i=0
for f in "${files[@]:1}"; do
  i=$((i + 1))
  out="$tmpdir/merge.$i"
  ./scripts/kconfig.pl + "$acc" "$f" >"$out" || { echo "合并配置失败：$f" >&2; exit 1; }
  acc="$out"
done

if [ "$i" -eq 0 ]; then
  ./scripts/kconfig.pl + "$acc" "$acc" >.config
else
  cp "$acc" .config
fi

make defconfig >/dev/null

echo "已生成 .config（平台 $TARGET）"
echo "启用的设备："
grep -E '^CONFIG_TARGET_DEVICE_[^=]*=y$' .config | sed 's/^CONFIG_TARGET_DEVICE_//; s/=y$//; s/^/  /' || true
