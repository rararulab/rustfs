#!/usr/bin/env bash
# 在本机 127.0.0.1:${REGISTRY_PORT:-5000} 起一个镜像仓库，数据直接读写 R2。用完 docker rm -f registry。
# 需要环境变量 R2_ENDPOINT、R2_BUCKET、R2_ACCESS_KEY_ID、R2_SECRET_ACCESS_KEY。
set -euo pipefail
port=${REGISTRY_PORT:-5000}
: "${R2_ENDPOINT:?}" "${R2_BUCKET:?}" "${R2_ACCESS_KEY_ID:?}" "${R2_SECRET_ACCESS_KEY:?}"
export REGISTRY_STORAGE_S3_ACCESSKEY=$R2_ACCESS_KEY_ID REGISTRY_STORAGE_S3_SECRETKEY=$R2_SECRET_ACCESS_KEY

docker rm -fv registry >/dev/null 2>&1 || true
docker run -d --name registry -p "127.0.0.1:$port:5000" \
  -e REGISTRY_STORAGE=s3 \
  -e REGISTRY_STORAGE_S3_REGIONENDPOINT="$R2_ENDPOINT" \
  -e REGISTRY_STORAGE_S3_REGION=auto \
  -e REGISTRY_STORAGE_S3_BUCKET="$R2_BUCKET" \
  -e REGISTRY_STORAGE_S3_FORCEPATHSTYLE=true \
  -e REGISTRY_STORAGE_S3_ACCESSKEY -e REGISTRY_STORAGE_S3_SECRETKEY \
  -e REGISTRY_STORAGE_REDIRECT_DISABLE=true \
  -e OTEL_TRACES_EXPORTER=none \
  registry:3.1.5 >/dev/null
for _ in $(seq 30); do curl -fs -m 2 "http://127.0.0.1:$port/v2/" >/dev/null 2>&1 && exit 0; sleep 1; done
echo "镜像仓库没起来："; docker logs --tail 20 registry 2>&1 | grep -v -i secret
exit 1
