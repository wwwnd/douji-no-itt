extends Control
class_name NestSlots
## 相棒ごとの記録(部屋の画面の右上「記録」で、部屋の上にかぶせる)。作者 2026-12-15「セーブスロットを準備して キャッシュだといつか消えちゃう」。
## 1 行 = 相棒 1 人分の部屋と 2 人のセーブ(Nest.slots():品の数・続きの章・クリアの回数)。行ごとに「合言葉」(コピー)と「ファイル」(書き出し)。下に「合言葉を読みこむ」「ファイルを読みこむ」「とじる」。
## ブラウザ:合言葉は クリップボード + 自分でコピーできる窓(prompt)/ファイルは ダウンロード・読みこみは ファイルを選ぶ窓(JS の __ltNest)。
## 中身と読みこみの決まりは scripts/nest.gd(export_code・import_code)。数字と色は battle_theme.gd(T)の NEST_SLOT_*。

signal closed

const T := preload("res://scripts/ui/battle_theme.gd")
const KD := preload("res://rules/data/keepsake_data.gd")
const WEB_JS := """
window.__ltNest = window.__ltNest || {
  got: null,
  pick: function () {
    var i = document.createElement('input');
    i.type = 'file'; i.accept = '.txt,text/plain'; i.style.display = 'none';
    document.body.appendChild(i);
    i.onchange = function () {
      var f = i.files && i.files[0]; i.remove();
      if (!f) return;
      var r = new FileReader();
      r.onload = function () { window.__ltNest.got = String(r.result || ''); };
      r.readAsText(f);
    };
    i.click();
  },
  take: function () { var g = window.__ltNest.got; window.__ltNest.got = null; return g || ''; }
};
"""

var _rows: VBoxContainer
var _hint: Label
var _wait_file := false
var _rev := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if OS.has_feature("web"): JavaScriptBridge.eval(WEB_JS, true)
	var dim := ColorRect.new(); dim.color = T.C_NEST_SLOT_DIM; dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(dim)
	var panel := PanelContainer.new(); panel.add_theme_stylebox_override("panel", T.panel_box())
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(panel)
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", int(T.px(T.TAP_GAP_PT)))
	panel.add_child(col)
	col.add_child(T.label(tr("相棒ごとの記録"), T.FS_HEAD_PT, T.C_TEXT_HI))
	var sub := T.label(tr("この端末の記録は 消えることがある。合言葉かファイルで しまっておく。"), T.FS_SMALL_PT, T.C_TEXT_SUB)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; col.add_child(sub)
	var scroll := ScrollContainer.new(); scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_rows = VBoxContainer.new(); _rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", int(T.px(T.TAP_GAP_PT * 0.5)))
	scroll.add_child(_rows)
	_hint = T.label("", T.FS_BODY_PT, T.C_TEXT_WARM); _hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_hint)
	var low := HBoxContainer.new(); low.add_theme_constant_override("separation", int(T.px(T.TAP_GAP_PT)))
	col.add_child(low)
	var b_code := T.keyable(T.button(tr("合言葉を読みこむ"), T.NEST_SLOT_LOW_BTN_PT)); b_code.pressed.connect(_import_code); low.add_child(b_code)
	var b_file := T.keyable(T.button(tr("ファイルを読みこむ"), T.NEST_SLOT_LOW_BTN_PT)); b_file.pressed.connect(_import_file); low.add_child(b_file)
	var gap := Control.new(); gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL; low.add_child(gap)
	var b_back := T.keyable(T.button(tr("とじる"), T.NEST_SLOT_LOW_BTN_PT, true)); b_back.pressed.connect(close); low.add_child(b_back)
	get_viewport().size_changed.connect(_fit.bind(panel))
	_fit(panel)

func close() -> void:
	Sfx.play(self, "ui_back")
	closed.emit()
	queue_free()

func _fit(panel: PanelContainer) -> void:
	var vp := get_viewport_rect().size
	var w := minf(T.px(T.NEST_SLOT_W_PT), vp.x - T.side_px() * 2.0)
	var h := vp.y - T.px(T.HUD_TOP_PT) - T.bottom_px()
	panel.custom_minimum_size = Vector2(w, h)
	panel.size = panel.custom_minimum_size
	panel.position = (vp - panel.size) * 0.5
	T.refont(self)

func _process(_dt: float) -> void:
	if Nest.rev != _rev: _list()
	if _wait_file and OS.has_feature("web"):
		var got := str(JavaScriptBridge.eval("window.__ltNest.take()", true))
		if got != "": _wait_file = false; _take(got)

