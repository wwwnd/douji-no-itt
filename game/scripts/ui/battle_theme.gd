extends RefCounted
class_name BattleTheme
## 部屋の画面・戦いの画面の UI の色・字の大きさ・すき間・置き方を、用途の名前で 1 か所に持つ(デザイントークン)。
## 画面のコード(scripts/room_screen.gd・scripts/battle/*.gd)には色や大きさの数字を直接書かず、ここの名前を使う。
## 大きさは pt(iPhone の点)で書き、px() で Godot の画面の数字(縦 720 の基準)に直す。
## 1 pt の px は、いちばん小さい iPhone mini(縦 375 pt)に合わせる:720 ÷ 375 = 1.92 → どの iPhone でも pt の数字以上になる。
## 色は 見た目.md の方向 A(くすんだ夕方の地・純白は使わず紙の色・暖かい色はランタンと「選んだ物」だけ)。

const BASE_H := 720.0
const MIN_SCREEN_H_PT := 375.0                  # いちばん小さい画面の縦(12・13 mini)
const PX_PER_PT := BASE_H / MIN_SCREEN_H_PT     # 1.92

static func px(pt: float) -> float:
	return ceilf(pt * PX_PER_PT - 0.001)

## 縦持ち:窓が縦長(横 ÷ 縦 が PORTRAIT_ASPECT より小さい)か。縦持ちでは基準が 720 × 1280 になり(scripts/ui/screen_shape.gd)、横 720 = いちばん細い iPhone の横 375 pt
const PORTRAIT_ASPECT := 1.2                   # これより横が短いと 横の並びでは盤と扇が入らない → 縦の並び
static func is_portrait() -> bool:
	var t := Engine.get_main_loop() as SceneTree
	if t == null or t.root == null: return false
	var s := Vector2(t.root.size)
	return s.x < s.y * PORTRAIT_ASPECT   # 切り上げ(どの画面でも pt の数字を下回らない)

# ---- 安全な場所・指の決まり(pt) ----
const SAFE_SIDE_PT := 48.0       # 左右の切り欠き(47 pt。11・mini が未確認なので 1 足す)
const SAFE_BOTTOM_PT := 21.0     # 下のバー
const EDGE_PT := 4.0             # 安全な場所のさらに内のゆとり
const TAP_MIN_PT := 44.0         # 押せる物の最小(Apple)
const TAP_PT := 48.0             # 押せる物のふつう
const TAP_GAP_PT := 8.0          # 押せる物どうしの間
## パソコン(Device.pc():タッチなし)では切り欠きもバーも無いので、安全な場所はせまく(押す物を広く置ける)
const PC_SAFE_SIDE_PT := 4.0
const PC_SAFE_BOTTOM_PT := 4.0
## パソコンの決まり(game-ui-ux-rules・縦 720 の基準の px):押せる物 32 px・字 12 px 以上(1080p で 18 px)
const PC_TAP_MIN_PX := 32.0
const PC_FS_MIN_PX := 12.0

## 左右・下の安全な場所(ゆとり EDGE_PT こみ・px)。タッチの端末は iPhone の数字、パソコンはせまく
static func side_px() -> float:
	if is_portrait(): return px(PORTRAIT_SAFE_SIDE_PT + EDGE_PT)
	return px((SAFE_SIDE_PT if Device.touch() else PC_SAFE_SIDE_PT) + EDGE_PT)

static func bottom_px() -> float:
	if is_portrait(): return px(PORTRAIT_SAFE_BOTTOM_PT + EDGE_PT)
	return px((SAFE_BOTTOM_PT if Device.touch() else PC_SAFE_BOTTOM_PT) + EDGE_PT)

## 上の安全な場所(縦持ちだけ切り欠き。横持ちは HUD_TOP_PT だけ)
static func top_px() -> float:
	return px(PORTRAIT_SAFE_TOP_PT + EDGE_PT) if is_portrait() else 0.0

## 手札 1 枚の大きさ(px)。縦持ちは横いっぱいに 5 枚
static func card_px() -> Vector2:
	var c := PORTRAIT_CARD_PT if is_portrait() else CARD_PT
	return Vector2(px(c.x), px(c.y))

# ---- 縦持ち(2026-12-17。iPhone 12〜14 の縦 390 × 844 pt・アプリは上下のブラウザの帯なし) ----
const PORTRAIT_SAFE_TOP_PT := 50.0         # 上の切り欠き(12〜14 は 47。Dynamic Island の機種は 59)
const PORTRAIT_SAFE_SIDE_PT := 4.0         # 縦持ちは左右に切り欠きがない(基準の横 = いちばん細い 375 pt)
const PORTRAIT_SAFE_BOTTOM_PT := 30.0      # 下のバー(34。手前のゆとり EDGE_PT こみで 34)
const PORTRAIT_CARD_PT := Vector2(64, 86)  # 手札 1 枚(横 375 pt に 5 枚・間 8 pt。横持ちと同じ)
const PORTRAIT_TIMER_W_PT := 84.0          # 残り秒の札の幅(自分とメニューの間)
const PORTRAIT_ROW_GAP_PT := 8.0           # 上の帯・知らせ・盤・手札・ボタンの段の間

# ---- 字の大きさ(pt。px() で直して使う) ----
const FS_SMALL_PT := 11.0        # いちばん小さい字(補足)
const FS_BODY_PT := 13.0         # 本文・数字
const FS_CONTROL_PT := 14.0      # ボタンの字
const FS_HEAD_PT := 17.0         # 見出し
const FS_CARD_NAME_PT := 17.0    # 札の名前(64 pt の札に 3 字。字の大きさ「大」でも FS_CARD_NAME_MAX_PT まで)
const FS_CARD_NAME_MAX_PT := 18.5
const FS_BIG_PT := 26.0          # 大きな数字(あいことば・残り秒)

