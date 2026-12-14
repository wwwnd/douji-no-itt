extends Node
class_name Keys
## 2026-12-03:autoload をやめて、はじめて使われたときに自分で作る形にした(使い方は Keys.i.…)。
## 理由:autoload は起動のいちばん最初に読まれてしまい、Loading 中に取りかえた新しい本体の物に入れかわらない(docs/auto_update.md)。
static var _i: Keys
static var i: Keys:
	get:
		if _i == null:
			_i = Keys.new(); _i.name = "Keys"
			_i._setup()
			(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_i)
		return _i

## 本体の入口(title.gd・main.gd)が最初に呼ぶ:操作(InputMap)を使う前に割り当てを入れておく
static func ensure() -> void:
	if i == null: pass
## 操作の割り当て(キーボード+マウス)。遊ぶ人が設定で変えられる。user://keys.json に残る。
## ここの ACTIONS と DEFAULTS はサンプル。自分のゲームの操作に書きかえる(名前の英語は i18n.gd の表に足す)。
## 「menu」(Esc)はタイトルと設定の窓が使うので、消さない。

signal changed

## 変えられる操作(並び順 = 設定の窓の並び)
const ACTIONS := [
	["move_forward", "前へ"], ["move_back", "後ろへ"], ["move_left", "左へ"], ["move_right", "右へ"],
	["jump", "ジャンプ"], ["interact", "調べる"],
]

## はじめの割り当て:"k:<物理キー>" か "m:<マウスボタン>"。1 つの操作に 2 つまで。
const DEFAULTS := {
	"move_forward": ["k:%d" % KEY_W], "move_back": ["k:%d" % KEY_S],
	"move_left": ["k:%d" % KEY_A], "move_right": ["k:%d" % KEY_D],
	"jump": ["k:%d" % KEY_SPACE], "interact": ["k:%d" % KEY_E],
}

var binds := {}                # 操作 → ["k:…", "m:…"]
var options := {}

func _setup() -> void:
	binds = DEFAULTS.duplicate(true)
	_load()
	_apply()

func label_of(action: String) -> String:
	for a in ACTIONS:
		if a[0] == action: return tr(a[1])
	return action

## 割り当ての名前(画面に出す字)
func spec_name(spec: String) -> String:
	var kind := spec.substr(0, 1); var code := int(spec.substr(2))
	if kind == "m":
		match code:
			MOUSE_BUTTON_LEFT: return tr("左クリック")
			MOUSE_BUTTON_RIGHT: return tr("右クリック")
			MOUSE_BUTTON_MIDDLE: return tr("ホイールクリック")
			MOUSE_BUTTON_XBUTTON1: return tr("マウス %d") % 4
			MOUSE_BUTTON_XBUTTON2: return tr("マウス %d") % 5
			MOUSE_BUTTON_WHEEL_UP: return tr("ホイール上")
			MOUSE_BUTTON_WHEEL_DOWN: return tr("ホイール下")
		return tr("マウス %d") % code
	match code:
		KEY_SPACE: return "Space"
		KEY_CTRL: return "Ctrl"
		KEY_SHIFT: return "Shift"
		KEY_ALT: return "Alt"
		KEY_TAB: return "Tab"
	# ブラウザ版の画面のしくみはこれを持たず、毎回エラーを出す → ブラウザでは物理キーの名前をそのまま使う
	var kc: int = KEY_NONE if OS.has_feature("web") else DisplayServer.keyboard_get_keycode_from_physical(code)
	var s := OS.get_keycode_string(kc if kc != KEY_NONE else code)
	return s if s != "" else tr("キー %d") % code

func names_of(action: String) -> String:
	var a: Array = binds.get(action, [])
	if a.is_empty(): return tr("(なし)")
	return " / ".join(a.map(func(x): return spec_name(x)))

## イベント → 割り当ての形("k:…" / "m:…")。使えないイベントは ""。
func spec_from_event(e: InputEvent) -> String:
	if e is InputEventKey and e.pressed and not e.echo:
		var pk: int = e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
		if pk == KEY_ESCAPE: return ""
		return "k:%d" % pk
	if e is InputEventMouseButton and e.pressed:
		return "m:%d" % e.button_index
	return ""

## 割り当てる。ほかの操作と同じなら入れかえて、その操作の名前を返す("" = ぶつからなかった)
func rebind(action: String, spec: String) -> String:
	var swapped := ""
	var old: Array = binds.get(action, [])
	for other in binds.keys():
		if other == action: continue
		var arr: Array = binds[other]
		var i := arr.find(spec)
		if i >= 0:
			if old.size() > 0: arr[i] = old[0]
			else: arr.remove_at(i)
			swapped = other
	binds[action] = [spec]
	_save(); _apply()
	return swapped

func reset_defaults() -> void:
	binds = DEFAULTS.duplicate(true)
	options = {}
	_save(); _apply()

func set_option(k: String, v: bool) -> void:
	options[k] = v; _save(); changed.emit()

## InputMap に入れる
func _apply() -> void:
	for a in ACTIONS:
		_reset_action(a[0])
		for spec in binds.get(a[0], []):
			_add(a[0], spec)
	_reset_action("menu"); _add("menu", "k:%d" % KEY_ESCAPE)
	changed.emit()

func _used(spec: String) -> bool:
	for a in binds.keys():
		if spec in binds[a]: return true
	return false

func _reset_action(a: String) -> void:
	if InputMap.has_action(a): InputMap.action_erase_events(a)
	else: InputMap.add_action(a, 0.2)

func _add(a: String, spec: String) -> void:
	var code := int(spec.substr(2))
	if spec.begins_with("k:"):
		var e := InputEventKey.new(); e.physical_keycode = code; InputMap.action_add_event(a, e)
	else:
		var m := InputEventMouseButton.new(); m.button_index = code; InputMap.action_add_event(a, m)

func _save() -> void:
	var f := FileAccess.open("user://keys.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"binds": binds, "options": options})); f.close()

func _load() -> void:
	if not FileAccess.file_exists("user://keys.json"): return
	var f := FileAccess.open("user://keys.json", FileAccess.READ)
	if f == null: return
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary): return
	if d.get("binds") is Dictionary:
		for k in d.binds.keys():
			if binds.has(k) and d.binds[k] is Array: binds[k] = d.binds[k]
	if d.get("options") is Dictionary:
		for k in d.options.keys():
			if options.has(k): options[k] = bool(d.options[k])
