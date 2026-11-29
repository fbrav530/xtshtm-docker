# xtshtm 节点 — 单容器：只跑 xtshtm（WS + 伪装页），不再需要 Caddy / sing-box。
# xtshtm 自带 -html 伪装页：普通 GET 返回伪装 HTML，/ggjj 走 WebSocket，
# 所以一个二进制就是完整的前门。
# 构建时把 xtshtm 二进制打进镜像（校验 ELF + 跑 --help 自检）；
# entrypoint 启动时若二进制缺失，还会再下载一次。
FROM alpine:3.20
RUN apk add --no-cache ca-certificates curl tzdata
ARG XTS_BIN_URL=https://github.com/fbrav530/one-myweb64/raw/refs/heads/main/app/xtshtm
RUN curl -fsSL --max-time 180 -o /usr/local/bin/xtshtm "$XTS_BIN_URL" \
    && chmod 755 /usr/local/bin/xtshtm \
    && head -c 4 /usr/local/bin/xtshtm | od -An -tx1 | grep -q "7f 45 4c 46" \
    && /usr/local/bin/xtshtm --help >/dev/null
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
EXPOSE 3000
ENTRYPOINT ["/entrypoint.sh"]