# ---- 戦いの画面の置き方(pt)— 案 2「タロットの扇」(docs/設計図/画面とボタン.md) ----
const HUD_TOP_PT := 6.0          # 上の帯(自分・残り秒・相棒)の上のすき間
const FACE_PT := 30.0            # 上の顔の四角(自分。相棒は FACE_MATE_PT)
const FACE_MATE_PT := 26.0
const HP_BAR_PT := Vector2(104, 6)     # 自分の HP の棒(相棒は 0.7 倍)
const LANTERN_PT := 12.0         # エネルギーの金のひし形 1 つ(作者 2026-12-17 ハイブランドの見本から)
const ENERGY_GAP_PT := 3.0       # ひし形どうしの間
const C_ENERGY := Color(0.79, 0.64, 0.37)        # 灯っている(ランタンの金・ぬり)
const C_ENERGY_OFF := Color(0.79, 0.64, 0.37, 0.55)   # 使った(輪郭だけ)
const TIMER_BAR_PT := Vector2(120, 4)  # 残り秒のろうそくの棒
const TOP_PLATE_PAD_PT := 4.0    # 残り秒・「ターン n」の字の下地のゆとり(奥の敵の頭が字にかかっても読める)
## 左上の練習の欄(話してみよう・見える物・相棒に聞く物):墨の地に細い金の線・上のふちに小さな英字の題「LESSON」(線を切って載せる)・
## 話してみようの下に金の細い線(作者 2026-12-17。字は ふつうのフォントのまま。下の「いまやること」に重ならない高さ)
const LESSON_PAD_PT := Vector2(9, 6)    # 字と線のあいだ(左右・上下)
const LESSON_HEAD_PT := 7.0             # 題の英字の大きさ(飾り。中身は下の日本語で読める)
const LESSON_HEAD_SPACING := 0.3        # 題の英字の字間(字の大きさに対して)
const LESSON_HEAD_PAD_PT := 3.0         # 題の左右の地(上のふちの線を切る幅)
const LESSON_RULE_GAP_PT := 3.0         # 金の細い線の上下のすき間
const C_LESSON_BG := Color(0.094, 0.086, 0.125, 0.80)   # 地(墨)
const C_LESSON_HEAD_BG := Color(0.094, 0.086, 0.125, 0.96)   # 題の地(ふちの線を隠す)
const C_LESSON_LINE := Color(0.79, 0.64, 0.37, 0.7)     # ふちと区切りの細い線(ランタンの金)
const C_LESSON_HEAD := Color(0.79, 0.64, 0.37)          # 題の英字
static func lesson_box() -> StyleBoxFlat:
	var x := StyleBoxFlat.new(); x.bg_color = C_LESSON_BG; x.border_color = C_LESSON_LINE
	x.set_border_width_all(1); x.anti_aliasing = false
	return x
static func lesson_head_box() -> StyleBoxFlat:
	var x := StyleBoxFlat.new(); x.bg_color = C_LESSON_HEAD_BG
	x.content_margin_left = px(LESSON_HEAD_PAD_PT); x.content_margin_right = px(LESSON_HEAD_PAD_PT)
	return x
const BOARD_TOP_PT := 42.0       # 盤の置き場所の上(残り秒の棒の下)
const BOARD_HEAD_TOP_PT := 8.0   # 奥の敵の頭の上の端は ここより下(画面の上で見切れない)
const BOARD_HEAD_GAP_PT := 2.0   # 上の帯の物の真下に来る頭は、その物の下から このすき間をあける
const BOARD_FAN_GAP_PT := 8.0    # 盤の手前のふちと扇の上のすき間(マスを選ぶあいだ)
const CARD_PT := Vector2(64, 86) # 手札 1 枚
const CARD_COST_PT := 15.0       # 手札の力の丸の行の高さ(丸は 8 割。作者「もう一回り小さく」)
## 上の真ん中の力の丸:墨の丸に細い金の線・紙の色の太いゴシックの数字(1 が見分けやすい)。札の絵の上のふちで切った半円(下は絵に沈む)。
## 数字は字の形(インク)の まん中を、見えている半円の重心に合わせる(作者 2026-12-17「半円のなかに綺麗に収まる」・12-21「上下左右で中央に見える」)
const CARD_COIN_R := 0.58          # 半径(行の高さに対して)
const CARD_COIN_SHOW := 0.62       # 見える高さ(直径に対して。残りは絵のうしろ)
const CARD_COIN_SHADOW := 0.12     # 落ちる影のずれ(半径に対して。下へ)
const CARD_COIN_RIM := 0.06        # 金の線の太さ(半径に対して。1 px より細くしない)
const CARD_COIN_FS := 0.95         # 数字の大きさ(半径に対して)
const FONT_COIN := "res://fonts/MPLUS1p-Bold.ttf"   # 力の丸の数字(言葉の設定によらず この字)
## FONT_COIN の数字 0〜9 の字の形のまん中(字の大きさに対して):横 = 送り幅のまん中からのずれ(1 は左に寄っている)・縦 = 下の線からの高さ
const COIN_DIGIT_INK_X := [0.0, -0.068, -0.005, -0.004, -0.018, 0.003, 0.004, 0.004, 0.0, -0.004]
const COIN_DIGIT_INK_Y := 0.365
const C_COIN_FACE := Color(0.11, 0.10, 0.14)   # 丸の地(墨)
const C_COIN_RIM := Color(0.79, 0.64, 0.37)    # ふちの細い線(ランタンの金)
const C_COIN_SHADOW := Color(0.0, 0.0, 0.0, 0.4)    # 札に落ちる影
const C_COIN_DIGIT := Color(0.94, 0.91, 0.85)  # 丸の中の数字(紙の色)
const C_COIN_NUM := Color(1.0, 0.98, 0.92)     # 効きめのマークの右の数字(白に近い紙の色。ふちは C_INK)
static var _coin_font: Font
static func coin_font() -> Font:
	if _coin_font == null: _coin_font = load(FONT_COIN)
	return _coin_font
