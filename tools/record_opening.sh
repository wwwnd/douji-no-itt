#!/bin/bash
# オープニングを起動から通して録画する(クラウド用。画面のない所で、仮の画面 Xvfb に出して ffmpeg で撮る)。
#   bash tools/record_opening.sh [出力.mp4] [秒] [ゲームへの引数…]
#   例:bash tools/record_opening.sh /tmp/opening.mp4 36 --title-press=2 --title-esc=4
# 引数(試し用):--title-press=秒(Press Any Key が出てからキーを押す)/--title-esc=秒(メニューが出てから ESC)/
#   --title-start=秒(メニューが出てから、選ばれている項目で始める)/--game-menu=秒/--game-title=秒/--frametimes(毎コマの時間と音を記録に出す)
# できる物:出力.mp4 と、同じ名前の .log(ゲームの記録)・_sheet.png(3 秒ごとの一覧)
GAME="$(cd "$(dirname "$0")/../game" && pwd)"
OUT="${1:-/tmp/opening.mp4}"; SECS="${2:-36}"; shift 2 2>/dev/null
[ $# -eq 0 ] && set -- --title-press=2 --title-esc=4
D=:95; pkill -f "Xvfb $D" 2>/dev/null; rm -f /tmp/.X95-lock /tmp/.X11-unix/X95
Xvfb $D -screen 0 1280x720x24 >/dev/null 2>&1 & XP=$!; sleep 1
DISPLAY=$D godot --path "$GAME" --rendering-driver opengl3 -- "$@" > "${OUT%.mp4}.log" 2>&1 & GP=$!
ffmpeg -y -loglevel error -f x11grab -framerate 15 -video_size 1280x720 -i $D -t "$SECS" -pix_fmt yuv420p -vf scale=960:540 "$OUT"
kill $GP 2>/dev/null; sleep 0.5; kill $XP 2>/dev/null
ffmpeg -y -loglevel error -i "$OUT" -vf "fps=1/3,scale=320:180,tile=6x2" -frames:v 1 "${OUT%.mp4}_sheet.png"
echo "録画: $OUT  一覧: ${OUT%.mp4}_sheet.png  記録: ${OUT%.mp4}.log"
