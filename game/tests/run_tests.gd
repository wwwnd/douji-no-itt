# テストの走らせ役。godot --headless --path game -s res://tests/run_tests.gd
# test_*.gd の中の test_ で始まる関数を全部呼ぶ。最後に「OK n・NG m」。
extends SceneTree

const FILES := ["res://tests/test_turn.gd", "res://tests/test_deck.gd", "res://tests/test_end.gd",
	"res://tests/test_intent.gd", "res://tests/test_scripts.gd", "res://tests/test_sfx.gd",
	"res://tests/test_split.gd", "res://tests/test_run.gd", "res://tests/test_cards.gd",
	"res://tests/test_enemies.gd", "res://tests/test_bgm.gd", "res://tests/test_ui_skin.gd", "res://tests/test_doll_looks.gd",
	"res://tests/test_save.gd", "res://tests/test_data.gd"]

var ok := 0
var ng := 0
var current := ""

# スクリプトのエラー(テストの途中で止まった)も NG に数える
class ErrorCatcher extends Logger:
	var count := 0
	func _log_error(_f, _file, _line, _code, _rationale, _editor, error_type, _bt) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1

func _init() -> void:
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	for path in FILES:
		var script = load(path)
		if script == null or not script.can_instantiate():
			ng += 1
			print("NG: %s が読めない(書きまちがい?)" % path)
			continue
		var suite = script.new()
		for m in suite.get_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			current = path.get_file() + " " + name
			var errors_before := catcher.count
			suite.call(name, self)
			if catcher.count > errors_before:
				check(false, "スクリプトのエラーで止まった")
	print("OK %d・NG %d" % [ok, ng])
	quit(1 if ng > 0 else 0)

# 条件が正しければ OK、ちがえば NG と理由を出す
func check(cond: bool, what: String) -> void:
	if cond:
		ok += 1
	else:
		ng += 1
		print("NG: %s — %s" % [current, what])

func same(got, want, what: String) -> void:
	check(got == want, "%s(出た %s / ほしい %s)" % [what, str(got), str(want)])
