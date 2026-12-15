#!/usr/bin/env bash
# ブラウザ版(スレッドなし)の重さと曲のとぎれを測る(頭なしの Chrome・SwiftShader = GPU なしの重い描き方なので、本物の GPU より ずっと遅い。前と後の比で見る)。
#   タイトル・部屋(温め終わったあと)・戦い を、1920×1080・2560×1440・スマホ 844×390(×3)で(部屋は 1920×1080 だけ)。測る中身は tools/test_web_perf.mjs。
#   「PERF …」の行:フレームの間の 平均・95%・最長(ms)・音の大きさ(db)・Godot が混ぜた音の大きさ(stream_db)と とぎれ(drops)。
# 目標(このクラウドで測った。2026-12-15 直す前の main b17e8d3 → 直した後):
#   タイトル 1920×1080 311 → 135 ms・2560×1440 519 → 196 ms・スマホ 411 → 177 ms/戦い 191 → 147・338 → 212・262 → 191 ms。
#   平均がそれぞれ LIMIT_* 未満(直した後の約 1.25 倍。直す前の値は どれも越える)。
#   曲:BGM はページの Web Audio・効果音は Godot の SAMPLE で鳴る → Godot が混ぜる音は無い(stream_db ≤ -90・drops 0)。タイトルで BGM が聞こえる(db ≥ -45)。
#   くり返し:タイトルの曲(98.7 秒)が 1 周したあとも鳴っている(1 秒ごとの大きさの いちばん小さい所 ≥ -55 dB。LOOP=0 で省く)。
#   仕上げをドットの大きさで描いても同じ絵(game/tests/post_same_check.gd)。
# 書き出しを飛ばす:SKIP_EXPORT=1。大きさを選ぶ:SIZES="1920x1080x1"
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PORT=${PORT:-18931}; HTTP=${HTTP:-8782}
LIMIT_TITLE_1920=${LIMIT_TITLE_1920:-170}; LIMIT_TITLE_2560=${LIMIT_TITLE_2560:-245}; LIMIT_TITLE_844=${LIMIT_TITLE_844:-220}
LIMIT_BATTLE_1920=${LIMIT_BATTLE_1920:-185}; LIMIT_BATTLE_2560=${LIMIT_BATTLE_2560:-265}; LIMIT_BATTLE_844=${LIMIT_BATTLE_844:-240}
LIMIT_ROOM_1920=${LIMIT_ROOM_1920:-215}
OUT=/tmp/web_perf; mkdir -p $OUT "$ROOT/build/web"; : >$OUT/perf.log
[ "${SKIP_EXPORT:-}" = 1 ] || (cd "$ROOT/game" && timeout 300 $GODOT --headless --path . --export-release "Web" ../build/web/index.html >$OUT/export.log 2>&1 && python3 ../tools/patch_web.py ../build/web/index.js >>/tmp/patch_web.log)
python3 - "$ROOT/build/web" <<'PY'
import sys, re
d = sys.argv[1]; s = open(f"{d}/index.html", encoding="utf-8").read()
for name, args in [("perf_title", '"--lang=ja"'), ("perf_loop", '"--lang=ja"'),
                   ("perf_room", '"--title-press=1", "--title-start=2", "--auto=create", "--lang=ja"'),
                   ("perf_battle", '"--title-press=1", "--title-start=2", "--local", "--stage=c1_boss", "--lang=ja"')]:
    open(f"{d}/{name}.html", "w", encoding="utf-8").write(re.sub(r'"args":\[\]', '"args":["--", ' + args + ']', s))
