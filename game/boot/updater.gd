extends Node
## 自動アップデート(2026-12-03 作者)。autoload(Updater)。**入口(boot/)の部品**:本体(scripts/ の class)を使わない。
##
## 2026-12-03 夜・作者「アプデが入ってもゲームが終了せず Loading 画面中に更新されるように」:
##   ゲームを 2 つに分けた。
##   ・入口   = <名前>.exe + <名前>.pck(ロゴ・Loading・この係・字。小さい)。起動のときに Godot が読むのはこれだけ。
##   ・本体   = _update/base.pck(土台)+ _update/patch.pck(土台からの差分)。**Loading 画面で更新を確かめたあとに読む**(load_body)。
##   本体はまだ読んでいないので、動いたままファイルを取りかえられる(起動し直さない)。
##   起動し直しがいるのは、入口そのもの(exe・<名前>.pck)が変わったときだけ(apply.cmd / apply.sh。前と同じしくみ)。
##   ※ 動いている途中で読みこんだ pck は、まだ読んでいないスクリプト・class_name には効くが、もう読んだ物と autoload は
##     古いまま(Godot 4.7.2 で確かめた・docs/auto_update.md)。だから入口は本体の物を 1 つも読まない。
##
## ゲームのフォルダ:見えるのは <名前>.exe と <名前>.pck だけ。ほかは隠しフォルダ _update/ の中:
##   base.pck・patch.pck・installed.json(入っている版と各ファイルの sha256)・version.json・boot_check・bad_version・
##   new/…(とってきたファイル)・backup/(ひとつ前の版)・apply.cmd|sh(入口を入れかえるときだけ)
## 流れ:
##   1. 置き場所(boot/opening_config.gd の UPDATE_URL。GitHub Pages など)の dl/<windows|linux>/manifest.json を見る(ロゴの演出の間に裏で始める)
##   2. 手もとのファイルとくらべ、ちがう物だけ _update/new にとる(45MB ごとに分けて置いてある)。sha256 を確かめる
##   3. 本体だけが変わった → その場で入れかえる(_apply_hot)→ Loading 画面が load_body → タイトルへ
##      入口も変わった → スクリプトで入れかえて起動し直す(_apply_restart)
##   新しい版でタイトルまで行けないことが 2 回続いたら、_update/backup からひとつ前の版にもどし、その版は取り直さない(bad_version)。
## 書き出した PC 版(Windows・Linux)だけ。エディタ・クラウドの確かめ・ブラウザ版では何もしない(本体ははじめから res:// にある)。
## つながらないときは、今の版で遊べる。本体がまだ無いとき(入口の zip を開いた直後)は、つながるまで待ってやり直す。
## 確かめる用:--update-url=…(置き場所を変える)・--no-update(確かめない)・--report-build=<file>(release.py の点検)

signal finished

enum State { CHECKING, DOWNLOADING, RESTARTING, DONE, OFFLINE }

const BODY_BASE := "_update/base.pck"
const BODY_PATCH := "_update/patch.pck"
const BODY_SCENE := "res://title.tscn"    # 本体が読めたしるし

const Cfg := preload("res://boot/opening_config.gd")
const DEFAULT_BASE := Cfg.UPDATE_URL    # 配る先(boot/opening_config.gd)

var enabled := false
var state := State.DONE
var local_version := "0"
var remote_version := ""
var notes: PackedStringArray = []
var bytes := 0
var total_bytes := 0
var just_updated := false        # 更新したあと、まだゲームに入っていない
var body_loaded := false         # 本体をもう読んだ(読んだあとは、その場の入れかえはできない)
var hot_updated := false         # この起動で、閉じずに入れかえた
var fail_reason := ""