const CARD_BADGE_PT := 15.0        # 効きめのマークの絵(assets/ui/marks/<種類>.png)を描く四角。どのマークも同じ縮尺で、形のまん中が絵のまん中(作者 2026-12-16:前の 68%)
const CARD_BADGE_CX_PT := 9.5      # マークのまん中:札の左はしから(回復のマークが手本。マークも数字も札のふちにかけない)
const CARD_BADGE_CY_PT := 9.5      # マークのまん中:札の下はしから
const CARD_BADGE_NUM_X_PT := 16.5  # マークの右の数字の左はし:札の左はしから(7 種類とも同じ位置)
const CARD_BADGE_NUM_PT := 13.5    # マークの右の数字の大きさ(3 字以上は小さくする)
const CARD_HOLD_SEC := 0.45        # 札を長押しして説明を出すまでの秒(パソコンは右クリックでも。作者 2026-12-15「長押しでいつでも詳細」)
const CARD_HOLD_SLIP_PT := 10.0    # 長押しのあいだに指がこれより動いたら取りやめ
const CARD_FRAME_DARK := 0.35      # 札のふち = マークの色を黒に寄せた濃く深い色(作者 2026-12-16。0 = マークと同じ色)
const C_CARD_FRAME_BASE := Color(0.63, 0.545, 0.40)   # 札の台の絵(ui_card_normal.png)のふちの金の色。これで割って、ふちを ねらいの色に染める
const C_BADGE := {                 # 効きめのマークの色(作者:移動 = 青・ダメージ = 赤・守り = 黄・回復 = 緑。守りと消すは色相を離す 2026-12-16)
	"move": Color(0.36, 0.58, 0.92), "attack": Color(0.88, 0.26, 0.22), "guard": Color(0.96, 0.835, 0.30),
	"guard_all": Color(0.96, 0.835, 0.30), "heal": Color(0.36, 0.78, 0.42), "shift": Color(0.66, 0.48, 0.88),
	"clear": Color(0.98, 0.525, 0.28), "swap": Color(0.36, 0.78, 0.82)}
const CARD_GAP_PT := 8.0         # 扇の札どうしの間(押せる物の間 8 pt)
const CARD_TILT_DEG := 2.0       # 扇:1 枚ずつ傾ける角度
const CARD_ARC_PT := 1.5         # 扇:まん中から 1 枚はなれるごとに下げる
const CARD_LIFT_PT := 14.0       # 選んだ札を上げる
const FAN_PICK_DROP_PT := 46.0   # マスを選ぶあいだ扇を下げる(手前の列を押しやすく。札は押せない・↶ でやめる)
const FAN_PICK_ALPHA := 0.6      # そのときの扇のうすさ
const FAN_WAIT_ALPHA := 0.45     # 決定のあと残りの手札のうすさ(押せない)
const KIND_ICON_PT := 14.0       # 札の種類の印(足あと・ランタン・光の線・針)
const DECIDE_PT := Vector2(80, 56)     # 右下のはし。決めたあとは「取り消す」
const SIDE_BTN_PT := 48.0        # 左下(↶ 戻す・山札)
const MENU_BTN_PT := Vector2(64, 48)   # 右上のメニュー
const FLOAT_RISE_PT := 22.0      # 数字が浮かぶ高さ
const FS_FLOAT_PT := 22.0        # 頭の上のダメージの数
const THREAD_DOT_PT := 2.0       # 点線の糸:点の大きさと間(pt)
const THREAD_GAP_PT := 4.0
const INTENT_MARK_PT := 13.0     # 予告のマスに置く敵の形の印(色覚:色でなく形で分ける)
const INTENT_MARK_AT := Vector3(0.27, 0.0, 0.28)   # 印を置く所(マスのまん中から。右手前のすみ:立つ人形・敵の顔に重ねない。左手前は受けるダメージの札)
const HIT_EDGE_FRAC := 0.08      # 自分が受けたとき:画面のふちの幅(画面に対して)
const HIT_EDGE_A := 0.25         # その強さ
const HIT_EDGE_SEC := 0.3
const HIT_EDGE_MAX_PER_SEC := 2  # 1 秒に何回まで
const TIMER_WARN := [10, 5]      # 残り秒の知らせ(字と小さな動き。点滅させない)
const TIMER_WARN_SCALE := 1.2
const TIMEOUT_NOTE_SEC := 2.0    # 0 秒「時間切れ」を出す秒
const BANNER_SEC := 0.8          # 「ターン n」の知らせ(上の残り秒の下)
# ---- パソコン:マウスとキーボード(Device.pc() のときだけ) ----
const HOVER_LIFT_PT := 6.0       # マウスが乗った札を少し上げる(選んだ札は CARD_LIFT_PT)
const KEY_CURSOR_W_PT := 3.0     # キー・マウスで選んでいるマスの枠の太さ
const KEY_HINT_GAP_PT := 6.0     # キーの案内と決定のボタンのすき間
const KEY_HINT_W_PT := 96.0      # キーの案内の幅(決定の列。1 行 1 つ)
## 札を選ぶキー(1〜5)・マスを動かすキー(矢印と WASD)・決めるキー。物理キー(配列によらない)
const KEYS_CARD := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
const KEYS_CARD_KP := [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5]
const KEYS_DIR := {KEY_UP: Vector2i.UP, KEY_W: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_S: Vector2i.DOWN,
	KEY_LEFT: Vector2i.LEFT, KEY_A: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_D: Vector2i.RIGHT}

## 字の大きさの設定(Gfx.settings.text_size)。小 = いまの大きさ。中・大 は字だけを大きくする
const TEXT_SIZES := {"small": 1.0, "mid": 1.15, "large": 1.3}
static var font_scale := 1.0

static func use_text_size(key: String) -> void:
	font_scale = TEXT_SIZES.get(key, 1.0)

## 字の大きさ(pt → px。字の大きさの設定をかける)
static func fs(pt: float) -> int:
	return int(px(pt * font_scale))

## 字の大きさ(上限つき:狭い所の字)
static func fs_cap(pt: float, max_pt: float) -> int:
	return int(px(minf(pt * font_scale, max_pt)))

## 字の大きさの設定が変わったとき、label()/button() で作った字を全部作り直す
static func refont(root: Node) -> void:
	for n in root.find_children("*", "Control", true, false) + [root]:
		if n.has_meta("fs_max_pt"): n.add_theme_font_size_override("font_size", fs_cap(n.get_meta("fs_pt"), n.get_meta("fs_max_pt")))
		elif n.has_meta("fs_pt"): n.add_theme_font_size_override("font_size", fs(n.get_meta("fs_pt")))

