# rararulab/rustfs

[rustfs/rustfs](https://github.com/rustfs/rustfs) 的自维护版本：**上游正式版 + `patches/` 里的补丁**，只构建 linux/arm64。
这个分支（`rara`）不放上游源码，构建时现取，所以没有合并冲突要处理。

镜像：`ghcr.io/rararulab/rustfs:<上游版本>-rara.<补丁和构建配置的指纹>`

## 现有补丁

| 补丁 | 解决什么 | 什么时候能删 |
|---|---|---|
| `0001-oidc-state-cookie.patch` | 1.1.0 的 OIDC 登录必然报 `AccessDenied`（[#10808](https://github.com/rustfs/rustfs/issues/10808)），取自上游 [#10670](https://github.com/rustfs/rustfs/pull/10670) | 上游发布的版本包含它之后 |

## 怎么跟进上游

`.github/workflows/follow.yml` 每 6 小时检查一次上游最新的正式版（不含预览版）：

1. 有新版本就取它的源码，打补丁。上游已收录的补丁自动跳过。
2. 构建，跑 `scripts/smoke.sh`（启动、控制台、S3 读写、登录 cookie），通过才发布镜像。
3. 成功会开 issue「可以部署：…」；失败会开「跟进上游失败：…」，线上版本不受影响。

**不会自动部署。** 部署在 `infra` 仓库改镜像版本。升级前看上游更新说明里有没有数据格式变化，有的话先备份，因为可能退不回来。

## 加一个补丁

1. 取上游对应版本的源码，改好并提交，`git format-patch -1` 生成文件，放进 `patches/`，编号递增。
   已有上游提交的，直接 `git format-patch -1 <上游提交>`，保留第一行的提交号，收录后才能自动识别。
2. 本地验证能打上：`scripts/apply.sh <源码目录> <上游标签>`。
3. 在上表加一行，提交到 `rara`，会自动构建。

手动构建指定版本：`gh workflow run follow.yml -R rararulab/rustfs --ref rara -f version=1.1.0`

代码沿用上游的 Apache-2.0 许可。
