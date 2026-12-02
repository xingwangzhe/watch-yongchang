#!/usr/bin/env bash
# Web 端实机验收：起本地服务器 + 无头浏览器逐场景截图 + 渲染校验。
#
# 与本机 `bun run build:web:debug && bun tools/web_debug_screenshots.ts` 同源，
# 保证 CI 与本机验证的是同一份产物、同一套判定标准。
#
# 判定标准（任何一条不满足即红灯）：
#   1. 每个场景都能进入 debug 状态并回报 ready；
#   2. 画布有真实像素（opaque 比例达标）；
#   3. 画面不是纯色（亮度方差达标）——排除「截到白屏也算过」；
#   4. 截图 PNG 体积达标。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORT="${WEB_DEBUG_PORT:-8799}"
# 产物目录可切换：默认验 debug 产物（官方未裁剪模板 + 全部场景），
# 也可指到 release 产物（裁剪模板 + 无调试场景），用同一套渲染判定标准
# 验证真正上线的那一份。release 包没有 debug 入口，切场景钩子不可用，
# 此时应配合 WEB_DEBUG_CASES 只跑首屏可达的场景。
SERVE_DIR="${WEB_DEBUG_SERVE_DIR:-game/build/web-debug}"
OUT_DIR="${WEB_DEBUG_OUT:-$ROOT/game/build/web-debug-shots}"
SERVER_LOG="$(mktemp)"

cleanup() {
  if [ -n "${SERVER_PID:-}" ] && kill -0 "$SERVER_PID" 2>/dev/null; then
    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
  fi
  rm -f "$SERVER_LOG"
}
trap cleanup EXIT

cd "$ROOT"
mkdir -p "$OUT_DIR"

echo "== 启动本地静态服务器 =="
echo "   产物目录：$SERVE_DIR"
python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$SERVE_DIR" >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!

for _ in $(seq 1 40); do
  if curl -fsS -o /dev/null "http://127.0.0.1:$PORT/index.html"; then
    break
  fi
  sleep 0.5
done
if ! curl -fsS -o /dev/null "http://127.0.0.1:$PORT/index.html"; then
  echo "本地服务器未就绪，日志："
  cat "$SERVER_LOG"
  exit 1
fi

echo "== 逐场景截图与渲染校验 =="
bun tools/web_debug_screenshots.ts \
  --url "http://127.0.0.1:$PORT/" \
  --out "$OUT_DIR"

echo "== 场景截图清单 =="
ls -1 "$OUT_DIR" | grep -E '\.png$' | while read -r file; do
  printf '%s %s\n' "$(stat -c '%s' "$OUT_DIR/$file")" "$file"
done
echo "WEB_DEBUG_SCREENSHOTS_OK"