PY
$GODOT --headless --path "$ROOT/game" -s res://server/server_main.gd -- --port "$PORT" >$OUT/server.log 2>&1 & SV=$!
python3 -m http.server $HTTP --bind 127.0.0.1 --directory "$ROOT/build/web" >/dev/null 2>&1 & HS=$!
trap 'kill $SV $HS 2>/dev/null' EXIT
sleep 1
run() {   # 場面 幅 高さ dpr 目印 待つ秒 測る秒
  CDP_PORT=9371 SHOT=$OUT/${1}_$2.png node "$ROOT/tools/test_web_perf.mjs" "http://127.0.0.1:$HTTP/perf_$1.html?server=ws://127.0.0.1:$PORT" $2 $3 $4 $1 "$5" $6 $7 | tee -a $OUT/perf.log
}
for s in ${SIZES:-1920x1080x1 2560x1440x1 844x390x3}; do
  IFS=x read W H D <<<"$s"
  run title $W $H $D '\[title\] ready' 5 ${SECS:-6}
  [ $W = 1920 ] && run room $W $H $D '温め終わった' 2 ${SECS:-6}
  run battle $W $H $D 'AUTO STAGE' 3 ${SECS:-6}
done
[ "${LOOP:-1}" = 1 ] && run loop 960 540 1 '\[title\] ready' 80 30
OK=0; NG=0
chk() { if eval "$1"; then OK=$((OK+1)); echo "OK: $2"; else NG=$((NG+1)); echo "NG: $2"; fi; }
val() { grep -E "^PERF $1 $2x" $OUT/perf.log | tail -1 | grep -oE " $3=[-0-9.]+" | cut -d= -f2; }
for s in ${SIZES:-1920x1080x1 2560x1440x1 844x390x3}; do
  IFS=x read W H D <<<"$s"
  for sc in title room battle; do
    [ $sc = room ] && [ $W != 1920 ] && continue
    L=$(grep -E "^PERF $sc ${W}x" $OUT/perf.log | tail -1)
    chk "[ -n \"$L\" ] && ! echo \"$L\" | grep -q FAILED" "$sc ${W}x$H:測れた"
    [ -z "$L" ] && continue
    A=$(val $sc $W frame_avg); A=${A:-99999}
    V=LIMIT_${sc^^}_$W; LIM=${!V}
    chk "awk 'BEGIN{exit !($A < $LIM)}'" "$sc ${W}x$H:フレームの平均 $A ms(目標 $LIM ms 未満)"
    SDB=$(val $sc $W stream_db); DR=$(val $sc $W drops)
    chk "awk 'BEGIN{exit !(${SDB:-0} <= -90 && ${DR:-1} == 0)}'" "$sc ${W}x$H:Godot が混ぜる音なし・とぎれ ${DR:-?}(stream_db ${SDB:-?})"
    chk "! echo \"$L\" | grep -qE 'errors=[1-9]'" "$sc ${W}x$H:console にエラーがない"
    if [ $sc = title ]; then DB=$(val $sc $W db); chk "awk 'BEGIN{exit !(${DB:--999} >= -45)}'" "$sc ${W}x$H:BGM が聞こえる(${DB:-?} dB)"; fi
  done
done
if [ "${LOOP:-1}" = 1 ]; then
  Q=$(grep -E "^PERF loop " $OUT/perf.log | tail -1 | grep -oE "quiet=[-0-9.]+" | cut -d= -f2)
  chk "awk 'BEGIN{exit !(${Q:--999} >= -55)}'" "タイトルの曲が 1 周したあとも鳴る(いちばん小さい 1 秒 ${Q:-?} dB)"
fi
timeout 300 xvfb-run -a $GODOT --path "$ROOT/game" --rendering-method gl_compatibility --rendering-driver opengl3 -s res://tests/post_same_check.gd >$OUT/post_same.log 2>&1
P=$(grep -aE "^OK [0-9]+・NG [0-9]+" $OUT/post_same.log | tail -1)
chk "[ \"$P\" = 'OK 4・NG 0' ]" "仕上げをドットの大きさで描いても同じ絵($P)"
echo "絵:$OUT/*.png・記録:$OUT/perf.log"
echo "OK $OK・NG $NG"
[ $NG -eq 0 ]
