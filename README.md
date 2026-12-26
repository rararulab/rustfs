# rararulab/rustfs

我们自己维护的 [RustFS](https://github.com/rustfs/rustfs)。只构建 linux/arm64，镜像存在私有的 R2 上，不公开。

| 位置 | 内容 |
|---|---|
| `vendor/rustfs/` | RustFS 全部源码，**直接在这里改** |
| `vendor/VERSION` | 当前基于哪个上游版本 |
| `upstream` 分支 | 原封不动的上游源码快照，每个版本一个提交。不要手动改 |
| `scripts/`、`.github/` | 合并、构建、测试、发布 |

看我们和上游差在哪：`git diff origin/upstream rara -- vendor/rustfs`

## 我们的改动

| 改动 | 原因 |
|---|---|
| 登录跳转带上 state cookie | 1.1.0 的 OIDC 登录必然报 `AccessDenied`（[#10808](https://github.com/rustfs/rustfs/issues/10808)）。取自上游 [#10670](https://github.com/rustfs/rustfs/pull/10670)，上游发布后合并时会自动消掉 |

加新改动时在这里补一行，说明为什么。

## 改代码

改 `vendor/rustfs/` 里的文件，提交到 `rara`，云端会自动编译、测试、推镜像。

## 跟进上游

`.github/workflows/follow.yml` 每 6 小时检查上游最新的正式版（不含预览版）：

1. 有新版本就运行 `scripts/follow.sh` 合并，结果先放 `next` 分支。
2. 编译，跑 `scripts/smoke.sh`（启动、控制台、S3 读写、登录 cookie、版本号）。
3. 通过后推镜像到 R2，更新 `rara`，打标签，开 issue「可以部署：…」。

任何一步失败都会开 issue「跟进上游失败：…」，`rara` 和线上版本不变。

**有冲突时**，在本地合并：

```sh
git fetch origin && git switch rara && git branch -f upstream origin/upstream
scripts/follow.sh <新版本>        # 会列出冲突的文件，并退回原状
git merge upstream                # 解决冲突后提交，再推送 rara 和 upstream
```

不会自动部署。部署在 `infra` 仓库做，步骤见那边的 `apps/rustfs/AGENTS.md`。

## 镜像仓库

R2 只能存文件，所以谁要用谁就在本机跑一个 registry 程序读写它，没有对外的地址。
云端用 `scripts/registry.sh`，Mac 上是 `infra` 的 `apps/registry/`（只读）。

仓库设置：变量 `R2_BUCKET`，密钥 `R2_ENDPOINT`、`R2_ACCESS_KEY_ID`、`R2_SECRET_ACCESS_KEY`（只限这个 bucket，可读写）。用 `infra` 的 `just registry-keys` 设置。
没配置密钥时会跳过构建。

RustFS 代码沿用上游的 Apache-2.0 许可，见 `vendor/rustfs/LICENSE`。
