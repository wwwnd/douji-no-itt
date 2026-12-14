#!/usr/bin/env bash
# 通しの試し(画面つき):サーバー(server_main)を立て、ゲームを 2 つ窓つき(Xvfb・844×390 の 2 倍)で起動し、
# 自動の手(--auto)で A が部屋を作る → B が あいことば を数字ボタンで打って入る → 2 人ともカードをタップして決定 → 勝ち負け
# → 2 人とも「次へ」→ ごほうび → 地図(2 人で同じマス)→ … → 同じ部屋で 1 章の 3 つ目の戦いが始まる まで(1 章は時間なし)。
# あわせて 通信なしで「わざと負ける」(--lose)の負けの画面。
# 撮った画面:/tmp/play_{a,b}_battle.png(途中)・/tmp/play_{a,b}_end.png(勝ち負け)・/tmp/play_{a,b}_again.png(2 戦目)・/tmp/lose.png(負け)。
# 最後に「OK n・NG m」。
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
  timeout 420 xvfb-run -a -s "-screen 0 2000x1000x24" $GODOT --path "$GAME" --rendering-driver opengl3 --resolution 1688x780 \
    res://main.tscn -- --server=ws://127.0.0.1:$PORT --auto=$2 --auto-code=$CODEF --auto-quit --auto-again --auto-stages=3 --lang=ja \
    --shot=/tmp/play_$1_end.png --shot-again=/tmp/play_$1_again.png --shot-battle=/tmp/play_$1_battle.png --shot-battle-sec=4 >/tmp/play_$1.log 2>&1
}
run a create & A=$!
sleep 1
run b join & B=$!
wait $A; CA=$?; wait $B; CB=$?
# 負けの画面:通信なし・2 人とも自動でわざと負ける
timeout 200 xvfb-run -a -s "-screen 0 2000x1000x24" $GODOT --path "$GAME" --rendering-driver opengl3 --resolution 1688x780 \
  res://main.tscn -- --local --lose --auto-quit --lang=ja --shot=/tmp/lose.png >/tmp/play_lose.log 2>&1; CL=$?
OK=0; NG=0
chk() { if eval "$1"; then OK=$((OK+1)); else NG=$((NG+1)); echo "NG: $2"; fi; }
chk "grep -q '部屋 .* を作った' /tmp/play_server.log" "サーバーで部屋ができた"
chk "grep -q '戦いが始まった' /tmp/play_server.log" "2 人そろって戦いが始まった"
chk "grep -qE 'RESULT (win|lose)' /tmp/play_a.log" "A が勝ち負けの画面まで行った"
chk "grep -qE 'RESULT (win|lose)' /tmp/play_b.log" "B が勝ち負けの画面まで行った"
chk "[ $CA -eq 0 ] && [ $CB -eq 0 ]" "2 つのゲームが正しく終わった(A $CA・B $CB)"
chk "grep -qE 'AUTO REMATCH START round 3 turn [0-9]+ stage [0-9]+ chapter 1' /tmp/play_a.log && grep -qE 'AUTO REMATCH START round 3 turn [0-9]+ stage [0-9]+ chapter 1' /tmp/play_b.log" "2 人とも「次へ」→ 1 章の 3 つ目の戦いの画面が始まった"
chk "grep -qE 'AUTO STAGE [0-9]+ round 2 chapter 1' /tmp/play_a.log && grep -qE 'AUTO STAGE [0-9]+ round 2 chapter 1' /tmp/play_b.log" "2 つ目の戦いを通った"
chk "grep -q 'AUTO RUN map chapter 1' /tmp/play_a.log && grep -q 'AUTO RUN reward chapter 1' /tmp/play_b.log" "地図とごほうびの画面を通った"
chk "[ \$(grep -c '戦いが始まった(1 章' /tmp/play_server.log) -ge 3 ] && [ \$(grep -c 'を作った' /tmp/play_server.log) -eq 1 ]" "サーバーで同じ部屋のまま 1 章の戦いが 3 つ始まった"
chk "! grep -q '時間切れ(1 章' /tmp/play_server.log" "1 章(練習)で時間切れが起きない"
chk "grep -q 'RESULT lose' /tmp/play_lose.log && [ $CL -eq 0 ] && [ -s /tmp/lose.png ]" "わざと負ける → 負けの画面(/tmp/lose.png)"
chk "! grep -q 'SCRIPT ERROR' /tmp/play_a.log /tmp/play_b.log /tmp/play_lose.log" "スクリプトのエラーがない"
chk "[ \$(grep -c '決定した' /tmp/play_a.log) -ge 1 ] && [ \$(grep -c '決定した' /tmp/play_b.log) -ge 1 ]" "2 人とも決定を押した"
echo "--- A: $(grep -E 'code|RESULT|REMATCH|AUTO STAGE|AUTO RUN' /tmp/play_a.log | tr '\n' ' ')"
echo "--- B: $(grep -E 'code|RESULT|REMATCH|AUTO STAGE|AUTO RUN' /tmp/play_b.log | tr '\n' ' ')"
echo "--- サーバー:"; tail -4 /tmp/play_server.log
echo "OK $OK・NG $NG"
[ $NG -eq 0 ]