# ---- 部屋の画面(pt) ----
const KEY_PT := 56.0             # 数字のボタン
const KEY_GAP_PT := 10.0
const ROOM_BTN_PT := Vector2(220, 56)   # 「部屋を作る」「あいことばで入る」(タイトルの「あそぶ」「設定」も同じ大きさ)
const ROOM_BTN_GAP_PT := 12.0           # その 2 つの間
const TURN_SEG_PT := Vector2(64, 48)    # 部屋を作る人の「1 ターン 20・30・45 秒」の 1 つ
const DIGIT_BOX_PT := Vector2(46, 60)   # あいことばの 1 けた(打つとき)
const CODE_BOX_PT := Vector2(66, 86)    # 作ったあいことばの 1 けた(相棒に伝える。大きく)
const FS_CODE_PT := 46.0                # その字
const WINDOW_BTN_PT := Vector2(150, 56) # 大きな札の窓のボタン(勝ち負け・まつ・わかった)
const TITLE_BTN_PT := Vector2(200, 56)  # タイトルの 4 つ(右下:部屋を作る・部屋に入る/左下:設定・終了。両手の親指)
const ROOM_PORTRAIT_TOP_K := 0.15      # 縦持ちの部屋の画面の上(画面に対して)。よけた題字(boot/title_world_config.gd の TITLE_DOCK_UV)の下
const TITLE_NAME_Y := 0.27              # タイトルの題字のまん中の高さ(画面に対して。下のボタンと重ならない上の方)
const ROOM_SETTLE_FRAMES := 3          # 部屋の画面を作ったあと、動き出す前に待つフレーム(右下に「通信中…」。字や枠の組み立てをここで済ませ、題字の動きが なめらかに出る)
const ROOM_IN_SEC := 0.3               # そのあと 部屋の画面が浮かぶ秒
const ROOM_TOP_PT := 14.0               # 部屋の画面の上のすき間
const ROOM_GAP_PT := 10.0               # 部屋の画面のかたまりの間
const LOOK_BIG_PT := Vector2(112, 140)  # 自分の見た目の大きな絵(1 体ずつ。左右の矢印で切りかえ:作者 2026-12-15「1 体を大きく見せるために矢印で」)
const LOOK_ARROW_PT := Vector2(44, 64)  # その左右の矢印
const LOOK_MATE_PT := Vector2(40, 50)   # 相棒の選んだ見た目の小さな絵
const LOOK_MATE_W_PT := 96.0            # 相棒の絵と字の はば(大きな絵の左)
const C_LOOK_BG := Color(0.80, 0.76, 0.68)     # 大きな絵の地(明るい紙の色。人形の色が分かるように:作者「色あいが暗くてキャラの良さ伝わんない」)
const C_LOOK_BORDER := Color(0.93, 0.66, 0.32) # その縁(ランタンの色)
const LINK_BTN_PT := Vector2(200, 48)   # 「招待のリンクをコピー」

# ---- 動き(秒) ----
const EV_MOVE := 0.35
const EV_HIT := 0.45
const EV_SHORT := 0.25
const EV_MAX := 0.6              # 1 つのできごとの見せる時間の上限
const FLOAT_SEC := 0.55
const NOTE_SEC := 2.5            # 勝ち負けのあと「相棒が出た」を見せてから部屋の画面へ

# ---- はじめの話(scripts/ui/prologue.gd・黒地に 1 行ずつ) ----
const PROLOGUE_FS_PT := 17.0            # 話の字
const PROLOGUE_LINE_GAP_PT := 10.0      # 行の間
const PROLOGUE_FADE_SEC := 1.4          # 1 行が浮かぶ秒(動きを減らす:すぐ)
const PROLOGUE_RISE_PT := 6.0           # 浮かぶときに上がる量
const PROLOGUE_SKIP_PT := Vector2(88, 44)   # 右下の「とばす」

# ---- 会話の窓(scripts/ui/talk_box.gd・はじめの話・章の終わり・部屋の思い出) ----
const TALK_FS_PT := 15.0                # 会話の字
const TALK_NAME_FS_PT := 13.0           # 話す人の名前
const TALK_BOX_H_PT := 96.0             # 窓の高さ(下に置く)
const TALK_CPS := 22.0                  # 1 秒に出る字の数
const TALK_STOP_SEC := {"、": 0.12, "。": 0.28, "!": 0.28, "?": 0.28, "！": 0.28, "？": 0.28, "…": 0.2}   # この字のあと少し止まる
const C_TALK_BOX := Color(0.06, 0.05, 0.09, 0.94)    # 窓の地
const C_TALK_BORDER := Color(0.62, 0.56, 0.50)       # 窓の縁(古い紙の線)
const C_TALK_NAME := {"lanta": Color(0.96, 0.78, 0.48), "tsumugi": Color(0.62, 0.86, 0.88)}   # ランタ = ランタンの色・ツムギ = 相棒の札の色(名前の字もそえる)

# ---- 2 人の部屋(scripts/ui/nest_screen.gd) ----
const NEST_BTN_PT := Vector2(64, 48)    # 地図の右上「灯の間」(メニューの左)
## 飾る所(部屋の絵の中の割合 x・y = 品の足もと)。名前は rules/data/keepsake_data.gd の SPOTS
const NEST_SPOTS := {"shelf_l": Vector2(0.16, 0.30), "shelf_r": Vector2(0.34, 0.30), "window": Vector2(0.64, 0.40),
	"desk": Vector2(0.84, 0.60), "floor_l": Vector2(0.20, 0.90), "floor_r": Vector2(0.52, 0.90)}
