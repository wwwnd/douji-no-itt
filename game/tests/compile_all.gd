# game/ の全部の .gd を、ふつうに起動したときと同じ形(autoload あり)で読む。tests/test_scripts.gd が別のプロセスで動かす。
#   godot --headless --path game res://tests/compile_all.tscn  → 読めない物を「COMPILE NG <場所>」で出し、その数を終了コードにする
extends Node

func _ready() -> void:
	var bad := 0
	var files := files_in("res://")
	for p in files:
		var s = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REUSE)
		if s == null or not (s is GDScript) or not s.can_instantiate():
			bad += 1
			print("COMPILE NG ", p)
	print("COMPILE DONE %d files, NG %d" % [files.size(), bad])
	get_tree().quit(bad)

static func files_in(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"): out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if d.begins_with("."): continue          # .godot など
		out.append_array(files_in(dir.path_join(d)))
	return out
