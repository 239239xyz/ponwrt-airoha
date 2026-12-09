#!/bin/bash
# 在 OpenWrt / ImmortalWrt / 派生源码根目录执行：scripts/fix-vermagic.sh [board]
#
# 作用：把「vermagic 由 .config 里选了哪些包决定」改成
#       「vermagic 只由 内核源码 hash + 该 target 与 generic 补丁内容决定」。
# 这样固件工作流和 kmod 工作流可以用两份不同的 .config，编出来的 kmod 依然能互装。
#
# 用法：fix-vermagic.sh            # board 从 .config 的 CONFIG_TARGET_BOARD 读
#       fix-vermagic.sh airoha     # 或显式指定
set -euo pipefail

BOARD=${1:-$(sed -n 's/^CONFIG_TARGET_BOARD="\(.*\)"$/\1/p' .config | head -1)}
[ -d "target/linux/$BOARD" ] || { echo "找不到 target/linux/$BOARD（先 make menuconfig 生成 .config，或传参）" >&2; exit 1; }

# 1. 内核版本：如 6.12 -> 6.12.60
pv=$(sed -n 's/^KERNEL_PATCHVER:=//p' "target/linux/$BOARD/Makefile")
[ -n "$pv" ] || { echo "读不到 KERNEL_PATCHVER" >&2; exit 1; }
patchver=$(sed -n "s/^LINUX_VERSION-$pv = \.//p" "target/linux/generic/kernel-$pv")
kv="$pv.$patchver"

# 2. 内核源码 tarball 的 hash（上游改了内核版本就换一个）
khash=$(sed -n "s/^LINUX_KERNEL_HASH-$pv\.[0-9]* = //p" "target/linux/generic/kernel-$pv" | head -1)
[ -n "$khash" ] || { echo "读不到 LINUX_KERNEL_HASH-$pv" >&2; exit 1; }

# 3. 补丁内容 hash：自己的 target 目录 + generic 目录全部文件
thash=$(find "target/linux/$BOARD" target/linux/generic -type f -print0 \
        | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum | cut -d' ' -f1)

# 4. 指纹 = md5(khash thash)，写进源码根目录的 .vermagic
printf '%s %s\n' "$khash" "$thash" | md5sum | cut -d' ' -f1 >.vermagic
echo "kernel $kv vermagic $(cat .vermagic)"

# 5. 让内核配置阶段用这个文件，而不是每次按 .config.set 重算
python3 - <<'PY'
import re, sys
p = "include/kernel-defaults.mk"
s = open(p).read()
pat = r"^\t.*grep '=\[ym\]' \$\(LINUX_DIR\)/\.config\.set.*> \$\(LINUX_DIR\)/\.vermagic$"
s2, n = re.subn(pat, "\tcp $(TOPDIR)/.vermagic $(LINUX_DIR)/.vermagic", s, flags=re.M)
if n != 1:
    sys.exit(f"打补丁失败：命中 {n} 处，上游 kernel-defaults.mk 结构变了，需要手工改")
open(p, "w").write(s2)
print("已替换 kernel-defaults.mk 的 .vermagic 生成规则")
PY

grep -q 'cp $(TOPDIR)/.vermagic $(LINUX_DIR)/.vermagic' include/kernel-defaults.mk \
  || { echo "自检失败：补丁没生效" >&2; exit 1; }

# 6. 告诉调用方：编译产物应当长这样（build 步骤之后请自行校验）
name="${kv}~$(cat .vermagic)-r1"
echo "产物目录名/内核包版本应为：$name"
echo "  ls bin/targets/*/*/packages/*-$name.apk"
echo "  kmod 的 depends 应为：kernel (=$name)"