const NEST_ITEM_PT := 58.0              # 品 1 つの大きさ(押せる所)
const C_NEST_WALL := Color(0.30, 0.25, 0.27)          # 壁(夕ぐれの部屋)
const C_NEST_WALL_LOW := Color(0.22, 0.18, 0.21)
const C_NEST_FLOOR := Color(0.36, 0.27, 0.22)         # 床(古い木)
const C_NEST_WOOD := Color(0.48, 0.36, 0.26)          # 棚・机
const C_NEST_WINDOW := [Color(0.25, 0.20, 0.33), Color(0.78, 0.50, 0.38)]   # 窓の外(上・下:夕ぐれ)
const C_NEST_RUG := Color(0.40, 0.24, 0.26)           # じゅうたん
const C_NEST_SPOT := Color(1.0, 0.80, 0.50, 0.55)     # 置ける所の印(品を選んでいるとき)
const C_NEST_PICK := Color(1.0, 0.80, 0.50)           # 選んでいる品の縁
## 相棒ごとの記録(scripts/ui/nest_slots.gd):部屋の右上「記録」・窓の幅・行のボタン・下のボタン・うしろの暗さ
const NEST_SLOT_OPEN_PT := Vector2(72, 40)
const NEST_SLOT_W_PT := 560.0
const NEST_SLOT_BTN_PT := Vector2(80, 44)
const NEST_SLOT_LOW_BTN_PT := Vector2(150, 48)
const C_NEST_SLOT_DIM := Color(0, 0, 0, 0.55)
## 品の色(いまは画面で描く仮の絵。HAKO の型ができたら絵にかえる):[主, 2 つ目, 線]
const C_NEST_ITEM := {
	"yarn": [Color(0.78, 0.42, 0.46), Color(0.92, 0.62, 0.64), Color(0.20, 0.12, 0.14)],
	"crown": [Color(0.93, 0.84, 0.58), Color(0.86, 0.48, 0.36), Color(0.25, 0.20, 0.12)],
	"train": [Color(0.52, 0.62, 0.72), Color(0.74, 0.32, 0.26), Color(0.14, 0.16, 0.20)],
	"tin_doll": [Color(0.74, 0.76, 0.78), Color(0.74, 0.30, 0.26), Color(0.16, 0.16, 0.18)],
}

# ---- 呼び方(英語は i18n.gd) ----
const WORD_POWER := "エネルギー"  # カードに使う量。上の帯「エネルギー 3/3」と札の「エネルギー 1」の両方がこれ(英語 Energy。作者 2026-12-17「エネルギーって名前に」)

# ---- 色:字 ----
const C_TEXT := Color(0.93, 0.89, 0.80)        # ふつうの字(古い紙の色。純白は使わない)
const C_TEXT_SUB := Color(0.76, 0.73, 0.70)    # 補足の字
const C_TEXT_HI := Color(0.96, 0.93, 0.85)      # 乗った・選ばれているときの字
const C_TEXT_OFF := Color(0.55, 0.53, 0.55)    # 使えないボタンの字(3:1 以上)
const C_CARD_ART_OFF := Color(0.45, 0.45, 0.5)  # 力が足りない札の絵(暗く沈める)
const C_TEXT_WARM := Color(0.96, 0.78, 0.48)   # ランタンの色の字(選んだ物・決定)
const C_TEXT_BAD := Color(0.96, 0.62, 0.58)   # つながらない・負け・ダメージ
const C_TEXT_GOOD := Color(0.70, 0.90, 0.80)   # 守り・勝ち
const C_SHADOW := Color(0.02, 0.02, 0.05, 0.9) # 絵の上に乗る字の影
const C_PARTNER := Color(0.80, 0.80, 0.90, 0.75) # 相棒の名前・選んでいる札(うすく)
const C_ME_THREAD := Color(0.96, 0.76, 0.42)       # 自分の動く先への点線
const C_TIMER := Color(0.96, 0.76, 0.42)           # 残り秒のろうそくの棒
const C_TIMER_LOW := Color(0.92, 0.42, 0.36)       # 残り 10 秒から(字にも「あと n 秒」をそえる)
const C_BAR_BG := Color(0.03, 0.03, 0.06, 0.85)    # HP・残り秒の棒の溝
const C_HP_ME := Color(0.96, 0.66, 0.30)
const C_HP_MATE := Color(0.46, 0.72, 0.74)
const C_HIT_EDGE := Color(0.80, 0.16, 0.14)        # 自分が受けたときの画面のふち(強さは HIT_EDGE_A)
const C_DMG_TAG := Color(0.50, 0.10, 0.10, 0.95)   # 自分のマスに出る「受けるダメージ」の札の地
const C_ENEMY_TAG := Color(0.10, 0.07, 0.10, 0.92) # 敵の頭の上の HP の札の地

# ---- 色:下地 ----
const C_BAND := Color(0.05, 0.05, 0.09, 0.82)       # 上の帯・右の欄
const C_PANEL := Color(0.07, 0.065, 0.11, 0.94)     # 窓
const C_PANEL_BORDER := Color(0.42, 0.40, 0.48)
const C_DIM := Color(0.02, 0.02, 0.05, 0.70)        # 窓の後ろを暗く
const C_SCREEN_BG := Color(0.06, 0.055, 0.09)       # 部屋の画面の下地(タイトルの 3D の世界が無いとき)
const C_PROLOGUE_BG := Color(0.0, 0.0, 0.0)          # はじめの話の黒地
const C_RUN_PAPER_DARK := Color(0.07, 0.06, 0.07)     # 地図・ごほうび・店の下地(暗い古紙 shaders/run_paper.gdshader)の暗い所
const C_RUN_PAPER_LIGHT := Color(0.17, 0.14, 0.11)    # 同じ下地の明るい所(字の差はここではかる)
const RUN_ART := ["res://assets/ui/run_art/ch1.webp", "res://assets/ui/run_art/ch2.webp"]   # 章の絵(地図・ごほうび・店の下地。1 章 夕ぐれの野原・2 章 ブリキの町)
const RUN_ART_ASPECT := 1504.0 / 688.0                # 章の絵の横:縦
const RUN_ART_SHADE := 1.0                             # 章の絵にかける暗さ(1 = そのまま。作者 2026-12-15「何も設定してない初期状態の色合い」「全部そろえて」。字は TEXT_OUTLINE の ふちで読む)
const C_RUN_ART_TOP := Color(0.84, 0.73, 0.51)         # 章の絵のいちばん明るい所(夕日 × RUN_ART_SHADE)。この上の字は ふち(TEXT_OUTLINE)つき
const C_ROOM_VEIL := Color(0.03, 0.03, 0.06, 0.0)   # タイトルの世界の上に部屋を出すときの うす暗さ(0 = なし。作者 2026-12-15「何も設定してない初期状態の色合い」「全部そろえて」。字は ふちで読む)
const C_ROOM_VEIL_DEEP := Color(0.03, 0.03, 0.06, 0.0)    # あいことばを打つ・伝えるとき(0 = なし。前は 0.78)
const C_TEXT_OUTLINE := Color(0.03, 0.03, 0.06, 0.95)     # 絵の上に じかに乗る字の ふち(部屋・地図・ごほうび・店など。暗い幕の代わり)
const TEXT_OUTLINE_PT := 3.0

