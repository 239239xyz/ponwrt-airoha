#!/usr/bin/env bash
# 取不在 ponwrt feeds 里的第三方 LuCI 插件，放进 openwrt/package/ 一起编译。
#
# 用法（在 openwrt 源码根目录执行）：
#   bash /path/to/ponwrt-airoha/scripts/fetch-extras.sh
#
# 每个插件都可单独用环境变量覆盖来源和版本：
#   DEVICE_GATEWAY_REPO / DEVICE_GATEWAY_REF
#   PARENTCONTROL_REPO  / PARENTCONTROL_REF
# REF 留空则取默认分支最新提交。
#
# 只拷贝构建需要的 Makefile、htdocs、root、luasrc、ucode、po，跳过截图和 README。
set -euo pipefail

[ -f rules.mk ] || { echo "请在 openwrt 源码根目录执行" >&2; exit 1; }

fetch_package() {
	local name="$1" repo="$2" ref="$3"
	local dest="package/$name"
	local tmp
	tmp=$(mktemp -d)

	git init -q "$tmp"
	git -C "$tmp" remote add origin "https://github.com/$repo.git"

	if [ -n "$ref" ] && git -C "$tmp" fetch -q --depth 1 origin "$ref" 2>/dev/null; then
		echo "==> $name 使用固定提交 $ref"
	elif git -C "$tmp" fetch -q --depth 1 origin HEAD 2>/dev/null; then
		[ -n "$ref" ] && echo "::warning::$name 取不到 $ref，改用默认分支最新提交"
	else
		echo "::error::$repo 拉取失败" >&2
		return 1
	fi
	git -C "$tmp" checkout -q FETCH_HEAD

	[ -f "$tmp/Makefile" ] || { echo "::error::$repo 里没有 Makefile，仓库结构可能变了" >&2; return 1; }

	rm -rf "$dest"
	mkdir -p "$dest"
	for item in Makefile htdocs root luasrc ucode po src; do
		[ -e "$tmp/$item" ] && cp -a "$tmp/$item" "$dest/"
	done
	echo "==> $name -> $dest（$(git -C "$tmp" rev-parse --short HEAD)）"
	rm -rf "$tmp"
}

fetch_package luci-app-device-gateway \
	"${DEVICE_GATEWAY_REPO:-huladabang/luci-app-device-gateway}" \
	"${DEVICE_GATEWAY_REF:-}"

fetch_package luci-app-parentcontrol \
	"${PARENTCONTROL_REPO:-AresDown/luci-app-parentcontrol}" \
	"${PARENTCONTROL_REF:-}"

echo "==> package/ 下的第三方包："
for d in package/luci-app-*; do
	[ -d "$d" ] && echo "    $d"
done
