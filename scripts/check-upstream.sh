#!/usr/bin/env bash
# 检查三个上游仓库的最新提交，决定这次要不要编译发布。
#
# 输出（写入 $GITHUB_OUTPUT）：
#   changed         true / false
#   tag             发布标签，形如 ponwrt-1a2b3c4d（由三个上游提交哈希生成）
#   targets_json    ["an7581","an7583"]
#   ponwrt_sha / drivers_sha / userspace_sha
#
# 判定规则：
#   - 标签已存在 → 上游没变，跳过（除非 FORCE=true）
#   - 标签不存在 → 有更新，编译并发布
set -euo pipefail

PONWRT_REPO="${PONWRT_REPO:-pbs05/ponwrt}"
PONWRT_REF="${PONWRT_REF:-master}"
DRIVERS_REPO="${DRIVERS_REPO:-pbs05/openwrt-pon-drivers}"
DRIVERS_REF="${DRIVERS_REF:-main}"
USERSPACE_REPO="${USERSPACE_REPO:-pbs05/openwrt-pon-userspace}"
USERSPACE_REF="${USERSPACE_REF:-main}"
AIROHA_FEED_REPO="${AIROHA_FEED_REPO:-naoki66/luci-app-airoha}"
AIROHA_FEED_REF="${AIROHA_FEED_REF:-main}"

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

ponwrt_sha=$(commit_sha "$PONWRT_REPO" "$PONWRT_REF")
drivers_sha=$(commit_sha "$DRIVERS_REPO" "$DRIVERS_REF")
userspace_sha=$(commit_sha "$USERSPACE_REPO" "$USERSPACE_REF")
airoha_sha=$(commit_sha "$AIROHA_FEED_REPO" "$AIROHA_FEED_REF")

# 第三方插件的固定提交也计入标签：改了 DEVICE_GATEWAY_REF 就会触发一次新构建
extra_refs="${DEVICE_GATEWAY_REF:-} ${PARENTCONTROL_REF:-} ${NETWIZARD_REF:-} ${TAILSCALE_NG_REF:-}"
tag="ponwrt-$(printf '%s\n%s\n%s\n%s\n%s\n' "$ponwrt_sha" "$drivers_sha" "$userspace_sha" \
  "$airoha_sha" "$extra_refs" | sha256sum | cut -c1-8)"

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
emit airoha_sha "$airoha_sha"

summary=$(cat <<EOF
### 上游检查

| 上游 | 分支 | 提交 |
| --- | --- | --- |
| $PONWRT_REPO | $PONWRT_REF | \`${ponwrt_sha:0:8}\` |
| $DRIVERS_REPO | $DRIVERS_REF | \`${drivers_sha:0:8}\` |
| $USERSPACE_REPO | $USERSPACE_REF | \`${userspace_sha:0:8}\` |
| $AIROHA_FEED_REPO | $AIROHA_FEED_REF | \`${airoha_sha:0:8}\` |

- 目标平台：\`$targets_json\`
- 发布标签：\`$tag\`
- 结论：$([ "$changed" = true ] && echo '有更新，开始编译' || echo '上游未变更，跳过编译')
EOF
)
echo "$summary"
[ -n "${GITHUB_STEP_SUMMARY:-}" ] && echo "$summary" >>"$GITHUB_STEP_SUMMARY"
exit 0
