#!/usr/bin/env bash
# 画面の点検:部屋の画面と戦いの画面を
#   iPhone の 3 つの大きさ(844×390・812×375・926×428 pt。タッチの端末として)と
#   パソコンの 5 つの大きさ(1280×720・1920×1080(16:9)・1440×900・1280×800(16:10)・2560×1080(21:9) px。タッチなし)で開き、
# 押せる物(iPhone 44 pt・パソコン 32 px 以上・安全な場所の内・間 8 以上。傾けた扇の札は 4 すみで)・盤のマス(手前の列と扇のすき間)・字の大きさ
# (iPhone 11 pt・パソコン 12 px 以上。px は縦 720 の基準)・色の差・相棒の札と糸・残り秒の知らせ・画面のふち・タイトル(部屋を作る・部屋に入る・設定・終了)・部屋(あいことば・待ち合いの見た目・秒・スタート・招待のリンク)・設定の画面(1 枚)・
# 縦に細い窓の「横長にしてください」、パソコンはキーボード(1〜5・WASD・Space・Enter・Backspace)とマウス(乗った・右クリック・ホイール)を数字で見て、画面を撮る。
# 戦いの画面は 字の大きさ「小」と「大」の 2 回。iPhone の大きさでは 1・2 章の全部の戦いで奥の敵の頭が見切れないか(enemy_top_check)と はじめの話(story_shot)も。
# 撮った画面:/tmp/ui_<大きさ>_<画面>.png(パソコンは ui_pc<大きさ>_…)と 一覧 /tmp/ui_sheet.png・/tmp/ui_sheet_pc.png。最後に「OK n・NG m」。
# 一部だけ:SIZES="844x390" PCSIZES="1280x720" bash tools/test_ui.sh(どちらかを空にすると飛ばす)
set -u
GODOT=${GODOT:-~/.tools/godot/godot}
GAME="$(cd "$(dirname "$0")/../game" && pwd)"
OUT=${OUT:-/tmp}
TOK=0; TNG=0; CODE=0
one() {  # $1 = 名前  $2 = 窓の大きさ  $3 = 引数  $4 = 場面(ふだん ui_check)
  local SCN=${4:-ui_check}
  local LOG=/tmp/${SCN}_$1.log W=${2%x*} H=${2#*x}
  timeout 300 xvfb-run -a -s "-screen 0 $((W+64))x$((H+64))x24" $GODOT --path "$GAME" --rendering-driver opengl3 \
    --resolution $2 res://tests/$SCN.tscn -- $3 --out=$OUT >"$LOG" 2>&1 || CODE=1
  grep -E "^(NG|画面|盤のマス)" "$LOG" | sort -u
  local L=$(grep -E "^OK [0-9]+・NG [0-9]+" "$LOG" | tail -1)
  [ -z "$L" ] && { echo "[$1] 最後まで動かなかった($LOG)"; TNG=$((TNG+1)); CODE=1; return; }
  echo "[$1] $L"
  TOK=$((TOK + $(echo "$L" | sed -E 's/OK ([0-9]+).*/\1/'))); TNG=$((TNG + $(echo "$L" | sed -E 's/.*NG ([0-9]+)/\1/')))
}
SIZES=${SIZES-844x390 812x375 926x428}
PCSIZES=${PCSIZES-1280x720 1920x1080 1440x900 1280x800 2560x1080}
for S in $SIZES; do W=${S%x*}; H=${S#*x}; one "$S" "$((W*2))x$((H*2))" "--pt=$S"; done
# 奥の敵の頭が見切れないか(1・2 章の全部の戦い。tests/enemy_top_check.gd)
for S in $SIZES; do W=${S%x*}; H=${S#*x}; one "head$S" "$((W*2))x$((H*2))" "--pt=$S" enemy_top_check; done
# はじめの話(黒地に 1 行ずつ・とばす 44 pt・最後でゲームへ。tests/story_shot.gd → /tmp/story/prologue.png)
LOG=/tmp/story_shot.log
timeout 120 xvfb-run -a $GODOT --path "$GAME" --rendering-driver opengl3 --resolution 1688x780 res://tests/story_shot.tscn -- --out=/tmp/story >"$LOG" 2>&1 || CODE=1
grep -E "^NG" "$LOG"
if grep -q "STORY SHOT OK" "$LOG"; then echo "[はじめの話] OK"; TOK=$((TOK+1)); else echo "[はじめの話] NG($LOG)"; TNG=$((TNG+1)); fi
for S in $PCSIZES; do one "pc$S" "$S" "--px=$S"; done
python3 - "$OUT" "$SIZES" "$PCSIZES" <<'PY'
import sys, os
from PIL import Image, ImageDraw
out, sizes, pcs = sys.argv[1], sys.argv[2].split(), sys.argv[3].split()
def sheet(tags, shots, path, unit):
    if not tags: return
    cw = 360
    rows = []
    for s in tags:
        ims = [Image.open(f"{out}/ui_{s}_{n}.png") for n in shots if os.path.exists(f"{out}/ui_{s}_{n}.png")]
        rows.append((s, [im.resize((cw, int(im.height * cw / im.width))) for im in ims]))
    H = sum(max([i.height for i in r] + [1]) + 24 for _, r in rows)
    sh = Image.new("RGB", (cw * len(shots), H), (20, 20, 24)); d = ImageDraw.Draw(sh); y = 0
    for s, r in rows:
        d.text((6, y + 5), s + unit, fill=(230, 220, 200)); y += 24
        for k, im in enumerate(r): sh.paste(im, (k * cw, y))
        y += max([i.height for i in r] + [1])
    sh.save(path); print("一覧", path)
sheet(sizes, ["title", "room_keypad", "room_code", "room_both", "room_guest", "battle", "battle_pick", "battle_partner", "battle_large", "result", "wait", "settings", "narrow"], f"{out}/ui_sheet.png", " pt")
sheet(["pc" + s for s in pcs], ["title", "room_keypad", "room_both", "battle", "battle_pick", "pc_cursor", "pc_hover", "battle_large", "result", "settings", "narrow"], f"{out}/ui_sheet_pc.png", " px")
PY
echo "OK $TOK・NG $TNG"
[ $TNG -gt 0 ] && CODE=1
exit $CODE
