#!/usr/bin/env bash
# 画面の点検:部屋の画面と戦いの画面を iPhone の 3 つの大きさ(844×390・812×375・926×428 pt)で開き、
# 押せる物(44 pt 以上・安全な場所の内・間 8 pt 以上。傾けた扇の札は 4 すみで)・盤のマス(手前の列と扇のすき間)・字の大きさ・色の差・
# 相棒の札と糸・残り秒の知らせ・画面のふち(自分が受けたときだけ)・設定の画面(3 つのタブ)を数字で見て、画面を撮る(2 倍の大きさ)。
# 戦いの画面は 字の大きさ「小」と「大」の 2 回。
# 撮った画面:/tmp/ui_<大きさ>_<画面>.png と 一覧 /tmp/ui_sheet.png。最後に「OK n・NG m」。
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
GAME="$(cd "$(dirname "$0")/../game" && pwd)"
OUT=${OUT:-/tmp}
TOK=0; TNG=0; CODE=0
for S in ${SIZES:-844x390 812x375 926x428}; do
  W=${S%x*}; H=${S#*x}
  LOG=/tmp/ui_check_$S.log
  timeout 120 xvfb-run -a -s "-screen 0 2000x1000x24" $GODOT --path "$GAME" --rendering-driver opengl3 \
    --resolution $((W*2))x$((H*2)) res://tests/ui_check.tscn -- --pt=$S --out=$OUT >"$LOG" 2>&1 || CODE=1
  grep -E "^(NG|画面|盤のマス\(pt\))" "$LOG"
  L=$(grep -E "^OK [0-9]+・NG [0-9]+" "$LOG" | tail -1)
  [ -z "$L" ] && { echo "[$S] 最後まで動かなかった($LOG)"; TNG=$((TNG+1)); CODE=1; continue; }
  echo "[$S] $L"
  TOK=$((TOK + $(echo "$L" | sed -E 's/OK ([0-9]+).*/\1/'))); TNG=$((TNG + $(echo "$L" | sed -E 's/.*NG ([0-9]+)/\1/')))
done
python3 - "$OUT" <<'PY'
import sys
from PIL import Image, ImageDraw
out = sys.argv[1]; sizes = ["844x390", "812x375", "926x428"]; shots = ["room", "room_keypad", "battle", "battle_pick", "battle_partner", "battle_large", "result", "wait", "settings_play"]
cw = 360
ims = [[Image.open(f"{out}/ui_{s}_{n}.png") for n in shots] for s in sizes]
rows = [[im.resize((cw, int(im.height * cw / im.width))) for im in r] for r in ims]
H = sum(max(i.height for i in r) + 24 for r in rows)
sheet = Image.new("RGB", (cw * len(shots), H), (20, 20, 24)); d = ImageDraw.Draw(sheet); y = 0
for s, r in zip(sizes, rows):
    d.text((6, y + 5), s + " pt", fill=(230, 220, 200)); y += 24
    for k, im in enumerate(r): sheet.paste(im, (k * cw, y))
    y += max(i.height for i in r)
sheet.save(f"{out}/ui_sheet.png"); print(f"一覧 {out}/ui_sheet.png")
PY
echo "OK $TOK・NG $TNG"
[ $TNG -gt 0 ] && CODE=1
exit $CODE