var _base := ""
var _files: Array = []           # [{path, sha256, size, parts}]
var _need: Array = []
var _fi := 0
var _pi := 0
var _done_bytes := 0
var _req: HTTPRequest
var _diff_thread: Thread
var _restart_at := -1.0
var _quitting := false
var _t := 0.0

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	enabled = OS.has_feature("template") and not OS.has_feature("web") \
		and OS.get_name() in ["Windows", "Linux"] and not ("--no-update" in args)
	if not enabled: body_loaded = true; return     # 本体ははじめから res:// にある
	for a in args:
		if a.begins_with("--report-build="): return   # 配る前の点検:起動の回数に数えない
	var flag := local_path("_update/boot_check")
	if FileAccess.file_exists(flag):
		just_updated = true
		var n := int(FileAccess.get_file_as_string(flag).strip_edges()) + 1
		_write(flag, str(n))
		_log("起動(更新のあと %d 回目)" % n)
		if n >= 3 and DirAccess.dir_exists_absolute(local_path("_update/backup")):
			_restore_backup()   # 新しい版で 2 回続けてタイトルまで行けなかった

func _ready() -> void:
	if not enabled: return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--report-build="): load_body(); _report_build(a.substr(15)); return
	if _quitting: return     # 入口をひとつ前にもどして起動し直すところ
	local_version = read_version()
	var base := DEFAULT_BASE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--update-url="): base = a.substr(13)
	_base = base.rstrip("/") + "/"
	_log("起動 Ver %s" % local_version)
	check()

## 置き場所を見に行く(つながらなかったあとのやり直しも)
func check() -> void:
	if not enabled or body_loaded: return
	if state == State.CHECKING or state == State.DOWNLOADING or state == State.RESTARTING: return
	fail_reason = ""
	state = State.CHECKING
	_fetch_manifest()

## 本体が手もとにあるか(無いのは、入口の zip を開いた直後だけ)
func has_body() -> bool:
	return body_loaded or FileAccess.file_exists(local_path(BODY_BASE))

## 本体を読む(Loading 画面が、更新が終わってから 1 回だけ呼ぶ)。読めたら true
func load_body() -> bool:
	if body_loaded: return true
	var base := local_path(BODY_BASE)
	if not FileAccess.file_exists(base): return false
	if not ProjectSettings.load_resource_pack(base, true):
		push_warning("base.pck を読めませんでした"); return false
	body_loaded = true
	var patch := local_path(BODY_PATCH)
	_log("本体を読んだ(差分 %s)" % ("あり" if FileAccess.file_exists(patch) and read_installed().has(BODY_PATCH) else "なし"))
	# 版の記録に載っている差分だけ読む(土台を新しくしたあとに古い差分が残っていても読まない)
	if FileAccess.file_exists(patch) and read_installed().has(BODY_PATCH) and not ProjectSettings.load_resource_pack(patch, true):
		push_warning("patch.pck を読めませんでした")
	return ResourceLoader.exists(BODY_SCENE)

## 本体を読んだのに始められなかった(Loading 画面が呼ぶ):次の起動ですぐひとつ前の版にもどす
func mark_body_broken() -> void:
	if enabled and FileAccess.file_exists(local_path("_update/boot_check")):
		_write(local_path("_update/boot_check"), "9")
	_log("本体を始められなかった")

static func platform() -> String:
	return "windows" if OS.get_name() == "Windows" else "linux"

static func game_dir() -> String:
	return OS.get_executable_path().get_base_dir()

static func local_path(rel: String) -> String:
	return game_dir().path_join(rel)

static func new_path(rel: String) -> String:
	return game_dir().path_join("_update/new").path_join(rel)

static func read_version() -> String:
	var d = _read_json(local_path("_update/version.json"))
	return str(d.get("version", "0")) if d is Dictionary else "0"

static func read_installed() -> Dictionary:
	var d = _read_json(local_path("_update/installed.json"))
	return d.get("files", {}) if d is Dictionary else {}

static func sha256_file(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return ""
	var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256)
	while f.get_position() < f.get_length():
		h.update(f.get_buffer(1 << 20))
	return h.finish().hex_encode()