## 一覧を作り直す
func _list() -> void:
	_rev = Nest.rev
	for c in _rows.get_children(): c.queue_free()
	var list := Nest.slots()
	if list.is_empty():
		_rows.add_child(T.label(tr("まだ記録が無い。"), T.FS_BODY_PT, T.C_TEXT_SUB))
	for s in list:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", int(T.px(T.TAP_GAP_PT)))
		var who := tr("ひとりの試し") if s["mate"] == "" else tr("相棒 #%s") % str(s["mate"]).substr(0, 4).to_upper()
		var txt := "%s   %s" % [who, tr("品 %d/%d") % [s["items"], KD.ITEMS.size()]]
		if int(s.get("chapter", 0)) > 0: txt += "   " + tr("続き %d 章") % int(s["chapter"])
		if int(s.get("clears", 0)) > 0: txt += "   " + tr("クリア %d 回") % int(s["clears"])
		if s["at"] > 0: txt += "   " + _day(s["at"])
		var info := T.label(txt, T.FS_BODY_PT, T.C_TEXT_HI if s["now"] else T.C_TEXT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		info.clip_text = true
		row.add_child(info)
		if s["now"]:
			var now := T.label(tr("いまの相棒"), T.FS_SMALL_PT, T.C_TEXT_WARM); now.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(now)
		var b_code := T.keyable(T.button(tr("合言葉"), T.NEST_SLOT_BTN_PT)); b_code.pressed.connect(_export_code.bind(s["key"])); row.add_child(b_code)
		var b_file := T.keyable(T.button(tr("ファイル"), T.NEST_SLOT_BTN_PT)); b_file.pressed.connect(_export_file.bind(s["key"], s["mate"])); row.add_child(b_file)
		_rows.add_child(row)
	T.refont(self)

## 秒 → 「12/15」(この端末の時刻)
func _day(at: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(at + bias)
	return "%d/%d" % [d["month"], d["day"]]

# ---- 書き出す ----
func _export_code(k: String) -> void:
	var code := Nest.export_code(k)
	if code == "": return
	Sfx.play(self, "ui_tap")
	DisplayServer.clipboard_set(code)
	if OS.has_feature("web"):    # 自分でもコピーできるように(クリップボードが使えないブラウザもある)
		JavaScriptBridge.eval("window.prompt(%s, %s)" % [JSON.stringify(tr("合言葉(コピーした)。メモなどに はって しまっておく")), JSON.stringify(code)], true)
	_hint.text = tr("合言葉をコピーした。メモなどに はって しまっておく。")

func _export_file(k: String, mate: String) -> void:
	var code := Nest.export_code(k)
	if code == "": return
	Sfx.play(self, "ui_tap")
	var d := Time.get_date_dict_from_system()
	var file := "tomoshi_%s_%04d%02d%02d.txt" % [mate.substr(0, 4) if mate != "" else "solo", d["year"], d["month"], d["day"]]
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(code.to_utf8_buffer(), file, "text/plain")
		_hint.text = tr("ファイルを書き出した(ダウンロード)。")
		return
	var path := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join(file)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: _hint.text = tr("書き出せなかった。"); return
	f.store_string(code); f.close()
	_hint.text = tr("ファイルを書き出した:%s") % path

# ---- 読みこむ ----
func _import_code() -> void:
	Sfx.play(self, "ui_tap")
	var got := ""
	if OS.has_feature("web"):
		got = str(JavaScriptBridge.eval("window.prompt(%s, '') || ''" % JSON.stringify(tr("合言葉を はりつける")), true))
	else:
		got = DisplayServer.clipboard_get()      # パソコン:コピーしてから押す
	if got.strip_edges() == "": _hint.text = tr("合言葉をコピーしてから押す。") if not OS.has_feature("web") else ""; return
	_take(got)

func _import_file() -> void:
	Sfx.play(self, "ui_tap")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__ltNest.pick()", true)
		_wait_file = true
		return
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE; fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.txt"]); fd.use_native_dialog = true
	fd.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	fd.file_selected.connect(func(p: String): _take(FileAccess.get_file_as_string(p)); fd.queue_free())
	fd.canceled.connect(fd.queue_free)
	add_child(fd); fd.popup_centered()

func _take(text: String) -> void:
	var k := Nest.import_code(text)
	if k == "":
		Sfx.play(self, "ui_back")
		_hint.text = tr("読めなかった。合言葉かファイルが ちがうかもしれない。")
		return
	Sfx.play(self, "card_decide")
	_hint.text = tr("読みこんだ。いまの相棒との灯の間に もどった。") if k == Nest.key() else tr("読みこんだ。その相棒と遊ぶと この灯の間になる。")
	_list()
