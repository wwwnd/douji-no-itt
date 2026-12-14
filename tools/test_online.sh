#!/usr/bin/env bash
# 通信の通しの試し:画面なしのサーバー(server_main)を立て、頭なしの客 2 つで 部屋 → 入る → 勝ち負け まで。
# 手もとのテスト(時間切れ・戻る・切る など)もいっしょに走る。最後に「OK n・NG m」。
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
GAME="$(cd "$(dirname "$0")/../game" && pwd)"
PORT=${PORT:-18910}
LOG=/tmp/online_server.log
# 外で動いているサーバー(Docker など)に通しの 1 戦をするとき:URL=ws://127.0.0.1:18920 bash tools/test_online.sh(サーバーを立てない)
URL=${URL:-}
if [ -z "$URL" ]; then
  $GODOT --headless --path "$GAME" -s res://server/server_main.gd -- --port "$PORT" >"$LOG" 2>&1 &
  SERVER=$!
  trap 'kill $SERVER 2>/dev/null' EXIT
  for i in $(seq 50); do grep -q "で待つ" "$LOG" && break; sleep 0.2; done
  grep -q "で待つ" "$LOG" || { echo "サーバーが起きない:"; cat "$LOG"; echo "OK 0・NG 1"; exit 1; }
  URL="ws://127.0.0.1:$PORT"
fi
$GODOT --headless --path "$GAME" -s res://tests/run_online_tests.gd -- --url "$URL" 2>&1 | grep -E "^(NG|OK)"
CODE=${PIPESTATUS[0]}
[ -n "${SERVER:-}" ] && { echo "--- サーバーの記録(終わりの 5 行)"; tail -5 "$LOG"; }
exit $CODE
