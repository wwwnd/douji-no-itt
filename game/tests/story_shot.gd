# はじめの話(scripts/ui/prologue.gd)を撮る:1 枚目の会話の窓(1 行目が流れたところ)と 2 枚目の役の紙の最後の行まで出たところ(スマホ・タッチ)。
#   xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1688x780 res://tests/story_shot.tscn -- --out=/tmp/story [--lang=en]
# 1 枚ずつ <out>/prologue_first.png・prologue_last.png、並べた物 <out>/prologue.png。「とばす」の大きさ(44 pt 以上)も数字で見る
extends Node

const T := preload("res://scripts/ui/battle_theme.gd")

func _ready() -> void:
	Gfx.no_save = true
	Device.force = "touch"
	Gfx.ensure_loaded()
	var out := "/tmp/story"
	var lang := "ja"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--lang="): lang = a.substr(7)
	Gfx.settings.lang = lang; I18n.set_lang(lang)
	DirAccess.make_dir_recursive_absolute(out)
	StoryBook.forget()
	var p := Prologue.new()
	var ui := Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(ui)
	ui.add_child(p)
	await get_tree().create_timer(T.PROLOGUE_FADE_SEC + 0.3).timeout
	var first := get_viewport().get_texture().get_image()
	first.save_png(out + "/prologue_first.png")
	for i in Prologue.LINES.size() * 2 - 1:     # 会話:1 回目で出しきり・2 回目で次の行
		p.next()
		await get_tree().create_timer(0.3).timeout
	p.next()                                     # 会話の終わり → 役の紙
	await get_tree().create_timer(T.PROLOGUE_FADE_SEC + 0.2).timeout
	for i in p.labels.size() - 1:
		p.next()
		await get_tree().create_timer(T.PROLOGUE_FADE_SEC + 0.2).timeout
	var last := get_viewport().get_texture().get_image()
	last.save_png(out + "/prologue_last.png")
	var ok := true
	var r := p.btn_skip.get_global_rect()
	var min_px := T.px(T.TAP_MIN_PT)
	if r.size.x < min_px or r.size.y < min_px: ok = false; print("NG とばす が小さい ", r.size)
	for l in p.labels:
		var lr := l.get_global_rect()
		if lr.end.y > r.position.y and lr.end.x > r.position.x: ok = false; print("NG 字が とばす に重なる ", l.text)
	var done := [false]
	p.finished.connect(func(_s): done[0] = true)
	p.next()
	if not done[0] or not StoryBook.seen(Prologue.KEY) or not StoryBook.seen(Prologue.KEY_ROLES): ok = false; print("NG 最後の行のあと終わらない")
	var w: int = first.get_width() / 2
	var h: int = first.get_height() / 2
	var sheet := Image.create(w, h * 2 + 8, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.3, 0.3, 0.3))
	for i in 2:
		var im: Image = [first, last][i].duplicate()
		im.resize(w, h)
		sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i(0, i * (h + 8)))
	sheet.save_png(out + "/prologue.png")
	print("STORY SHOT %s" % ("OK" if ok else "NG"))
	get_tree().quit(0 if ok else 1)
