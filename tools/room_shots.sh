#!/usr/bin/env bash
# 部屋の流れを撮る(スマホ 844×390・タッチ):サーバーを立て、作る人(タイトル → 部屋を作る → 待ち合い → 見た目 → スタート → 戦い)と
# 招待のリンクで来た人(--room=あいことば → タップだけで部屋に入る → 見た目 → 戦い)を同時に動かす(tests/title_shot.gd)。
# 絵:/tmp/room/host_*.png・guest_*.png と一覧 /tmp/room/sheet.png。最後に「OK n・NG m」。
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
GAME="$(cd "$(dirname "$0")/../game" && pwd)"
OUT=${OUT:-/tmp/room}; PORT=${PORT:-18931}; RES=${RES:-1688x780}   # 縦持ち:RES=780x1688
mkdir -p $OUT; rm -f $OUT/host_*.png $OUT/guest_*.png $OUT/code.txt
$GODOT --headless --path "$GAME" -s res://server/server_main.gd -- --port $PORT >/tmp/room_server.log 2>&1 & SV=$!
trap 'kill $SV 2>/dev/null' EXIT
sleep 1.5
ARGS="--server=ws://127.0.0.1:$PORT --device=touch --lang=ja --out=$OUT --code-file=$OUT/code.txt"
RUN() { timeout 240 xvfb-run -a -s "-screen 0 1760x1760x24" $GODOT --path "$GAME" --rendering-driver opengl3 --resolution $RES res://tests/title_shot.tscn -- "$@"; }
RUN --role=host --auto=shot --shot-battle=$OUT/host_battle.png --shot-battle-sec=3 $ARGS >/tmp/room_host.log 2>&1 & H=$!
for i in $(seq 300); do [ -s $OUT/code.txt ] && break; sleep 0.2; done
RUN --role=guest --room="$(cat $OUT/code.txt 2>/dev/null)" --auto=link --shot-battle=$OUT/guest_battle.png --shot-battle-sec=3 $ARGS >/tmp/room_guest.log 2>&1
wait $H
OK=0; NG=0
chk() { if eval "$1"; then OK=$((OK+1)); else NG=$((NG+1)); echo "NG: $2"; fi; }
chk "grep -q 'ROOM SHOT LOBBY seat 0' /tmp/room_host.log" "作る人がタイトルから直接 部屋を作って待ち合いに入った"
chk "grep -q 'ROOM SHOT LOBBY seat 1' /tmp/room_guest.log" "リンクで来た人がタップだけで部屋に入った"
chk "grep -q 'ROOM SHOT LOOKS \[2, 3\]' /tmp/room_host.log" "2 人の見た目が相手に届いた"
chk "grep -q 'ROOM SHOT BATTLE looks \[2, 3\]' /tmp/room_host.log && grep -q 'ROOM SHOT BATTLE looks \[2, 3\]' /tmp/room_guest.log" "戦いの盤に選んだ見た目が入った(2 人とも)"
chk "[ -s $OUT/host_battle.png ] && [ -s $OUT/guest_title.png ]" "絵を撮った"
python3 - "$OUT" <<'PY'
import sys, os
from PIL import Image, ImageDraw
out = sys.argv[1]
names = [("host_title", "タイトル(4 つ)"), ("host_created", "作った(1 人・リンク)"), ("host_both", "2 人そろった"), ("host_look", "見た目を選んだ"),
         ("guest_title", "リンクで来た:タップ"), ("guest_lobby", "タップだけで入った"), ("host_battle", "戦い(作った人)"), ("guest_battle", "戦い(入った人)")]
cw = 600; ims = []
for n, label in names:
    p = f"{out}/{n}.png"
    if os.path.exists(p):
        im = Image.open(p).convert("RGB"); ims.append((label + " " + n, im.resize((cw, int(im.height * cw / im.width)))))
if ims:
    h = ims[0][1].height + 22
    sh = Image.new("RGB", (cw * 2, h * ((len(ims) + 1) // 2)), (20, 20, 24)); d = ImageDraw.Draw(sh)
    for i, (t, im) in enumerate(ims):
        x, y = (i % 2) * cw, (i // 2) * h
        sh.paste(im, (x, y + 22)); d.text((x + 6, y + 4), t, fill=(230, 220, 200))
    sh.save(f"{out}/sheet.png"); print("一覧", f"{out}/sheet.png")
PY
echo "OK $OK・NG $NG"
[ $NG -eq 0 ]
