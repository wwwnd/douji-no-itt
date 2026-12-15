#!/usr/bin/env bash
# ブラウザ版の通し:Web で書き出し → サーバーを立てる → 頭なしの Chrome でページを開く(?server= でつなぐ先を渡す)。
# ページはオープニングを通って部屋の画面へ行き、自動で部屋を作る。相棒は手もとの Godot(窓つき・自動)が あいことば で入る。
# 撮った画面:/tmp/web_room.png(部屋の画面)・/tmp/web_end.png(終わり)。最後に「OK n・NG m」。
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PORT=${PORT:-18912}; HTTP=${HTTP:-8765}
mkdir -p "$ROOT/build/web"
[ "${SKIP_EXPORT:-}" = 1 ] || (cd "$ROOT/game" && timeout 300 $GODOT --headless --path . --export-release "Web" ../build/web/index.html >/tmp/web_export.log 2>&1 && python3 ../tools/patch_web.py ../build/web/index.js >>/tmp/patch_web.log)
# 試し用の引数(タイトルを自動で進める・自動の手)を入れたページを作る(本物の index.html は変えない)
python3 - "$ROOT/build/web" <<'PY'
import sys, re
d = sys.argv[1]; s = open(f"{d}/index.html", encoding="utf-8").read()
args = '["--", "--title-press=1", "--title-start=1", "--auto=create", "--lang=ja"]'
open(f"{d}/test.html", "w", encoding="utf-8").write(re.sub(r'"args":\[\]', '"args":' + args, s))
PY
rm -f /tmp/web_code.txt /tmp/web_*.png
$GODOT --headless --path "$ROOT/game" -s res://server/server_main.gd -- --port "$PORT" >/tmp/web_server.log 2>&1 & SV=$!
python3 -m http.server $HTTP --bind 127.0.0.1 --directory "$ROOT/build/web" >/dev/null 2>&1 & HS=$!
trap 'kill $SV $HS $GP 2>/dev/null' EXIT
GP=""
( for i in $(seq 900); do [ -s /tmp/web_code.txt ] && break; sleep 0.2; done
  timeout 240 xvfb-run -a -s "-screen 0 2000x1000x24" $GODOT --path "$ROOT/game" --rendering-driver opengl3 --resolution 1688x780 \
    res://main.tscn -- --server=ws://127.0.0.1:$PORT --auto=join --auto-code=/tmp/web_code.txt --auto-quit >/tmp/web_partner.log 2>&1 ) & GP=$!
node "$ROOT/tools/test_web.mjs" "http://127.0.0.1:$HTTP/test.html?server=ws://127.0.0.1:$PORT" ${SECS:-150} /tmp/web_code.txt | tee /tmp/web_console.log
wait $GP 2>/dev/null
OK=0; NG=0
chk() { if eval "$1"; then OK=$((OK+1)); else NG=$((NG+1)); echo "NG: $2"; fi; }
chk "grep -q 'errors=0' /tmp/web_console.log" "ブラウザの console にエラーがない"
chk "grep -qE 'code=[0-9]{4}' /tmp/web_console.log" "ブラウザで部屋の画面まで行き、サーバーに部屋ができた"
chk "grep -qE 'result=(win|lose)' /tmp/web_console.log" "ブラウザの側が勝ち負けまで行った"
chk "grep -qE 'RESULT (win|lose)' /tmp/web_partner.log" "相棒(Godot)の側も勝ち負けまで行った"
echo "OK $OK・NG $NG"
[ $NG -eq 0 ]
