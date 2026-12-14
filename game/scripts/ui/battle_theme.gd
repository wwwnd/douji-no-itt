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
	return ceilf(pt * PX_PER_PT - 0.001)   # 切り上げ(どの画面でも pt の数字を下回らない)

# ---- 安全な場所・指の決まり(pt) ----
const SAFE_SIDE_PT := 48.0       # 左右の切り欠き(47 pt。11・mini が未確認なので 1 足す)
const SAFE_BOTTOM_PT := 21.0     # 下のバー
const EDGE_PT := 4.0             # 安全な場所のさらに内のゆとり
const TAP_MIN_PT := 44.0         # 押せる物の最小(Apple)
const TAP_PT := 48.0             # 押せる物のふつう
const TAP_GAP_PT := 8.0          # 押せる物どうしの間

# ---- 字の大きさ(pt。px() で直して使う) ----
const FS_SMALL_PT := 11.0        # いちばん小さい字(補足)
const FS_BODY_PT := 13.0         # 本文・数字
const FS_CONTROL_PT := 14.0      # ボタンの字
const FS_HEAD_PT := 17.0         # 見出し
const FS_BIG_PT := 26.0          # 大きな数字(あいことば・残り秒)
const FS_RESULT_PT := 40.0       # 勝ち負け

# ---- 戦いの画面の置き方(pt) ----
const BAND_H_PT := 26.0          # 上の帯(HP・力・残り秒・相棒)
const CARD_PT := Vector2(60, 84) # 手札 1 枚
const DECIDE_PT := Vector2(72, 56)
const SIDE_BTN_PT := 48.0        # 左下(取り消し・山札)
const BOARD_TILE_MIN_PT := 52.0  # 盤の 1 マスの目あて(手前と奥の平均)
const FLOAT_RISE_PT := 22.0      # 数字が浮かぶ高さ

# ---- 部屋の画面(pt) ----
const KEY_PT := 56.0             # 数字のボタン
const KEY_GAP_PT := 10.0
const ROOM_BTN_PT := Vector2(190, 56)   # 「部屋を作る」「あいことばで入る」
const DIGIT_BOX_PT := Vector2(46, 60)   # あいことばの 1 けた

# ---- 動き(秒) ----
const EV_MOVE := 0.35
const EV_HIT := 0.45
const EV_SHORT := 0.25
const EV_MAX := 0.6              # 1 つのできごとの見せる時間の上限
const FLOAT_SEC := 0.55
const NOTE_SEC := 2.5            # 勝ち負けのあと「相棒が出た」を見せてから部屋の画面へ

# ---- 呼び方(英語は i18n.gd) ----
const WORD_POWER := "力"         # カードに使う量。上の帯「力 3/3」と札の「力 1」の両方がこれ(英語 Power)

# ---- 色:字 ----
const C_TEXT := Color(0.93, 0.89, 0.80)        # ふつうの字(古い紙の色。純白は使わない)
const C_TEXT_SUB := Color(0.76, 0.73, 0.70)    # 補足の字
const C_TEXT_HI := Color(1.0, 0.95, 0.85)      # 乗った・選ばれているときの字
const C_TEXT_OFF := Color(0.55, 0.53, 0.55)    # 使えないボタンの字(3:1 以上)
const C_TEXT_WARM := Color(1.0, 0.78, 0.48)    # ランタンの色の字(選んだ物・決定)
const C_TEXT_BAD := Color(1.0, 0.62, 0.58)     # つながらない・負け・ダメージ
const C_TEXT_GOOD := Color(0.70, 0.90, 0.80)   # 守り・勝ち
const C_SHADOW := Color(0.02, 0.02, 0.05, 0.9) # 絵の上に乗る字の影
const C_PARTNER := Color(0.80, 0.80, 0.90, 0.75) # 相棒の選んでいる札(うすく)

# ---- 色:下地 ----
const C_BAND := Color(0.05, 0.05, 0.09, 0.82)       # 上の帯・右の欄
const C_PANEL := Color(0.07, 0.065, 0.11, 0.94)     # 窓
const C_PANEL_BORDER := Color(0.42, 0.40, 0.48)
const C_DIM := Color(0.02, 0.02, 0.05, 0.70)        # 窓の後ろを暗く
const C_SCREEN_BG := Color(0.06, 0.055, 0.09)       # 部屋の画面の下地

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
	"shift": Color(0.70, 0.66, 0.42),   # 予告をずらす:古い紙の黄
	"attack": Color(0.66, 0.30, 0.30),  # 攻撃:錆びた赤
}

