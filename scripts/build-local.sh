#!/usr/bin/env bash
# 本地复现云端构建（Ubuntu 22.04/24.04 或 WSL，至少 20 GB 空闲磁盘、8 GB 内存）。
#
#   ./scripts/build-local.sh an7581              # 源码放在 ./ponwrt
#   ./scripts/build-local.sh an7583 ./work/ponwrt
#
# 首次会克隆上游源码（约 300 MB），之后复用同一份目录。
set -euo pipefail

TARGET="${1:-}"
SRC="${2:-./ponwrt}"

case "$TARGET" in
  an7581|an7583) ;;
  *) echo "用法: $0 <an7581|an7583> [源码目录]" >&2; exit 1 ;;
esac

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

if [ ! -d "$SRC/.git" ]; then
  echo "==> 克隆 pbs05/ponwrt 到 $SRC"
  git clone --filter=blob:none https://github.com/pbs05/ponwrt.git "$SRC"
fi

cd "$SRC"
echo "==> 当前上游提交：$(git log -1 --format='%h %ci %s')"

echo "==> 更新 feeds"
./scripts/feeds update -a
./scripts/feeds install -a

echo "==> 生成 .config"
bash "$REPO_ROOT/scripts/configure.sh" "$TARGET"

echo "==> 开始编译（首次约 2-4 小时）"
make -j"$(nproc)"

echo
echo "==> 固件目录：$SRC/bin/targets/airoha/$TARGET"
ls -lh "bin/targets/airoha/$TARGET"
