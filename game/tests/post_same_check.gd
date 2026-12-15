extends SceneTree
## 3D のドット絵の仕上げ(boot/title_world.gdshader・shaders/battle_pixel.gdshader)を「ドットの大きさで描いて最近点で拡大」しても、
## 「画面の大きさで描く」のと 同じ絵になるか(1 ドットの中は同じ色。UV をドットのまん中にそろえているので)。
## 仕上げに 画面の 1 ドットごとに変わる物(SCREEN_UV の粒など)を足すと NG になる → そのときは画面の大きさで描く形にもどす。
##   xvfb-run -a godot --path game --rendering-method gl_compatibility --rendering-driver opengl3 -s res://tests/post_same_check.gd
## 出力:1 つずつ「OK/NG …」・最後に「OK n・NG m」(tools/test_web_perf.sh が呼ぶ)
const SHADERS := ["res://boot/title_world.gdshader", "res://shaders/battle_pixel.gdshader"]
const PARAMS := [["halo_uv", Vector2(0.3, 0.6)], ["levels", 12.0], ["dither", 0.6], ["saturation", 0.6], ["vignette", 0.3], ["title_on", 1.0],
	["fade", 1.0], ["big_age", 0.8], ["restore_r", 0.5], ["shake_px", Vector2(1.3, 0.0)], ["aspect", 1.7778], ["exposure", 1.15], ["gamma", 0.85]]

func _init() -> void:
	var img := Image.create(480, 270, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for y in 270:
		for x in 480:     # 上の 3 分の 1 は 空(すき通る所)もまぜる・その下に縁の印
			var a := 1.0 if y > 90 else (0.0 if rng.randf() < 0.5 else 0.6)
			if y > 90 and y < 150 and rng.randf() < 0.5: a = (64 + rng.randi() % 32) / 255.0    # 人形・敵の縁の印(battle_pixel が 1 ドットの縁を引く)
			img.set_pixel(x, y, Color(rng.randf(), rng.randf(), rng.randf(), a))
	var tex := ImageTexture.create_from_image(img)
	var pairs := []
	for sh in SHADERS:
		var m := ShaderMaterial.new(); m.shader = load(sh)
		for kv in PARAMS: m.set_shader_parameter(kv[0], kv[1])
		for k in [2, 3]:
			var full := _vp(Vector2i(480 * k, 270 * k), tex, m)
			var small := _vp(Vector2i(480, 270), tex, m)
			pairs.append([str(sh.get_file(), " k=", k), full, _vp(Vector2i(480 * k, 270 * k), small.get_texture(), null)])
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var ok := 0; var ng := 0
	for p in pairs:
		var a: Image = p[1].get_texture().get_image(); var b: Image = p[2].get_texture().get_image()
		var diff := 0
		for y in a.get_height():
			for x in a.get_width():
				if a.get_pixel(x, y) != b.get_pixel(x, y): diff += 1
		if diff == 0: ok += 1; print("OK 仕上げをドットの大きさで描いても同じ絵: ", p[0])
		else: ng += 1; print("NG 仕上げをドットの大きさで描くと絵が変わる: %s(%d ドット)" % [p[0], diff])
	print("OK %d・NG %d" % [ok, ng])
	quit(1 if ng else 0)

func _vp(sz: Vector2i, t: Texture2D, m: Material) -> SubViewport:
	var v := SubViewport.new(); v.size = sz; v.disable_3d = true; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var r := TextureRect.new(); r.texture = t; r.material = m
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; r.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_child(r); root.add_child(v)
	return v
