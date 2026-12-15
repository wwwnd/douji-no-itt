#!/usr/bin/env bash
# ブラウザ版(スレッドなし)で、戦いに入るときに画面と音が止まる長さを測る(頭なしの Chrome・スマホのつもり 844×390・タッチ)。
#   room:タイトル → 部屋(自動で作る・相棒は手もとの Godot が入る)→ 1 章の地図 → 1 戦目
#   map :通信なし(--local)で 2 章の地図 → 戦い
#   boss:通信なし(--local)で 2 章のボス戦へ直接
# 止まりをなくす仕組み:scripts/battle/battle_warm.gd(部屋にいるあいだに温める。「WARM …」はその長さと一番長いフレーム・目標には入れない)。
# 1 つの切り替わりごとに「STALL …」、最後に「一番長い止まり n ms」と OK/NG(目標 LIMIT=300 ms 未満)・「OK n・NG m」。
# 書き出しを飛ばす:SKIP_EXPORT=1。場所を選ぶ:ONLY="boss"
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PORT=${PORT:-18916}; HTTP=${HTTP:-8769}; LIMIT=${LIMIT:-300}
mkdir -p "$ROOT/build/web"
[ "${SKIP_EXPORT:-}" = 1 ] || (cd "$ROOT/game" && timeout 300 $GODOT --headless --path . --export-release "Web" ../build/web/index.html >/tmp/stall_export.log 2>&1 && python3 ../tools/patch_web.py ../build/web/index.js >>/tmp/patch_web.log)
python3 - "$ROOT/build/web" <<'PY'
import sys, re
d = sys.argv[1]; s = open(f"{d}/index.html", encoding="utf-8").read()
for name, args in [("stall_room", '"--title-press=1", "--title-start=3", "--auto=create", "--auto-input=touch"'),
                   ("stall_map", '"--title-press=1", "--title-start=3", "--local", "--auto", "--stage=map2"'),
                   ("stall_boss", '"--title-press=1", "--title-start=3", "--local", "--auto", "--stage=c2_boss"')]:
    a = '["--", ' + args + ', "--lang=ja"]'
    open(f"{d}/{name}.html", "w", encoding="utf-8").write(re.sub(r'"args":\[\]', '"args":' + a, s))
PY
$GODOT --headless --path "$ROOT/game" -s res://server/server_main.gd -- --port "$PORT" >/tmp/stall_server.log 2>&1 & SV=$!
python3 -m http.server $HTTP --bind 127.0.0.1 --directory "$ROOT/build/web" >/dev/null 2>&1 & HS=$!
GP=""
trap 'kill $SV $HS $GP 2>/dev/null' EXIT
OUT=/tmp/stall_all.log; : >$OUT
for S in ${ONLY:-room map boss}; do
  CODEF=/tmp/stall_code.txt; rm -f $CODEF
  if [ $S = room ]; then
    ( for i in $(seq 900); do [ -s $CODEF ] && break; sleep 0.2; done
      sleep ${PARTNER_WAIT:-12}      # 友だちが あいことばを聞いて入るまでの間(このあいだに部屋で温め終わる)
      timeout 200 $GODOT --headless --path "$ROOT/game" res://main.tscn -- --server=ws://127.0.0.1:$PORT --auto=join --auto-code=$CODEF --auto-quit >/tmp/stall_partner.log 2>&1 ) & GP=$!
  fi
  echo "=== $S"
  node "$ROOT/tools/test_web_stall.mjs" "http://127.0.0.1:$HTTP/stall_$S.html?server=ws://127.0.0.1:$PORT" ${SECS:-150} $S $CODEF | tee -a $OUT
  [ -n "$GP" ] && { kill $GP 2>/dev/null; wait $GP 2>/dev/null; GP=""; }
done
OK=0; NG=0
chk() { if eval "$1"; then OK=$((OK+1)); else NG=$((NG+1)); echo "NG: $2"; fi; }
WORST=0
for S in ${ONLY:-room map boss}; do
  M=$(grep -E "^STALLMAX $S " $OUT | awk '{print $3}'); M=${M:-99999}
  [ "$M" -gt "$WORST" ] && WORST=$M
  chk "grep -qE '^STALL $S battle' $OUT" "$S:戦いに入った"
  chk "[ $M -lt $LIMIT ]" "$S:止まり $M ms(目標 $LIMIT ms 未満)"
done
chk "! grep -qE 'errors=[1-9]' $OUT" "console にエラーがない"
echo "一番長い止まり $WORST ms(目標 $LIMIT ms 未満)"
echo "OK $OK・NG $NG"
[ $NG -eq 0 ]
