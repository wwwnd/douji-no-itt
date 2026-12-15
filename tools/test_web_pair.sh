#!/usr/bin/env bash
# 公開の形の試し:ブラウザ版どうしで 1 戦。友だちが URL を開くだけで遊ぶときと同じ形(どちらも Web 版・あいだはサーバー)。
#   スマホのつもり:頭なしの Chrome(844×390 の 2 倍・タッチあり)。部屋を作り、タッチで遊ぶ。
#   パソコンのつもり:もう 1 つの頭なしの Chrome(1920×1080・タッチなし)。あいことばをキーボードの数字で打って入り、キーで遊ぶ。
#   つなぐ先はページの ?server=…(公開のときは書き出しに入れた既定の wss://…)。
# サーバーを外に立てたとき(Docker など):SERVER=ws://127.0.0.1:18920 bash tools/test_web_pair.sh(立てない)
# 招待のリンク:もう 1 組。スマホで部屋を作り、もう 1 つのスマホが ?room=あいことば のページを開いて、タイトルを 1 回タップするだけで部屋に入る
#   (数字のパッドを出さない・そのタップで音も始まる・作った人のスタートで 2 人とも 1 章へ)。
# 撮った画面:/tmp/pair/phone_*.png・/tmp/pair/pc_*.png・/tmp/pair/link_*.png。最後に「OK n・NG m」。書き出しを飛ばす:SKIP_EXPORT=1
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PORT=${PORT:-18914}; HTTP=${HTTP:-8767}; OUTD=${OUTD:-/tmp/pair}
SERVER=${SERVER:-}
mkdir -p "$ROOT/build/web" "$OUTD"
[ "${SKIP_EXPORT:-}" = 1 ] || (cd "$ROOT/game" && timeout 300 $GODOT --headless --path . --export-release "Web" ../build/web/index.html >/tmp/pair_export.log 2>&1 && python3 ../tools/patch_web.py ../build/web/index.js >>/tmp/patch_web.log)
python3 - "$ROOT/build/web" <<'PY'
import sys, re
d = sys.argv[1]; s = open(f"{d}/index.html", encoding="utf-8").read()
for name, args in [("pair_phone", '"--title-press=1", "--title-start=1", "--auto=create", "--auto-input=touch"'),
                   ("pair_pc", '"--title-press=1", "--title-start=1", "--auto=join", "--auto-code=js", "--auto-input=keys"'),
                   ("pair_link", '"--auto=link", "--auto-input=touch"')]:
    a = '["--", ' + args + ', "--lang=ja"]'
    open(f"{d}/{name}.html", "w", encoding="utf-8").write(re.sub(r'"args":\[\]', '"args":' + a, s))
PY
CODEF=/tmp/pair_code.txt; rm -f $CODEF $OUTD/*.png /tmp/pair_server.log
SV=""
if [ -z "$SERVER" ]; then
  $GODOT --headless --path "$ROOT/game" -s res://server/server_main.gd -- --port "$PORT" >/tmp/pair_server.log 2>&1 & SV=$!
  SERVER=ws://127.0.0.1:$PORT
fi
python3 -m http.server $HTTP --bind 127.0.0.1 --directory "$ROOT/build/web" >/dev/null 2>&1 & HS=$!
PC=""
trap 'kill $SV $HS $PC 2>/dev/null' EXIT
CDP_PORT=9341 node "$ROOT/tools/test_web.mjs" "http://127.0.0.1:$HTTP/pair_pc.html?server=$SERVER" ${SECS:-200} $CODEF pc $OUTD/pc_ join >/tmp/pair_pc.log 2>&1 & PC=$!
CDP_PORT=9342 node "$ROOT/tools/test_web.mjs" "http://127.0.0.1:$HTTP/pair_phone.html?server=$SERVER" ${SECS:-200} $CODEF phone $OUTD/phone_ | tee /tmp/pair_phone.log
wait $PC 2>/dev/null
echo "--- パソコン(Chrome)"; tail -4 /tmp/pair_pc.log
# 招待のリンク:作る人(スマホ)と リンクで来る人(スマホ・タップ 1 回)
LCODE=/tmp/pair_link_code.txt; rm -f $LCODE
CDP_PORT=9343 node "$ROOT/tools/test_web.mjs" "http://127.0.0.1:$HTTP/pair_phone.html?server=$SERVER" 90 $LCODE phone $OUTD/linkhost_ >/tmp/pair_linkhost.log 2>&1 & LH=$!
CDP_PORT=9344 node "$ROOT/tools/test_web.mjs" "http://127.0.0.1:$HTTP/pair_link.html?server=$SERVER&room=ROOMCODE" 90 $LCODE phone $OUTD/link_ link > /tmp/pair_link.log 2>&1
sleep 2; kill $LH 2>/dev/null; wait $LH 2>/dev/null
echo "--- 招待のリンク(Chrome)"; tail -3 /tmp/pair_link.log
OK=0; NG=0
chk() { if eval "$1"; then OK=$((OK+1)); else NG=$((NG+1)); echo "NG: $2"; fi; }
chk "grep -q 'device=touch' /tmp/pair_phone.log" "スマホの Chrome はタッチの端末と見分けた"
chk "grep -q 'device=pc' /tmp/pair_pc.log" "パソコンの Chrome はタッチなしと見分けた"
chk "grep -qE 'code=[0-9]{4}' /tmp/pair_phone.log" "スマホで部屋を作った"
chk "grep -q 'AUTO TYPED CODE keys' /tmp/pair_pc.log" "パソコンはあいことばをキーボードの数字で打った"
chk "[ ! -s /tmp/pair_server.log ] || grep -q '戦いが始まった' /tmp/pair_server.log" "サーバーで 2 人そろって戦いが始まった"
chk "grep -qE 'AUTO INPUT touch sent=[1-9][0-9]* fallback=0' /tmp/pair_phone.log" "スマホはタッチだけで遊んだ"
chk "grep -qE 'AUTO INPUT keys sent=[1-9][0-9]* fallback=0' /tmp/pair_pc.log" "パソコンはキーボードだけで遊んだ"
chk "grep -qE 'result=(win|lose)' /tmp/pair_phone.log" "スマホの側が勝ち負けまで行った"
chk "grep -qE 'result=(win|lose)' /tmp/pair_pc.log" "パソコンの側も勝ち負けまで行った"
chk "grep -q 'errors=0' /tmp/pair_phone.log && grep -q 'errors=0' /tmp/pair_pc.log" "どちらの console にもエラーがない"
chk "grep -qE 'audio=[1-9][0-9]* audio_ctx=[a-z/]*running' /tmp/pair_phone.log" "ブラウザ版(スレッドなし)で効果音が鳴った(Web Audio)"
chk "[ -s $OUTD/phone_battle.png ] && [ -s $OUTD/pc_battle.png ]" "2 つの端末の戦いの画面を撮った"
chk "grep -q 'lobby=1' /tmp/pair_link.log" "招待のリンクで開いた人は、タップ 1 回で部屋に入った(席 1)"
chk "grep -q 'keypad=false' /tmp/pair_link.log" "招待のリンクでは数字のパッドを出さない"
chk "grep -q 'went=true' /tmp/pair_link.log" "作った人のスタートで、リンクで来た人も 1 章へ"
chk "grep -qE 'audio_ctx=[a-z/]*running' /tmp/pair_link.log" "リンクで来た人の最初のタップで音が始まった(自動再生なし)"
chk "grep -q 'errors=0' /tmp/pair_link.log" "リンクで来た人の console にエラーがない"
echo "OK $OK・NG $NG"
[ $NG -eq 0 ]