## ---- 1. 置き場所の一覧 ----
func _fetch_manifest() -> void:
	var req := HTTPRequest.new(); req.timeout = 8.0; req.max_redirects = 8
	add_child(req)
	req.request_completed.connect(func(result, code, _h, body):
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200: _fail("一覧をとれない(%d)" % code); return
		var j = JSON.parse_string(body.get_string_from_utf8())
		if not (j is Dictionary) or not j.has("files"): _fail("一覧を読めない"); return
		remote_version = str(j.get("version", ""))
		notes = PackedStringArray(j.get("notes", []))
		_files = j.files
		if remote_version == local_version and FileAccess.file_exists(local_path("_update/installed.json")):
			_finish(State.DONE); return
		if remote_version == _bad_version() and has_body():
			_finish(State.DONE); return      # 前に始められなかった版。次の版が出るまで今の版で遊ぶ
		_diff_thread = Thread.new()
		_diff_thread.start(_diff.bind(_files.duplicate(true))))   # 大きい pck の sha256 は少し時間がかかるので裏で
	var url := "%s%s/manifest.json?t=%d" % [_base, platform(), int(Time.get_unix_time_from_system())]
	if req.request(url) != OK: req.queue_free(); _fail("一覧をとりに行けない")

static func _diff(files: Array) -> Array:
	var installed := read_installed()
	var need := []
	for f in files:
		var lp := local_path(f.path)
		if not FileAccess.file_exists(lp) or FileAccess.get_size(lp) != int(f.size): need.append(f); continue
		var sha: String = installed.get(f.path, "")
		if sha == "": sha = sha256_file(lp)
		if sha != f.sha256: need.append(f)
	return need

## ---- 2. ちがう物だけとる ----
func _start_downloads(need: Array) -> void:
	_need = need
	if _need.is_empty(): _write_installed_only(); _finish(State.DONE); return
	total_bytes = 0
	for f in _need: total_bytes += int(f.size)
	state = State.DOWNLOADING
	_fi = 0; _pi = 0; _done_bytes = 0
	_rm_tree(local_path("_update/new"))
	_next_part()

## ファイルはそろっていたが installed.json が無かった(zip から入れた直後など):版の記録だけ書く
func _write_installed_only() -> void:
	var all := {}
	for f in _files: all[f.path] = f.sha256
	DirAccess.make_dir_recursive_absolute(local_path("_update"))
	_write(local_path("_update/installed.json"), JSON.stringify({"version": remote_version, "files": all}, "  "))
	_write(local_path("_update/version.json"), JSON.stringify({"version": remote_version}))
	local_version = remote_version
	_hide_update_dir()

func _next_part() -> void:
	var f: Dictionary = _need[_fi]
	var dst := new_path(f.path) + ".part%d" % _pi
	DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
	_req = HTTPRequest.new()
	_req.timeout = 120.0; _req.max_redirects = 8; _req.download_file = dst
	_req.use_threads = true; _req.download_chunk_size = 262144
	add_child(_req)
	_req.request_completed.connect(_on_part_done)
	if _req.request(_base + str(f.parts[_pi])) != OK: _fail("ダウンロードを始められない")

func _on_part_done(result: int, code: int, _h, _b) -> void:
	var f: Dictionary = _need[_fi]
	var got := _req.get_downloaded_bytes()
	_req.queue_free(); _req = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200: _fail("ダウンロードに失敗(%d)" % code); return
	_done_bytes += got
	_pi += 1
	if _pi < f.parts.size(): _next_part(); return
	# 分けた物をつなげて、sha256 を確かめる
	var dst := new_path(f.path)
	var o := FileAccess.open(dst, FileAccess.WRITE)
	if o == null: _fail("書けない: " + dst); return
	for i in f.parts.size():
		var pp := dst + ".part%d" % i
		var src := FileAccess.open(pp, FileAccess.READ)
		while src.get_position() < src.get_length(): o.store_buffer(src.get_buffer(1 << 20))
		src.close(); DirAccess.remove_absolute(pp)
	o.close()
	if sha256_file(dst) != f.sha256: _fail("とってきたファイルが壊れていた: " + f.path); return
	_fi += 1; _pi = 0
	if _fi < _need.size(): _next_part(); return
	_apply()