# ---- 色:押せる物(4 つの見た目:ふつう/乗った/押した/選ばれた/使えない) ----
const C_BTN := Color(0.17, 0.16, 0.22)
const C_BTN_BORDER := Color(0.46, 0.43, 0.52)
const C_BTN_HOVER := Color(0.24, 0.22, 0.30)
const C_BTN_HOVER_BORDER := Color(0.86, 0.80, 0.68)
const C_BTN_PRESS := Color(0.11, 0.10, 0.15)
const C_BTN_SEL := Color(0.30, 0.22, 0.15)          # 選ばれた(ランタンの色の地)
const C_BTN_SEL_BORDER := Color(1.0, 0.74, 0.40)
const C_BTN_OFF := Color(0.12, 0.12, 0.15)
const C_BTN_OFF_BORDER := Color(0.24, 0.23, 0.27)
const C_MAIN := Color(0.46, 0.27, 0.11)             # いちばん目立つボタン(決定)
const C_MAIN_BORDER := Color(1.0, 0.74, 0.40)
const C_MAIN_HOVER := Color(0.56, 0.34, 0.14)

# ---- 色:カードの種類の帯(字の「種類」もそえる。色だけで分けない) ----
const C_KIND := {
	"move": Color(0.36, 0.48, 0.62),    # 動く:くすんだ青
	"guard": Color(0.72, 0.56, 0.30),   # 守り:ランタン
	"shift": Color(0.56, 0.62, 0.70),   # 予告をずらす:うすい青灰(守りのランタンと分ける。印もそえる)
	"attack": Color(0.66, 0.30, 0.30),  # 攻撃:錆びた赤
	"swap": Color(0.36, 0.48, 0.62),    # 入れかわり:動くと同じ
	"heal": Color(0.40, 0.58, 0.44),    # ひと休み:くすんだ緑
	"guard_all": Color(0.72, 0.56, 0.30),
	"clear": Color(0.56, 0.62, 0.70),   # 灯台:予告をいじる(ずらすと同じ)
}

# ---- 色:盤のマスの印(3D の盤の上。色 + 模様 + 縁) ----
const C_INTENT := [Color(0.86, 0.30, 0.42), Color(0.95, 0.52, 0.22)]  # 敵 0・1 の予告(模様の向きも敵ごとに変える)
const INTENT_FILL_A := 0.48     # マスを あざやかにしたので 予告も濃く(作者 2026-12-15。前は 0.38)
const INTENT_STRIPE_A := 0.72   # 同じく(前は 0.55)
const C_PICK := Color(0.55, 0.85, 0.95)       # タップで選べるマス(縁が太い・模様なし)
const C_KEY_CURSOR := Color(0.96, 0.90, 0.70) # キー・マウスで選んでいるマスの枠(紙の色・黒い縁をそえる)
const PICK_FILL_A := 0.22
const C_PLAN := Color(1.0, 0.76, 0.42)        # 自分が動く先(ランタンの色・点の模様)
const C_PARTNER_PLAN := Color(0.80, 0.80, 0.92) # 相棒が動く先(うすい)
const C_ME := Color(1.0, 0.80, 0.50)          # 自分の人形の足もとの縁

# ---- 色:3D の空(色だけのグラデーション) ----
const C_SKY_TOP := Color(0.035, 0.045, 0.085)
const C_SKY_MID := Color(0.12, 0.10, 0.18)
const C_SKY_LOW := Color(0.33, 0.23, 0.21)

## 札の種類の印(色だけで分けない):move = 足あと・guard = ランタン・shift = 光の線・attack = 針(battle_screen.gd の KindIcon が描く)
const KIND_ICON := {"move": "foot", "guard": "lantern", "shift": "rays", "attack": "needle", "swap": "foot", "heal": "lantern",
	"guard_all": "lantern", "clear": "rays"}
## 予告のマスの敵ごとの形の印(色覚の 3 型でも分かる):敵 0 = 丸にしま「/」(影ねずみ)・敵 1 = 四角に格子「#」(錆びた兵隊)。
## 中の模様は盤の予告の模様(board_view の しま/格子)と同じ
const INTENT_SHAPE := ["circle", "grid"]
## 敵の種類ごとの形の印(rules/data の ENEMIES の shape):丸・四角・三角・ひし形・星・六角。中の線は mark(しま/格子)
const SHAPES := ["circle", "square", "triangle", "diamond", "star", "hex"]

