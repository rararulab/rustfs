#!/usr/bin/env bash
# 把 patches/ 里的补丁打到上游源码上。用法：apply.sh <上游源码目录> <上游标签>
# 上游已经收录的补丁会跳过；既没收录又打不上的，报错退出，需要人来改补丁。
set -euo pipefail
src=$1 tag=$2
here=$(cd "$(dirname "$0")/.." && pwd)
summary=${GITHUB_STEP_SUMMARY:-/dev/stdout}
shopt -s nullglob

# 补丁第一行是 "From <上游提交>"；该提交已在标签的历史里，就是已收录
included() {
  local sha status
  sha=$(sed -n '1s/^From \([0-9a-f]\{40\}\) .*/\1/p' "$1")
  [ -n "$sha" ] || return 1
  status=$(gh api "repos/rustfs/rustfs/compare/$sha...$tag" --jq .status 2>/dev/null) || return 1
  [ "$status" = ahead ] || [ "$status" = identical ]
}

cd "$src"
for p in "$here"/patches/*.patch; do
  name=$(basename "$p")
  if included "$p" || git apply --reverse --check "$p" 2>/dev/null; then
    echo "- $name：上游 $tag 已收录，跳过（可以从 patches/ 删掉）" >>"$summary"
  elif git -c user.name=rararulab -c user.email=noreply@github.com am --quiet "$p"; then
    echo "- $name：已应用到 $tag" >>"$summary"
  else
    git am --abort || true
    echo "::error::$name 打不到上游 $tag 上，需要更新这个补丁"
    exit 1
  fi
done
