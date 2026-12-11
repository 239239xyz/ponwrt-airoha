#!/usr/bin/env bash
# 检查上游仓库 + 第三方插件仓库的最新提交，决定这次要不要编译发布。
#
# 输出（写入 $GITHUB_OUTPUT）：
#   changed         true / false
#   tag             发布标签，形如 ponwrt-1a2b3c4d
#   targets_json    ["an7581","an7583"]
#   ponwrt_sha / drivers_sha / userspace_sha
#
# 判定规则：
#   - 标签已存在 → 上游没变，跳过（除非 FORCE=true）
#   - 标签不存在 → 有更新，编译并发布
#
# 标签 = sha256(三个上游提交 + 所有第三方插件的默认分支最新提交) 取前 8 位。
# 也就是说：**任何第三方插件更新也会触发重新构建**（跟最新版走）。
set -euo pipefail

PONWRT_REPO="${PONWRT_REPO:-pbs05/ponwrt}"
PONWRT_REF="${PONWRT_REF:-master}"
DRIVERS_REPO="${DRIVERS_REPO:-pbs05/openwrt-pon-drivers}"
DRIVERS_REF="${DRIVERS_REF:-main}"
USERSPACE_REPO="${USERSPACE_REPO:-pbs05/openwrt-pon-userspace}"
USERSPACE_REF="${USERSPACE_REF:-main}"

# 第三方插件仓库（默认分支最新提交参与标签计算）
# 只有 INCLUDE_PLUGINS=true 时才纳入（kmod 源用；固件构建不包含这些插件，不该被它们触发）
PLUGIN_REPOS="${PLUGIN_REPOS:-vad-b/luci-app-tailscale-ng sbwml/luci-app-mosdns muink/openwrt-natmapt muink/luci-app-natmapt huladabang/luci-theme-maofan}"
INCLUDE_PLUGINS="${INCLUDE_PLUGINS:-false}"

: "${GH_TOKEN:?缺少 GH_TOKEN}"
: "${GITHUB_REPOSITORY:?缺少 GITHUB_REPOSITORY}"
: "${GITHUB_OUTPUT:?缺少 GITHUB_OUTPUT}"

emit() { printf '%s=%s\n' "$1" "$2" >>"$GITHUB_OUTPUT"; }

# 取某个仓库某个分支的最新提交哈希，失败重试三次
commit_sha() {
  local repo="$1" ref="$2" sha=""
  for attempt in 1 2 3; do
    if sha=$(gh api "repos/$repo/commits/$ref" --jq .sha 2>/dev/null) && [ -n "$sha" ]; then
      printf '%s' "$sha"
      return 0
    fi
    echo "获取 $repo@$ref 失败（第 $attempt 次），稍后重试" >&2
    sleep $((attempt * 5))
  done
  echo "无法获取 $repo@$ref 的最新提交" >&2
  return 1
}

# 取某个仓库默认分支的最新提交（第三方插件用）
commit_sha_head() {
  local repo="$1" sha=""
  for attempt in 1 2 3; do
    if sha=$(gh api "repos/$repo/commits?per_page=1" --jq '.[0].sha' 2>/dev/null) && [ -n "$sha" ]; then
      printf '%s' "$sha"
      return 0
    fi
    echo "获取 $repo 默认分支失败（第 $attempt 次），稍后重试" >&2
    sleep $((attempt * 5))
  done
  echo "无法获取 $repo 的最新提交" >&2
  return 1
}

ponwrt_sha=$(commit_sha "$PONWRT_REPO" "$PONWRT_REF")
drivers_sha=$(commit_sha "$DRIVERS_REPO" "$DRIVERS_REF")
userspace_sha=$(commit_sha "$USERSPACE_REPO" "$USERSPACE_REF")

# 第三方插件：任何一个更新都会改变标签，从而触发重新构建
plugin_lines=""
plugin_table=""
if [ "$INCLUDE_PLUGINS" = "true" ]; then
  for repo in $PLUGIN_REPOS; do
    sha=$(commit_sha_head "$repo")
    plugin_lines="${plugin_lines}${sha}"$'\n'
    plugin_table="${plugin_table}| ${repo} | \`${sha:0:8}\` |"$'\n'
    echo "第三方 $repo -> ${sha:0:8}"
  done
else
  plugin_table="（本次不参与标签计算）"$'\n'
fi

# 三个上游 + 全部第三方插件的提交哈希决定版本标签
tag="ponwrt-$({
  printf '%s\n' "$ponwrt_sha" "$drivers_sha" "$userspace_sha"
  printf '%s' "$plugin_lines"
} | sha256sum | cut -c1-8)"

# 目标平台校验，避免手动触发时写错名字导致后面白跑一场
raw_targets="${TARGETS:-an7581}"
targets_json=""
for target in ${raw_targets//,/ }; do
  case "$target" in
    an7581|an7583) ;;
    *) echo "不支持的目标平台：$target（只能是 an7581 或 an7583）" >&2; exit 1 ;;
  esac
  targets_json="${targets_json:+$targets_json,}\"$target\""
done
targets_json="[$targets_json]"

changed=true
if ! tags=$(gh api "repos/$GITHUB_REPOSITORY/git/matching-refs/tags/ponwrt-" \
  --jq '.[].ref' 2>/dev/null); then
  echo "查询已有标签失败，无法判断是否重复构建" >&2
  exit 1
fi
if printf '%s\n' "$tags" | grep -qx "refs/tags/$tag"; then
  changed=false
fi
if [ "${FORCE:-false}" = "true" ]; then
  changed=true
fi

emit changed "$changed"
emit tag "$tag"
emit targets_json "$targets_json"
emit ponwrt_sha "$ponwrt_sha"
emit drivers_sha "$drivers_sha"
emit userspace_sha "$userspace_sha"

summary=$(cat <<EOF
### 上游检查

| 上游 | 分支 | 提交 |
| --- | --- | --- |
| $PONWRT_REPO | $PONWRT_REF | \`${ponwrt_sha:0:8}\` |
| $DRIVERS_REPO | $DRIVERS_REF | \`${drivers_sha:0:8}\` |
| $USERSPACE_REPO | $USERSPACE_REF | \`${userspace_sha:0:8}\` |

### 第三方插件（跟随最新）

| 仓库 | 提交 |
| --- | --- |
${plugin_table}
- 目标平台：\`$targets_json\`
- 发布标签：\`$tag\`
- 结论：$([ "$changed" = true ] && echo '有更新，开始编译' || echo '上游未变更，跳过编译')
EOF
)
echo "$summary"
[ -n "${GITHUB_STEP_SUMMARY:-}" ] && echo "$summary" >>"$GITHUB_STEP_SUMMARY"
exit 0