# ---- 地図・ごほうび・休む・店・ふしぎの画面(scripts/run_screen.gd) ----
const MAP_NODE_PT := Vector2(64, 70)      # 地図のマス(タロットの小さな札。押せる物 44 pt 以上)
const OFFER_CARD_PT := Vector2(132, 176)  # ごほうび・店の札
const OFFER_GAP_PT := 14.0
const OFFER_SLOT_PT := Vector2(176, 260)  # ごほうび・店の札 1 枚の場所(上に手札と同じ札の顔・下に名前と説明・値段)の いちばん大きい
const OFFER_FACE_K := Vector2(1.0, 1.8)   # ごほうび・店の札の顔は 手札(CARD_PT)の この倍(x = いちばん小さい・y = いちばん大きい)
const LIST_FACE_K := Vector2(0.75, 1.25)  # 休む・店でけす の札の顔(並ぶ数で小さく)
const OFFER_TEXT_GAP_PT := 4.0            # 札の顔と下の字のすき間
const FS_OFFER_NAME_PT := 15.0            # ごほうび・店の札の下の名前(太字)
const RUN_BTN_PT := Vector2(160, 56)      # 下のボタン(飛ばす・OK・出る など)
const C_MAP_LINE := Color(0.62, 0.56, 0.50)        # 地図のマスをつなぐ線
const C_MAP_DONE := Color(0.32, 0.30, 0.36)        # 通ったマスの線
const C_TAG_ME := Color(1.0, 0.80, 0.50)           # 「あなた」の札(地図の選び)
const C_TAG_MATE := Color(0.62, 0.86, 0.88)        # 「相棒」の札
const NEW_CARD_PT := Vector2(250, 300)    # はじめての札の説明の窓

# ---- 色:タロットの大きな札(勝ち負け・つながらない・山札の窓) ----
const C_PAPER := Color(0.90, 0.86, 0.76)      # 札の紙
const C_INK := Color(0.13, 0.11, 0.14)        # 札の字と黒い枠
const C_INK_SUB := Color(0.32, 0.29, 0.32)    # 札の補足の字
const C_INK_BAD := Color(0.52, 0.14, 0.12)    # 札の上の悪い知らせ
const CARD_BORDER_PX := 4
const BIG_CARD_PT := Vector2(260, 300)        # 大きな札(窓)の大きさの上限
const BIG_CARD_BAND_PT := 44.0                # 札の下の題の帯
const NEW_FACE_K := 1.8                       # はじめての札の窓:左にそえる札の顔(手札の この倍・窓の高さまで)

## 字と下地の組(テストが 4.5:1 以上かをはかる。使えない字は 3:1)
const CONTRAST_PAIRS := [
	["C_TEXT", "C_BAND", 4.5], ["C_TEXT_SUB", "C_BAND", 4.5], ["C_TEXT_WARM", "C_BAND", 4.5],
	["C_TEXT_BAD", "C_BAND", 4.5], ["C_TEXT_GOOD", "C_BAND", 4.5], ["C_PARTNER", "C_BAND", 4.5],
	["C_TEXT", "C_PANEL", 4.5], ["C_TEXT_SUB", "C_PANEL", 4.5], ["C_TEXT_BAD", "C_PANEL", 4.5],
	["C_TEXT", "C_BTN", 4.5], ["C_TEXT_HI", "C_BTN_HOVER", 4.5], ["C_TEXT_HI", "C_BTN_PRESS", 4.5],
	["C_TEXT_HI", "C_BTN_SEL", 4.5], ["C_TEXT_OFF", "C_BTN_OFF", 3.0], ["C_TEXT_HI", "C_MAIN", 4.5],
	["C_TEXT_HI", "C_MAIN_HOVER", 4.5], ["C_TEXT", "C_SCREEN_BG", 4.5], ["C_TEXT_SUB", "C_SCREEN_BG", 4.5],
	["C_TEXT_BAD", "C_SCREEN_BG", 4.5], ["C_INK", "C_PAPER", 4.5], ["C_INK_SUB", "C_PAPER", 4.5],
	["C_INK_BAD", "C_PAPER", 4.5], ["C_TEXT_HI", "C_DMG_TAG", 4.5], ["C_TEXT", "C_ENEMY_TAG", 4.5],
	["C_TEXT_WARM", "C_ENEMY_TAG", 4.5], ["C_TIMER_LOW", "C_BAND", 3.0],
	["C_TEXT_SUB", "C_RUN_PAPER_LIGHT", 4.5], ["C_TEXT_OFF", "C_RUN_PAPER_LIGHT", 3.0],
	["C_TEXT_SUB", "C_RUN_ART_TOP", 4.5], ["C_TEXT_OFF", "C_RUN_ART_TOP", 3.0],
	["C_TEXT", "C_PROLOGUE_BG", 4.5], ["C_TEXT_SUB", "C_PROLOGUE_BG", 4.5],
]

## 色の差(WCAG)。半とうめいの下地は C_SCREEN_BG の上に重ねてはかる(いちばん明るい所では字に影がつく)
static func contrast(a: Color, b: Color) -> float:
	var bg := C_SCREEN_BG.lerp(Color(b, 1.0), b.a) if b.a < 1.0 else b
	var fg := bg.lerp(Color(a, 1.0), a.a) if a.a < 1.0 else a
	var la := _lum(fg); var lb := _lum(bg)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)

# ---- 部品 ----
static func label(t: String, size_pt: float, c: Color = C_TEXT, shadow := true) -> Label:
	var l := Label.new(); l.text = t
	var sz := fs(size_pt)
	l.set_meta("fs_pt", size_pt)
	l.add_theme_font_override("font", UiTheme.font_head() if size_pt >= FS_HEAD_PT else UiTheme.font())
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	if shadow:
		l.add_theme_color_override("font_shadow_color", C_SHADOW)
		l.add_theme_constant_override("shadow_offset_x", 2); l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## root の下の字(Label)に ふちをつける(絵の上に じかに乗る字を読めるように。暗い幕の代わり)
static func ink_outline(root: Node) -> void:
	for n in root.get_children():
		if n is Label:
			n.add_theme_color_override("font_outline_color", C_TEXT_OUTLINE)
			n.add_theme_constant_override("outline_size", int(round(px(TEXT_OUTLINE_PT))))
		ink_outline(n)

static func box(bg: Color, border: Color, w := 2, pad_pt := 6.0) -> StyleBoxFlat:
	var x := StyleBoxFlat.new(); x.bg_color = bg; x.border_color = border; x.set_border_width_all(w)
	x.set_corner_radius_all(int(px(3)))
	x.set_content_margin_all(px(pad_pt))
	return x

static func band_box() -> StyleBoxFlat:
	return box(C_BAND, Color(0, 0, 0, 0), 0, 4.0)

