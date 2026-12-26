#!/usr/bin/env bash
# 发布前的冒烟测试。用法：smoke.sh <镜像> [应有的版本号]
# 用空数据启动一个临时容器，检查：能启动、控制台能打开、S3 读写一致、GitHub/OIDC 登录会带上 state cookie。
set -euo pipefail
image=$1
name=rustfs-smoke-$$
user=smoke-access secret=smoke-secret-key
tmp=$(mktemp -d)
trap 'docker rm -fv "$name" >/dev/null 2>&1; rm -rf "$tmp"' EXIT
fail() { echo "✗ $*"; docker logs --tail 40 "$name" 2>&1 || true; exit 1; }

# OIDC 用 Google 的公开发现文档，只走到“跳转去登录”这一步，不需要真的账号
docker run -d --name "$name" -p 127.0.0.1::9000 -p 127.0.0.1::9001 \
  -e RUSTFS_ACCESS_KEY=$user -e RUSTFS_SECRET_KEY=$secret \
  -e RUSTFS_CONSOLE_ENABLE=true \
  -e RUSTFS_IDENTITY_OPENID_ENABLE=on \
  -e RUSTFS_IDENTITY_OPENID_CONFIG_URL=https://accounts.google.com/.well-known/openid-configuration \
  -e RUSTFS_IDENTITY_OPENID_CLIENT_ID=smoke -e RUSTFS_IDENTITY_OPENID_CLIENT_SECRET=smoke \
  -e RUSTFS_IDENTITY_OPENID_SCOPES=openid,email -e RUSTFS_IDENTITY_OPENID_ROLE_POLICY=consoleAdmin \
  -e RUSTFS_IDENTITY_OPENID_REDIRECT_URI_DYNAMIC=on \
  -e RUSTFS_OUTBOUND_ALLOW_ORIGINS=https://accounts.google.com,https://oauth2.googleapis.com,https://www.googleapis.com \
  "$image" >/dev/null
api=http://$(docker port "$name" 9000/tcp | head -1)
console=http://$(docker port "$name" 9001/tcp | head -1)

for _ in $(seq 60); do curl -fs -m 3 "$api/health/ready" >/dev/null 2>&1 && break; sleep 1; done
curl -fs -m 3 "$api/health/ready" >/dev/null || fail "60 秒内没有就绪"
version=$(docker exec "$name" rustfs --version | sed -n 1p)
[ -z "${2:-}" ] || [ "$version" = "rustfs $2" ] || fail "版本号应该是 $2，实际是 $version"
echo "✓ 启动：$version"

curl -fsL -m 10 "$console/rustfs/console/" | grep -qi rustfs || fail "控制台打不开"
echo "✓ 控制台"

s3() { curl -fsS -m 30 --aws-sigv4 aws:amz:us-east-1:s3 --user "$user:$secret" -H 'x-amz-content-sha256: UNSIGNED-PAYLOAD' "$@"; }
head -c 20000000 /dev/urandom >"$tmp/in"
s3 -X PUT "$api/smoke" >/dev/null && s3 -T "$tmp/in" "$api/smoke/obj" >/dev/null && s3 "$api/smoke/obj" -o "$tmp/out" || fail "S3 读写失败"
cmp "$tmp/in" "$tmp/out" || fail "S3 读回来的内容不一致"
code=$(curl -s -m 10 -o /dev/null -w '%{http_code}' "$api/smoke/obj")
[ "$code" = 403 ] || fail "匿名读取应该是 403，实际是 $code"
echo "✓ S3 读写 20 MB，匿名访问被拒"

# 登录：浏览器必须拿到 cookie，回来时带着它才算同一次登录（rustfs/rustfs#10808）
oidc=$console/rustfs/admin/v3/oidc
for _ in $(seq 10); do
  curl -s -m 15 -D "$tmp/h" -o /dev/null "$oidc/authorize/default" || true
  grep -qi '^location: https://accounts.google.com' "$tmp/h" && break
  sleep 2
done
grep -qi '^location: https://accounts.google.com' "$tmp/h" || fail "没有跳转到登录页"
cookie=$(tr -d '\r' <"$tmp/h" | sed -nE 's/^[Ss]et-[Cc]ookie: (rustfs_oidc_state=[^;]+).*/\1/p')
[ -n "$cookie" ] || fail "登录跳转没有 Set-Cookie，回来时一定会报 AccessDenied"
back="$oidc/callback/default?code=bogus&state=${cookie#*=}"
no=$(curl -s -m 20 "$back"); yes=$(curl -s -m 20 -H "Cookie: $cookie" "$back")
[[ $no == *"not started by this browser"* ]] || fail "没带 cookie 的回调应该被拒"
[[ $yes != *"not started by this browser"* ]] || fail "带了 cookie 的回调仍然被拒"
echo "✓ 登录 cookie：带上能通过校验，不带被拒"