## ---- 3. 入れかえ ----
func _apply() -> void:
	var changed: Array = _need.map(func(f): return f.path)
	var all := {}
	for f in _files: all[f.path] = f.sha256
	var removed: Array = read_installed().keys().filter(func(k): return not all.has(k))
	DirAccess.make_dir_recursive_absolute(local_path("_update"))
	var body_only: bool = (changed + removed).all(func(p): return str(p).begins_with("_update/"))
	if body_only and not body_loaded:
		_apply_hot(changed, removed, all)
	else:
		_apply_restart(changed, removed, all)

## 本体だけが変わった:まだ読んでいないので、動いたまま入れかえる(起動し直さない)
func _apply_hot(changed: Array, removed: Array, all: Dictionary) -> void:
	var bk := local_path("_update/backup")
	_rm_tree(bk)
	DirAccess.make_dir_recursive_absolute(bk.path_join("_update"))
	for n in ["installed.json", "version.json"]:
		if FileAccess.file_exists(local_path("_update/" + n)):
			DirAccess.copy_absolute(local_path("_update/" + n), bk.path_join("_update/" + n))
	for rel in changed + removed:
		if FileAccess.file_exists(local_path(rel)) and DirAccess.rename_absolute(local_path(rel), bk.path_join(rel)) != OK:
			_fail("古いファイルをどかせない: " + rel); return
	for rel in changed:
		if DirAccess.rename_absolute(new_path(rel), local_path(rel)) != OK:
			_fail("新しいファイルを置けない: " + rel); return
	_write(local_path("_update/installed.json"), JSON.stringify({"version": remote_version, "files": all}, "  "))
	_write(local_path("_update/version.json"), JSON.stringify({"version": remote_version}))
	_write(local_path("_update/boot_check"), "1")     # この起動が、新しい版の 1 回目
	_rm_tree(local_path("_update/new"))
	_hide_update_dir()
	local_version = remote_version
	just_updated = true; hot_updated = true
	_log("閉じずに入れかえた → Ver %s(%s)" % [remote_version, ", ".join(changed)])
	_finish(State.DONE)

## 入口(exe・<名前>.pck)も変わった:閉じてからスクリプトで入れかえて、起動し直す
func _apply_restart(changed: Array, removed: Array, all: Dictionary) -> void:
	_write(local_path("_update/installed.new.json"), JSON.stringify({"version": remote_version, "files": all}, "  "))
	_write(local_path("_update/version.new.json"), JSON.stringify({"version": remote_version}))
	var exe := OS.get_executable_path().get_file()
	var pid := OS.get_process_id()
	var win := OS.get_name() == "Windows"
	var sp := local_path("_update/apply.cmd" if win else "_update/apply.sh")
	_write(sp, _win_script(pid, exe, changed, removed) if win else _sh_script(pid, exe, changed, removed))
	var r := OS.create_process("cmd.exe", ["/c", sp]) if win else OS.create_process("/bin/sh", [sp])
	if r <= 0: _fail("入れかえを始められない"); return
	state = State.RESTARTING
	_restart_at = _t + 0.8
	_log("入口が変わったので起動し直す → Ver %s(%s)" % [remote_version, ", ".join(changed)])

func _fail(why: String) -> void:
	push_warning("更新できなかった: " + why)
	_log("更新できなかった: " + why)
	fail_reason = why
	if _req: _req.queue_free(); _req = null
	_finish(State.OFFLINE)

func _finish(s: State) -> void:
	state = s
	if s == State.DONE: _clean_old_layout()
	finished.emit()

