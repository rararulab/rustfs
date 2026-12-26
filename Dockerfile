# 官方镜像里只换掉主程序，其余（入口脚本、用户、rc 工具）原样保留
ARG VERSION
FROM rustfs/rustfs:${VERSION}
COPY --chmod=755 rustfs /usr/bin/rustfs