# ---- 色:盤のマスの印(3D の盤の上。色 + 模様 + 縁) ----
const C_INTENT := [Color(0.86, 0.30, 0.42), Color(0.95, 0.52, 0.22)]  # 敵 0・1 の予告(模様の向きも敵ごとに変える)
const INTENT_FILL_A := 0.38
const INTENT_STRIPE_A := 0.55
const C_PICK := Color(0.55, 0.85, 0.95)       # タップで選べるマス(縁が太い・模様なし)
const PICK_FILL_A := 0.22
const C_PLAN := Color(1.0, 0.76, 0.42)        # 自分が動く先(ランタンの色・点の模様)
const C_PARTNER_PLAN := Color(0.80, 0.80, 0.92) # 相棒が動く先(うすい)
const C_ME := Color(1.0, 0.80, 0.50)          # 自分の人形の足もとの縁

# ---- 色:3D の空(色だけのグラデーション) ----
const C_SKY_TOP := Color(0.035, 0.045, 0.085)
const C_SKY_MID := Color(0.12, 0.10, 0.18)
const C_SKY_LOW := Color(0.33, 0.23, 0.21)

## 字と下地の組(テストが 4.5:1 以上かをはかる。使えない字は 3:1)
const CONTRAST_PAIRS := [
	["C_TEXT", "C_BAND", 4.5], ["C_TEXT_SUB", "C_BAND", 4.5], ["C_TEXT_WARM", "C_BAND", 4.5],
	["C_TEXT_BAD", "C_BAND", 4.5], ["C_TEXT_GOOD", "C_BAND", 4.5], ["C_PARTNER", "C_BAND", 4.5],
	["C_TEXT", "C_PANEL", 4.5], ["C_TEXT_SUB", "C_PANEL", 4.5], ["C_TEXT_BAD", "C_PANEL", 4.5],
	["C_TEXT", "C_BTN", 4.5], ["C_TEXT_HI", "C_BTN_HOVER", 4.5], ["C_TEXT_HI", "C_BTN_PRESS", 4.5],
	["C_TEXT_HI", "C_BTN_SEL", 4.5], ["C_TEXT_OFF", "C_BTN_OFF", 3.0], ["C_TEXT_HI", "C_MAIN", 4.5],
	["C_TEXT_HI", "C_MAIN_HOVER", 4.5], ["C_TEXT", "C_SCREEN_BG", 4.5], ["C_TEXT_SUB", "C_SCREEN_BG", 4.5],
	["C_TEXT_BAD", "C_SCREEN_BG", 4.5],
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
	var sz := int(px(size_pt))
	l.add_theme_font_override("font", UiTheme.font_head() if size_pt >= FS_HEAD_PT else UiTheme.font())
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	if shadow:
		l.add_theme_color_override("font_shadow_color", C_SHADOW)
		l.add_theme_constant_override("shadow_offset_x", 2); l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func box(bg: Color, border: Color, w := 2, pad_pt := 6.0) -> StyleBoxFlat:
	var x := StyleBoxFlat.new(); x.bg_color = bg; x.border_color = border; x.set_border_width_all(w)
	x.set_corner_radius_all(int(px(3)))
	x.set_content_margin_all(px(pad_pt))
	return x

static func band_box() -> StyleBoxFlat:
	return box(C_BAND, Color(0, 0, 0, 0), 0, 4.0)

static func panel_box() -> StyleBoxFlat:
	return box(C_PANEL, C_PANEL_BORDER, 2, 12.0)

## 押せる物。ふつう/乗った/押した/選ばれた(toggle の押された)/使えない を全部作る
static func button(t: String, size_pt: Vector2 = Vector2(TAP_PT * 2, TAP_PT), main := false) -> Button:
	var b := Button.new(); b.text = t
	b.custom_minimum_size = Vector2(px(size_pt.x), px(size_pt.y))
	b.focus_mode = Control.FOCUS_NONE        # 指で使う画面(キーの枠は出さない)
	b.add_theme_font_override("font", UiTheme.font_head() if main else UiTheme.font())
	b.add_theme_font_size_override("font_size", int(px(FS_CONTROL_PT)))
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
	return b

## 選ばれた見た目にする・戻す(カード・数字のボタンなど)
static func set_selected(b: Button, on: bool) -> void:
	b.add_theme_stylebox_override("normal", box(C_BTN_SEL, C_BTN_SEL_BORDER, 4) if on else box(C_BTN, C_BTN_BORDER))
	b.add_theme_stylebox_override("hover", box(C_BTN_SEL, C_BTN_HOVER_BORDER, 4) if on else box(C_BTN_HOVER, C_BTN_HOVER_BORDER, 3))
	b.add_theme_color_override("font_color", C_TEXT_HI if on else C_TEXT)
