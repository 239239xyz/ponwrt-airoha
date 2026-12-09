#!/usr/bin/env python3
"""算 kmod 白名单的依赖闭包。

用法：kmod-closure.py <kmods.list> <adb-dump 文本>
输出：批处理友好的包名列表（每行一个），警告写到 stderr。

输入文本是 `apk adbdump packages.adb` 的输出。依赖里指向「索引里没有的包」
（kernel、libc、busybox…）会被忽略——它们由设备上已装的包满足。
"""
import re
import sys


# 由固件提供、不允许出现在源里的包
DENY = {
    "kernel", "libc", "base-files", "libgcc1", "libpthread", "librt",
    "libatomic1", "libxtables12", "procd", "procd-ujail", "ubus", "ubox",
    "mtd", "nand-utils", "ubi-utils", "fstools", "block-mount", "dropbear",
    "fwtool", "fitblk", "uboot-envtools", "autocore", "luci-base",
    "luci-mod-admin-full", "luci-theme-argon",
}


def parse(dump):
    names, deps, provides = set(), {}, {}
    cur, section = None, None
    for line in dump:
        line = line.rstrip("\n")
        m = re.match(r"^  - name: (.+)$", line)
        if m:
            cur = m.group(1)
            names.add(cur)
            deps.setdefault(cur, [])
            section = None
            continue
        if cur is None:
            continue
        if re.match(r"^    depends: #", line):
            section = "depends"
            continue
        if re.match(r"^    provides: #", line):
            section = "provides"
            continue
        if re.match(r"^    [a-z-]+:", line):
            section = None
            continue
        m = re.match(r"^      - (.+)$", line)
        if not m:
            continue
        if section == "depends":
            deps[cur].append(re.split(r"[ =<>~]", m.group(1))[0])
        elif section == "provides":
            provides[m.group(1)] = cur
    return names, deps, provides


def main():
    listfile, dumpfile = sys.argv[1], sys.argv[2]
    names, deps, provides = parse(open(dumpfile, encoding="utf-8", errors="replace"))

    seeds = []
    for line in open(listfile, encoding="utf-8"):
        line = line.split("#", 1)[0].strip()
        if line:
            seeds.append(line)
    if not seeds:
        sys.exit("kmods.list 是空的")

    seen, stack, missing = set(), list(seeds), []
    while stack:
        n = stack.pop()
        n = provides.get(n, n)          # 允许白名单写 Provides 名
        if n in DENY:
            continue
        if n not in names:
            if n not in missing:
                missing.append(n)
            continue
        if n in seen:
            continue
        seen.add(n)
        for d in deps.get(n, []):
            # 跟随所有依赖，但系统包（kernel/libc/base-files…）由固件提供，
            # 绝不能进索引，否则 apk upgrade 会把系统换掉
            real = provides.get(d, d)
            if real in names and real not in DENY and real not in seen:
                stack.append(real)

    for n in sorted(seen):
        print(n)
    for n in missing:
        print(f"kmod-closure: {n} 不在索引里，已跳过", file=sys.stderr)


if __name__ == "__main__":
    main()
