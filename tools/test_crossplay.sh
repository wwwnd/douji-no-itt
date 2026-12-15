#!/usr/bin/env bash
# クロスプレイの試し:ちがう端末どうしが同じ部屋で 1 戦を最後まで遊べるか。
#   スマホのつもり:Web 版(頭なしの Chrome・844×390 の 2 倍・タッチあり)。部屋を作り、札・マス・決定を「画面へのタッチ」で送る。
#   パソコンのつもり:ネイティブの Godot(1920×1080・タッチなし)。あいことばを「キーボードの数字」で打って入り、1〜5・WASD・Space・Enter で遊ぶ。
#   あいだはサーバー(server_main)。どちらも同じ通信(net/)・同じルール(サーバーが正)。
# 撮った画面:/tmp/cross/phone_{room,battle,end,narrow}.png・/tmp/cross/pc_{battle,end}.png。最後に「OK n・NG m」。
# 書き出しを飛ばす:SKIP_EXPORT=1
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PORT=${PORT:-18913}; HTTP=${HTTP:-8766}; OUTD=${OUTD:-/tmp/cross}
mkdir -p "$ROOT/build/web" "$OUTD"
[ "${SKIP_EXPORT:-}" = 1 ] || (cd "$ROOT/game" && timeout 300 $GODOT --headless --path . --export-release "Web" ../build/web/index.html >/tmp/cross_export.log 2>&1 && python3 ../tools/patch_web.py ../build/web/index.js >>/tmp/patch_web.log)
python3 - "$ROOT/build/web" <<'PY'
import sys, re
d = sys.argv[1]; s = open(f"{d}/index.html", encoding="utf-8").read()
args = '["--", "--title-press=1", "--title-start=1", "--auto=create", "--auto-input=touch", "--lang=ja"]'
open(f"{d}/cross.html", "w", encoding="utf-8").write(re.sub(r'"args":\[\]', '"args":' + args, s))
PY
CODEF=/tmp/cross_code.txt; rm -f $CODEF $OUTD/phone_*.png $OUTD/pc_*.png
$GODOT --headless --path "$ROOT/game" -s res://server/server_main.gd -- --port "$PORT" >/tmp/cross_server.log 2>&1 & SV=$!
python3 -m http.server $HTTP --bind 127.0.0.1 --directory "$ROOT/build/web" >/dev/null 2>&1 & HS=$!
GP=""
trap 'kill $SV $HS $GP 2>/dev/null' EXIT
( for i in $(seq 900); do [ -s $CODEF ] && break; sleep 0.2; done
  timeout 240 xvfb-run -a -s "-screen 0 2000x1200x24" $GODOT --path "$ROOT/game" --rendering-driver opengl3 --resolution 1920x1080 \
    res://main.tscn -- --server=ws://127.0.0.1:$PORT --auto=join --auto-code=$CODEF --auto-input=keys --auto-quit --lang=ja \
    --shot-battle=$OUTD/pc_battle.png --shot-battle-sec=5 --shot=$OUTD/pc_end.png >/tmp/cross_pc.log 2>&1 ) & GP=$!
node "$ROOT/tools/test_web.mjs" "http://127.0.0.1:$HTTP/cross.html?server=ws://127.0.0.1:$PORT" ${SECS:-180} $CODEF phone $OUTD/phone_ | tee /tmp/cross_phone.log
wait $GP 2>/dev/null
OK=0; NG=0
chk() { if eval "$1"; then OK=$((OK+1)); else NG=$((NG+1)); echo "NG: $2"; fi; }
chk "grep -q 'device=touch' /tmp/cross_phone.log" "Web 版(スマホ)はタッチの端末と見分けた"
chk "grep -q '\[device\] pc' /tmp/cross_pc.log" "Godot 版(パソコン)はタッチなしと見分けた"
chk "grep -qE 'code=[0-9]{4}' /tmp/cross_phone.log" "スマホで部屋を作った"
chk "grep -q 'AUTO TYPED CODE keys' /tmp/cross_pc.log" "パソコンはあいことばをキーボードの数字で打った"
chk "[ \$(grep -c '戦いが始まった' /tmp/cross_server.log) -ge 1 ]" "サーバーで 2 人そろって戦いが始まった"
chk "grep -qE 'AUTO INPUT touch sent=[1-9][0-9]* fallback=0' /tmp/cross_phone.log" "スマホはタッチだけで遊んだ(代わりの呼び出し 0)"
chk "grep -qE 'AUTO INPUT keys sent=[1-9][0-9]* fallback=0' /tmp/cross_pc.log" "パソコンはキーボードだけで遊んだ(代わりの呼び出し 0)"
chk "grep -qE 'result=(win|lose)' /tmp/cross_phone.log" "スマホの側が勝ち負けまで行った"
chk "grep -qE 'RESULT (win|lose)' /tmp/cross_pc.log" "パソコンの側も勝ち負けまで行った"
chk "grep -q 'errors=0' /tmp/cross_phone.log && ! grep -q 'SCRIPT ERROR' /tmp/cross_pc.log" "どちらにもエラーがない"
chk "grep -q 'narrow=true' /tmp/cross_phone.log" "スマホを縦にすると「横長にしてください」"
chk "[ -s $OUTD/phone_battle.png ] && [ -s $OUTD/pc_battle.png ]" "2 つの端末の戦いの画面を撮った"
echo "OK $OK・NG $NG"
[ $NG -eq 0 ]
