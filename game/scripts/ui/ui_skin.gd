extends RefCounted
class_name UiSkin
## ボタン・窓・手札の地を、HAKO の 3D の板を撮った絵(assets/ui/<名前>_<状態>.png)で作る。
## 絵は tools/bake_ui.tscn が作る(HAKO の ui_plate・ui_plate_main・ui_panel・ui_card)。絵が無ければ null → 呼ぶ側は平らな地のまま。
## 9 分割:ふち MARGIN(絵の点)はのばさず、まん中だけのばす。ふちの縫い目がゆがまないよう、辺はくり返し(TILE_FIT)。

const DIR := "res://assets/ui/"
const STATES := ["normal", "hover", "pressed", "selected", "disabled"]
## ふちの はば(絵の点。真ちゅうの角と縫い目が入る はば)
const MARGIN := {"ui_plate": 15, "ui_plate_main": 15, "ui_panel": 28, "ui_card": 14}
## Godot のボタンの見た目の名前 → 絵の状態
const BUTTON_STATES := {"normal": "normal", "hover": "hover", "pressed": "pressed",
	"hover_pressed": "pressed", "disabled": "disabled"}

## 絵は bake_ui.gd の SCALE 倍の細かさ。ここで もとの大きさ(1/SCALE)として使う(高い解像度の画面で ぼやけない)
const SCALE := 3

static var _tex := {}

static func texture(key: String, state: String) -> Texture2D:
	var k := "%s_%s" % [key, state]
	if not _tex.has(k):
		var p := DIR + k + ".png"
		_tex[k] = null
		if ResourceLoader.exists(p):
			var img: Image = (load(p) as Texture2D).get_image()
			img.generate_mipmaps()        # パソコン(1 倍に近い画面)で 縫い目が ちらつかない
			var t := ImageTexture.create_from_image(img)
			t.set_size_override(img.get_size() / SCALE)
			_tex[k] = t
	return _tex[k]

## 絵の地(StyleBoxTexture)。pad = 中身のすき間(px。x = 左右・y = 上下)。絵が無ければ null
static func box(key: String, state: String, pad: Vector2) -> StyleBoxTexture:
	var tex := texture(key, state)
	if tex == null: return null
	var x := StyleBoxTexture.new(); x.texture = tex
	x.set_texture_margin_all(MARGIN[key])
	x.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	x.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	x.content_margin_left = pad.x; x.content_margin_right = pad.x
	x.content_margin_top = pad.y; x.content_margin_bottom = pad.y
	return x

## ボタンに 5 つの見た目を当てる。selected = 選ばれた札・数字(ふつう・乗ったの絵を「選ばれた」にする)。
## 当てたら true(絵が無ければ何もしない)
static func apply_button(b: Button, key: String, pad: Vector2, selected := false) -> bool:
	if texture(key, "normal") == null: return false
	for st in BUTTON_STATES:
		var s: String = BUTTON_STATES[st]
		if selected and (st == "normal" or st == "hover"): s = "selected"
		if b.toggle_mode and st == "pressed": s = "selected"
		b.add_theme_stylebox_override(st, box(key, s, pad))
	b.set_meta("ui_skin", key); b.set_meta("ui_pad", pad)
	return true

## 選ばれた見た目にする・戻す(apply_button を当てたボタンだけ。当てていなければ false)
static func set_selected(b: Button, on: bool) -> bool:
	if not b.has_meta("ui_skin"): return false
	return apply_button(b, b.get_meta("ui_skin"), b.get_meta("ui_pad"), on)
