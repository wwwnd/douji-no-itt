#!/usr/bin/env bash
# 起動のロゴの動画を スマホ(19.5:9)と PC(16:9・16:10・21:9)の大きさで撮る(tests/logo_shot.gd)。
#   bash tools/logo_shots.sh [頭(/tmp/room/logo_)]  → <頭><大きさ>.png と並べた <頭>sheet.png。「OK n・NG m」(動画が画面いっぱいで、縦横の比が 16:9 のまま)
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
GAME="$(cd "$(dirname "$0")/../game" && pwd)"
P=${1:-/tmp/room/logo_}; mkdir -p "$(dirname "$P")"
OK=0; NG=0
for S in 1688x780 1920x1080 1440x900 2560x1080; do
  W=${S%x*}; H=${S#*x}
  L=$(timeout 60 xvfb-run -a -s "-screen 0 $((W+64))x$((H+64))x24" $GODOT --path "$GAME" --rendering-driver opengl3 --resolution $S res://tests/logo_shot.tscn -- --out=$P$S.png --sec=${SEC:-5} 2>&1 | grep "LOGO RECT")
  echo "$S $L"
  if python3 - "$L" <<'PY'
import re, sys
n = [float(x) for x in re.findall(r"-?[\d.]+", sys.argv[1])]
x, y, w, h, vw, vh = n[:6]
cover = x <= 0.5 and y <= 0.5 and x + w >= vw - 0.5 and y + h >= vh - 0.5
ratio = abs(w / h - 16 / 9) < 0.01
print(f"  画面いっぱい {cover}・16:9 のまま {ratio}(w/h = {w / h:.3f})")
sys.exit(0 if cover and ratio else 1)
PY
  then OK=$((OK+1)); else NG=$((NG+1)); echo "NG: $S"; fi
done
python3 - "$P" <<'PY'
import sys, os
from PIL import Image, ImageDraw
p = sys.argv[1]; cw = 640; ims = []
for s in ["1688x780", "1920x1080", "1440x900", "2560x1080"]:
    if os.path.exists(f"{p}{s}.png"):
        im = Image.open(f"{p}{s}.png").convert("RGB"); ims.append((s, im.resize((cw, int(im.height * cw / im.width)))))
H = sum(i.height + 20 for _, i in ims); sh = Image.new("RGB", (cw, H), (60, 20, 60)); d = ImageDraw.Draw(sh); y = 0
for s, im in ims:
    d.text((4, y + 3), s, fill=(255, 255, 255)); sh.paste(im, (0, y + 20)); y += im.height + 20
sh.save(f"{p}sheet.png"); print("一覧", f"{p}sheet.png")
PY
echo "OK $OK・NG $NG"
[ $NG -eq 0 ]
