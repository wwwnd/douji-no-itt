#!/usr/bin/env bash
# 通しの試し(画面つき):サーバー(server_main)を立て、ゲームを 2 つ窓つき(Xvfb・844×390 の 2 倍)で起動し、
# 自動の手(--auto)で A が部屋を作る → B が あいことば を数字ボタンで打って入る → 2 人ともカードをタップして決定 → 勝ち負け まで。
# 撮った画面:/tmp/play_{a,b}_battle.png(途中)・/tmp/play_{a,b}_end.png(勝ち負け)。最後に「OK n・NG m」。
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
GAME="$(cd "$(dirname "$0")/../game" && pwd)"
PORT=${PORT:-18911}
CODEF=/tmp/play_code.txt; rm -f $CODEF
$GODOT --headless --path "$GAME" -s res://server/server_main.gd -- --port "$PORT" >/tmp/play_server.log 2>&1 &
SV=$!
trap 'kill $SV 2>/dev/null' EXIT
for i in $(seq 50); do grep -q "で待つ" /tmp/play_server.log && break; sleep 0.2; done
run() {  # $1 = a/b  $2 = create/join
  timeout 300 xvfb-run -a -s "-screen 0 2000x1000x24" $GODOT --path "$GAME" --rendering-driver opengl3 --resolution 1688x780 \
    res://main.tscn -- --server=ws://127.0.0.1:$PORT --auto=$2 --auto-code=$CODEF --auto-quit --lang=ja \
    --shot=/tmp/play_$1_end.png --shot-battle=/tmp/play_$1_battle.png --shot-battle-sec=4 >/tmp/play_$1.log 2>&1
}
run a create & A=$!
sleep 1
run b join & B=$!
wait $A; CA=$?; wait $B; CB=$?
OK=0; NG=0
chk() { if eval "$1"; then OK=$((OK+1)); else NG=$((NG+1)); echo "NG: $2"; fi; }
chk "grep -q '部屋 .* を作った' /tmp/play_server.log" "サーバーで部屋ができた"
chk "grep -q '戦いが始まった' /tmp/play_server.log" "2 人そろって戦いが始まった"
chk "grep -qE 'RESULT (win|lose)' /tmp/play_a.log" "A が勝ち負けの画面まで行った"
chk "grep -qE 'RESULT (win|lose)' /tmp/play_b.log" "B が勝ち負けの画面まで行った"
chk "[ $CA -eq 0 ] && [ $CB -eq 0 ]" "2 つのゲームが正しく終わった(A $CA・B $CB)"
chk "! grep -q 'SCRIPT ERROR' /tmp/play_a.log /tmp/play_b.log" "スクリプトのエラーがない"
chk "[ \$(grep -c '決定した' /tmp/play_a.log) -ge 1 ] && [ \$(grep -c '決定した' /tmp/play_b.log) -ge 1 ]" "2 人とも決定を押した"
echo "--- A: $(grep -E 'code|RESULT' /tmp/play_a.log | tr '\n' ' ')"
echo "--- B: $(grep -E 'code|RESULT' /tmp/play_b.log | tr '\n' ' ')"
echo "--- サーバー:"; tail -4 /tmp/play_server.log
echo "OK $OK・NG $NG"
[ $NG -eq 0 ]
