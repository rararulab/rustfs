#!/usr/bin/env bash
# 把上游某个版本合并进当前分支。用法：follow.sh <版本，如 1.2.0>
#
# upstream 分支只放原封不动的上游源码快照，每个版本一个提交；
# 我们的分支从它合并，所以 git 能分清哪些是上游改的、哪些是我们改的。
# 有冲突就中止并以 1 退出，当前分支不变。
set -euo pipefail
version=$1
ref=${UPSTREAM_REF:-refs/tags/$version}   # 测试时可以指定别的提交
repo=${UPSTREAM_REPO:-https://github.com/rustfs/rustfs.git}
cd "$(git rev-parse --show-toplevel)"
export GIT_AUTHOR_NAME=rararulab GIT_AUTHOR_EMAIL=noreply@github.com
export GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL

git fetch --quiet --depth 1 --no-tags "$repo" "$ref"
source=$(git rev-parse FETCH_HEAD^{commit})

# 用临时索引直接拼出目录树，不动工作区
GIT_INDEX_FILE=$(mktemp -u); export GIT_INDEX_FILE
git read-tree --empty
git read-tree --prefix=vendor/rustfs/ "$source^{tree}"
printf '%s\n' "$version" | git hash-object -w --stdin |
  xargs -I{} git update-index --add --cacheinfo 100644,{},vendor/VERSION
tree=$(git write-tree)
rm -f "$GIT_INDEX_FILE"; unset GIT_INDEX_FILE

parent=$(git rev-parse --verify --quiet refs/heads/upstream || git rev-parse --verify --quiet refs/remotes/origin/upstream || true)
commit=$(git commit-tree "$tree" ${parent:+-p "$parent"} -m "upstream: rustfs $version" -m "rustfs/rustfs@$source")
git update-ref refs/heads/upstream "$commit"

unrelated=(); [ -n "$parent" ] || unrelated=(--allow-unrelated-histories)
if ! git merge --quiet --no-edit ${unrelated[@]+"${unrelated[@]}"} -m "merge: rustfs $version" upstream; then
  echo "合并 rustfs $version 有冲突："
  git diff --name-only --diff-filter=U
  git merge --abort
  exit 1
fi
echo "已合并 rustfs $version"