static func panel_box() -> StyleBox:   # 窓:HAKO の窓の枠の絵(無ければ平らな地)
	var sk := UiSkin.box("ui_panel", "normal", Vector2.ONE * px(12.0))
	return sk if sk != null else box(C_PANEL, C_PANEL_BORDER, 2, 12.0)

## 押せる物。ふつう/乗った/押した/選ばれた(toggle の押された)/使えない を全部作る
static func button(t: String, size_pt: Vector2 = Vector2(TAP_PT * 2, TAP_PT), main := false) -> Button:
	var b := Button.new(); b.text = t
	b.custom_minimum_size = Vector2(px(size_pt.x), px(size_pt.y))
	b.focus_mode = Control.FOCUS_NONE        # 指で使う画面(キーの枠は出さない。キーは画面ごとに決まった物だけ)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND   # パソコン:押せる物に乗ると指の形(乗った見た目は "hover")
	b.add_theme_font_override("font", UiTheme.font_head() if main else UiTheme.font())
	b.add_theme_font_size_override("font_size", fs(FS_CONTROL_PT)); b.set_meta("fs_pt", FS_CONTROL_PT)
	var bg := C_MAIN if main else C_BTN
	var edge := C_MAIN_BORDER if main else C_BTN_BORDER
	b.add_theme_stylebox_override("normal", box(bg, edge))
	b.add_theme_stylebox_override("hover", box(C_MAIN_HOVER if main else C_BTN_HOVER, C_BTN_HOVER_BORDER, 3))
	b.add_theme_stylebox_override("pressed", box(C_BTN_SEL if b.toggle_mode else C_BTN_PRESS, C_BTN_SEL_BORDER, 3))
	b.add_theme_stylebox_override("hover_pressed", box(C_BTN_PRESS, C_BTN_SEL_BORDER, 3))
	b.add_theme_stylebox_override("disabled", box(C_BTN_OFF, C_BTN_OFF_BORDER))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", C_TEXT_HI if main else C_TEXT)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, C_TEXT_HI)
	b.add_theme_color_override("font_disabled_color", C_TEXT_OFF)
	UiSkin.apply_button(b, "ui_plate_main" if main else "ui_plate", Vector2.ONE * px(6.0))   # HAKO の板の絵(無ければ上の平らな地)
	return b

## ボタンの日本語の上に 小さな英字を添える(作者 2026-12-17 タイトルのボタン「日本語の上に英語の文字が小さく出てるのはいい」)。
## 日本語のときだけ出す(英語のときはボタンの字が英語なので出さない)。字は ふつうのフォント・大文字・字間を広く
const BTN_CAPTION_PT := 7.0             # 英字の大きさ(飾り。中身は日本語で読める)
const BTN_CAPTION_SPACING := 0.3        # 字間(字の大きさに対して)
const BTN_CAPTION_GAP_PT := 1.0         # 英字と日本語のすき間
const C_BTN_CAPTION := Color(0.79, 0.64, 0.37)          # ふつうのボタン:ランタンの金
const C_BTN_CAPTION_MAIN := Color(1.0, 0.93, 0.80, 0.8) # ランタンの色のボタン:うすい紙の色(金だと地に沈む)
static func add_caption(b: Button, en: String, main := false) -> void:
	var cap := BtnCaption.new(); cap.text = en.to_upper()
	cap.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sz := fs(BTN_CAPTION_PT)
	var f := FontVariation.new(); f.base_font = UiTheme.font()
	f.spacing_glyph = int(sz * BTN_CAPTION_SPACING)
	cap.add_theme_font_override("font", f); cap.add_theme_font_size_override("font_size", sz)
	cap.add_theme_color_override("font_color", C_BTN_CAPTION_MAIN if main else C_BTN_CAPTION)
	b.add_child(cap)
	cap.setup(b, f.get_height(sz) + px(BTN_CAPTION_GAP_PT))

class BtnCaption extends Label:
	var _b: Button
	var _shift := 0.0     # 英字の行の高さ + すき間(日本語をその分 下へ)
	var _base := {}       # もとの下地(状態 → StyleBox)
	func setup(b: Button, shift: float) -> void:
		_b = b; _shift = shift
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			if b.has_theme_stylebox_override(st): _base[st] = b.get_theme_stylebox(st)
		_apply()
	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSLATION_CHANGED and _b != null: _apply()
	## 日本語のとき:英字を出し、日本語を下げる(英字 + すき間 + 日本語 の かたまりが ボタンのまん中)
	func _apply() -> void:
		var ja := TranslationServer.get_locale().begins_with("ja")
		visible = ja
		for st in _base:
			var sb: StyleBox = _base[st]
			if ja:
				sb = sb.duplicate(); sb.content_margin_top = sb.get_margin(SIDE_TOP) + _shift
			_b.add_theme_stylebox_override(st, sb)
		var fsz := _b.get_theme_font_size("font_size")
		var group := _shift + _b.get_theme_font("font").get_height(fsz)
		var h := _b.custom_minimum_size.y
		set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		offset_top = (h - group) * 0.5; offset_bottom = offset_top + _shift

## パソコンでは キーでも選べるボタンにする(タイトル・部屋・設定:矢印で移り Enter で押す)。キーの枠は「乗った」と同じ見た目。
## タッチの端末では枠を出さない(押したあとに枠が残ると「選ばれた」に見える)
static func keyable(b: Button) -> Button:
	if Device.touch(): return b
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), C_BTN_HOVER_BORDER, 3))
	return b

## 選ばれた見た目にする・戻す(カード・数字のボタンなど)
static func set_selected(b: Button, on: bool) -> void:
	if UiSkin.set_selected(b, on):
		b.add_theme_color_override("font_color", C_TEXT_HI if on else C_TEXT); return
	b.add_theme_stylebox_override("normal", box(C_BTN_SEL, C_BTN_SEL_BORDER, 4) if on else box(C_BTN, C_BTN_BORDER))
	b.add_theme_stylebox_override("hover", box(C_BTN_SEL, C_BTN_HOVER_BORDER, 4) if on else box(C_BTN_HOVER, C_BTN_HOVER_BORDER, 3))
	b.add_theme_color_override("font_color", C_TEXT_HI if on else C_TEXT)
