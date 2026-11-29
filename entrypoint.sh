#!/bin/sh
# xtshtm 启动器：二进制缺失时下载，带参数启动，崩溃自动重启。
#
# 启动参数：-l ws://0.0.0.0:${PORT}/ggjj -token <token> -html
# 环境变量：
#   PORT         监听端口，默认 3000（平台要求多少就填多少）
#   XTS_TOKEN    token，默认 sliao530（日志里打 ****）
#   XTS_BIN_URL  下载地址，默认 GitHub raw 上的 xtshtm
#   XTS_BIN_PATH 二进制位置，默认 /usr/local/bin/xtshtm（镜像构建时已下载）
set -eu

PORT="${PORT:-3000}"
TOKEN="${XTS_TOKEN:-sliao530}"
BIN_URL="${XTS_BIN_URL:-https://github.com/fbrav530/one-myweb64/raw/refs/heads/main/app/xtshtm}"
BIN="${XTS_BIN_PATH:-/usr/local/bin/xtshtm}"

is_elf() {
  [ -f "$1" ] && [ "$(head -c 4 "$1" | od -An -tx1 | tr -d ' \n')" = "7f454c46" ]
}

# 下载二进制到 $1；失败返回 1（由调用方决定是否换目录重试）
download() {
  mkdir -p "$(dirname "$1")" 2>/dev/null || return 1
  echo "正在下载 xtshtm：${BIN_URL}"
  echo "保存到：$1"
  if ! curl -fsSL --max-time 180 -o "$1.tmp" "$BIN_URL" 2>/dev/null; then
    echo "curl 下载失败" >&2
    return 1
  fi
  if ! is_elf "$1.tmp"; then
    rm -f "$1.tmp"
    echo "下载到的文件不是 ELF 二进制" >&2
    return 1
  fi
  mv "$1.tmp" "$1" 2>/dev/null || return 1
  chmod 755 "$1" 2>/dev/null || return 1
  echo "下载完成：$1"
}

ensure_binary() {
  if is_elf "$BIN"; then
    echo "二进制已存在：$BIN"
  elif download "$BIN"; then
    :
  else
    # 首选位置写不进去（如只读文件系统）时改放 /tmp
    echo "首选位置下载失败，改用临时目录：/tmp/xtshtm-bin/xtshtm"
    BIN="/tmp/xtshtm-bin/xtshtm"
    if is_elf "$BIN"; then
      echo "二进制已存在：$BIN"
    else
      download "$BIN" || { echo "二进制准备失败" >&2; exit 1; }
    fi
  fi
  # 自检：确认二进制能执行（目录禁执行时会报 EACCES）
  if ! "$BIN" --help >/dev/null 2>&1; then
    echo "二进制无法执行，目录可能禁执行；请设 XTS_BIN_PATH 到可写且可执行的目录" >&2
    exit 1
  fi
}

ensure_binary

# 启动 + 崩溃 3 秒后自动重启；连续 5 次几秒内就退出则不再重启（防死循环刷日志）
child_pid=""
trap 'echo "收到信号，停止中..."; [ -n "$child_pid" ] && kill "$child_pid" 2>/dev/null; exit 0' TERM INT
quick_fails=0
while true; do
  echo "启动：${BIN} -l ws://0.0.0.0:${PORT}/ggjj -token **** -html"
  start=$(date +%s)
  "$BIN" -l "ws://0.0.0.0:${PORT}/ggjj" -token "$TOKEN" -html &
  child_pid=$!
  if wait "$child_pid"; then
    code=0
  else
    code=$?
  fi
  child_pid=""
  up=$(( $(date +%s) - start ))
  echo "xtshtm 退出（code=${code}，本次运行 ${up}s）"
  if [ "$up" -lt 5 ]; then
    quick_fails=$((quick_fails + 1))
    if [ "$quick_fails" -ge 5 ]; then
      echo "xtshtm 连续 5 次启动后几秒内就退出，不再重启。请检查参数/端口/日志。" >&2
      exit 1
    fi
  else
    quick_fails=0
  fi
  echo "3 秒后自动重启"
  sleep 3
done