## 本体が動くところまで来た(新しい版は大丈夫)。本体の title.gd・main.gd が呼ぶ
func mark_boot_ok() -> void:
	if not enabled: return
	var flag := local_path("_update/boot_check")
	if FileAccess.file_exists(flag): DirAccess.remove_absolute(flag); _log("タイトルまで来た(Ver %s は大丈夫)" % read_version())

func _process(dt: float) -> void:
	_t += dt
	if _diff_thread and not _diff_thread.is_alive():
		var need: Array = _diff_thread.wait_to_finish()
		_diff_thread = null
		_start_downloads(need)
	if state == State.DOWNLOADING and _req:
		bytes = _done_bytes + maxi(0, _req.get_downloaded_bytes())
	if _restart_at > 0.0 and _t >= _restart_at:
		_restart_at = -1.0
		get_tree().quit()

## ---- 入れかえのスクリプト(TenseiRPG の Installer.cs と同じ中身) ----
static func _w(rel: String) -> String:
	return rel.replace("/", "\\")

static func _user_args(sh: bool) -> String:
	var a := OS.get_cmdline_user_args()
	if a.is_empty(): return ""
	var s := " --"
	for x in a: s += " " + (_q(x) if sh else "\"" + x + "\"")
	return s

static func _q(s: String) -> String:
	return "'" + s.replace("'", "'\\''") + "'"

func _win_script(pid: int, exe: String, changed: Array, removed: Array) -> String:
	var L := PackedStringArray(["@echo off", "chcp 65001 >nul", "cd /d \"%~dp0..\"", ":wait",
		"tasklist /FI \"PID eq %d\" 2>nul | find \"%d\" >nul && (timeout /t 1 /nobreak >nul & goto wait)" % [pid, pid],
		"if exist \"_update\\backup\" rmdir /s /q \"_update\\backup\"", "mkdir \"_update\\backup\\_update\"",
		"if exist \"_update\\installed.json\" copy /y \"_update\\installed.json\" \"_update\\backup\\_update\\installed.json\" >nul",
		"if exist \"_update\\version.json\" copy /y \"_update\\version.json\" \"_update\\backup\\_update\\version.json\" >nul"])
	for rel in changed:
		var d := _w(rel).get_base_dir()
		if d != "": L.append("if not exist \"_update\\backup\\%s\" mkdir \"_update\\backup\\%s\"" % [d, d]); L.append("if not exist \"%s\" mkdir \"%s\"" % [d, d])
		L.append("if exist \"%s\" move /y \"%s\" \"_update\\backup\\%s\" >nul" % [_w(rel), _w(rel), _w(rel)])
		L.append("move /y \"_update\\new\\%s\" \"%s\" >nul" % [_w(rel), _w(rel)])
	for rel in removed:
		var d2 := _w(rel).get_base_dir()
		if d2 != "": L.append("if not exist \"_update\\backup\\%s\" mkdir \"_update\\backup\\%s\"" % [d2, d2])
		L.append("if exist \"%s\" move /y \"%s\" \"_update\\backup\\%s\" >nul" % [_w(rel), _w(rel), _w(rel)])
	L.append("move /y \"_update\\installed.new.json\" \"_update\\installed.json\" >nul")
	L.append("move /y \"_update\\version.new.json\" \"_update\\version.json\" >nul")
	L.append("echo 0> \"_update\\boot_check\"")
	L.append("attrib +h \"_update\" >nul 2>nul")
	L.append("start \"\" \"%s\"%s" % [exe, _user_args(false)])
	return "\r\n".join(L) + "\r\n"

func _sh_script(pid: int, exe: String, changed: Array, removed: Array) -> String:
	var L := PackedStringArray(["#!/bin/sh", "cd \"$(dirname \"$0\")/..\" || exit 1",
		"while kill -0 %d 2>/dev/null; do sleep 0.5; done" % pid,
		"rm -rf _update/backup; mkdir -p _update/backup/_update",
		"[ -f _update/installed.json ] && cp _update/installed.json _update/backup/_update/; [ -f _update/version.json ] && cp _update/version.json _update/backup/_update/"])
	for rel in changed:
		var d: String = rel.get_base_dir()
		if d != "": L.append("mkdir -p %s %s" % [_q("_update/backup/" + d), _q(d)])
		L.append("[ -f %s ] && mv -f %s %s" % [_q(rel), _q(rel), _q("_update/backup/" + rel)])
		L.append("mv -f %s %s" % [_q("_update/new/" + rel), _q(rel)])
	for rel in removed:
		var d2: String = rel.get_base_dir()
		if d2 != "": L.append("mkdir -p %s" % _q("_update/backup/" + d2))
		L.append("[ -f %s ] && mv -f %s %s" % [_q(rel), _q(rel), _q("_update/backup/" + rel)])
	L.append("chmod +x %s" % _q(exe))
	L.append("mv -f _update/installed.new.json _update/installed.json; mv -f _update/version.new.json _update/version.json")
	L.append("echo 0 > _update/boot_check")
	L.append("nohup ./%s%s >/dev/null 2>&1 &" % [_q(exe), _user_args(true)])
	return "\n".join(L) + "\n"

## _update/backup のファイルを元にもどす(新しい版でタイトルまで行けなかったとき)。
## 本体だけなら、まだ読んでいないのでその場でもどす。入口(exe・<名前>.pck)もあるなら、スクリプトでもどして起動し直す。
## もどした版は bad_version に書いて、次の版が出るまで取り直さない(同じこわれた版を何度もとらない)。
func _restore_backup() -> void:
	var bk := local_path("_update/backup")
	_write(local_path("_update/bad_version"), read_version())
	_log("ひとつ前の版にもどす(始められなかった版 %s)" % read_version())
	var entrance := false
	for n in DirAccess.get_files_at(bk):
		if n != "": entrance = true
	for n in DirAccess.get_directories_at(bk):       # C# の部品(data_… フォルダ)だけが変わった版も、スクリプトでもどして起動し直す
		if n != "_update": entrance = true
	if not entrance:
		for n in DirAccess.get_files_at(bk.path_join("_update")):
			DirAccess.copy_absolute(bk.path_join("_update").path_join(n), local_path("_update/" + n))
		if not FileAccess.file_exists(bk.path_join(BODY_PATCH)) and FileAccess.file_exists(local_path(BODY_PATCH)):
			DirAccess.remove_absolute(local_path(BODY_PATCH))
		DirAccess.remove_absolute(local_path("_update/boot_check"))
		just_updated = false
		return
	_quitting = true
	var exe := OS.get_executable_path().get_file()
	var pid := OS.get_process_id()
	if OS.get_name() == "Windows":
		var s := "\r\n".join(PackedStringArray(["@echo off", "chcp 65001 >nul", "cd /d \"%~dp0..\"", ":wait",
			"tasklist /FI \"PID eq %d\" 2>nul | find \"%d\" >nul && (timeout /t 1 /nobreak >nul & goto wait)" % [pid, pid],
			"if not exist \"_update\\backup\\_update\\patch.pck\" del /q \"_update\\patch.pck\" 2>nul",
			"xcopy /e /y /q \"_update\\backup\\*\" \".\\\" >nul", "del /q \"_update\\boot_check\" 2>nul", "start \"\" \"%s\"" % exe])) + "\r\n"
		var sp := local_path("_update/restore.cmd"); _write(sp, s)
		OS.create_process("cmd.exe", ["/c", sp])
	else:
		var s2 := "#!/bin/sh\ncd \"$(dirname \"$0\")/..\" || exit 1\nwhile kill -0 %d 2>/dev/null; do sleep 0.5; done\n" % pid \
			+ "[ -f _update/backup/_update/patch.pck ] || rm -f _update/patch.pck\ncp -rf _update/backup/. .\nrm -f _update/boot_check\nnohup ./%s >/dev/null 2>&1 &\n" % _q(exe)
		var sp2 := local_path("_update/restore.sh"); _write(sp2, s2)
		OS.create_process("/bin/sh", [sp2])
	# 古いのを読んだまま進まないよう、すぐ閉じる
	(Engine.get_main_loop() as SceneTree).quit.call_deferred()

## Windows では _update を隠しフォルダにする(エクスプローラーに出ない)
static func _hide_update_dir() -> void:
	if OS.get_name() == "Windows":
		OS.create_process("attrib", ["+h", local_path("_update")])

## ---- 小さな道具 ----
## 何が起きたかを _update/log.txt に 1 行ずつ残す(作者の PC ではターミナルを見られないので、あとで読んで調べる用)
static func _log(msg: String) -> void:
	if not (OS.has_feature("template") and not OS.has_feature("web")): return
	var p := local_path("_update/log.txt")
	DirAccess.make_dir_recursive_absolute(local_path("_update"))
	var f := FileAccess.open(p, FileAccess.READ_WRITE) if FileAccess.file_exists(p) else FileAccess.open(p, FileAccess.WRITE)
	if f == null: return
	if f.get_length() > 200_000: f.close(); f = FileAccess.open(p, FileAccess.WRITE)   # 大きくなったら最初から
	f.seek_end()
	f.store_line("%s pid=%d %s" % [Time.get_datetime_string_from_system(), OS.get_process_id(), msg])
	f.close()

static func _read_json(path: String):
	if not FileAccess.file_exists(path): return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f: f.store_string(text); f.close()

static func _rm_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path): return
	var d := DirAccess.open(path)
	for n in d.get_files(): DirAccess.remove_absolute(path.path_join(n))
	for n in d.get_directories(): _rm_tree(path.path_join(n))
	DirAccess.remove_absolute(path)

static func _bad_version() -> String:
	var p := local_path("_update/bad_version")
	return FileAccess.get_file_as_string(p).strip_edges() if FileAccess.file_exists(p) else ""

## 0.1.1 までの置き方の残り(フォルダに見えていた記録・差分・ひとつ前の版)を片づける。
## 0.1.1 の係は差分を ゲームのフォルダ/patch.pck から読んでいたので、0.1.2〜0.1.5 の差分は読まれていなかった(2026-12-03 に分かった)
func _clean_old_layout() -> void:
	if not FileAccess.file_exists(local_path("_update/installed.json")): return
	for n in ["installed.json", "version.json", "patch.pck"]:
		if FileAccess.file_exists(local_path(n)): DirAccess.remove_absolute(local_path(n))
	if DirAccess.dir_exists_absolute(local_path("_backup")): _rm_tree(local_path("_backup"))

## 配る前の点検用(tools/release.py):いま動いているコードの指紋(res://scripts の .gdc の sha256)を書いて終わる。
## 土台+差分を本当に起動して、中身が今のコードになっているかを確かめる
func _scan_gdc(dir: String, files: Dictionary) -> void:
	var d := DirAccess.open("res://" + dir)
	if d == null: return
	for n in d.get_files():
		if n.ends_with(".gdc"): files[dir + "/" + n] = FileAccess.get_sha256("res://%s/%s" % [dir, n])
	for sub in d.get_directories(): _scan_gdc(dir + "/" + sub, files)

func _report_build(out: String) -> void:
	var files := {}
	_scan_gdc("scripts", files)     # 下のフォルダ(scripts/battle・ui・fx)も。前は scripts/ の直下だけで、点検が「今のコードと違う」で止まっていた
	_write(out, JSON.stringify({"patch_loaded": FileAccess.file_exists(local_path(BODY_PATCH)) and read_installed().has(BODY_PATCH),
		"files": files}, "  "))
	get_tree().quit()
