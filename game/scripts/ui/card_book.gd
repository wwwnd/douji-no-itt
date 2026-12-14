extends RefCounted
class_name CardBook
## 見たことのある札(はじめて手札に出たときだけ説明の窓を出す)。user://seen_cards.json に覚える(席ごとではなく この端末で)。
## 試し(Gfx.no_save)のときは書かない(覚えるのは このプロセスの間だけ)。

const PATH := "user://seen_cards.json"
static var _seen := {}
static var _loaded := false

static func _load() -> void:
	if _loaded: return
	_loaded = true
	if not FileAccess.file_exists(PATH): return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary: _seen = d

static func seen(base: String) -> bool:
	_load()
	return _seen.has(base)

static func mark(base: String) -> void:
	_load()
	_seen[base] = true
	if Gfx.no_save: return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(_seen))

## 試し用:見たことを全部わすれる(ファイルは消さない)
static func forget() -> void:
	_loaded = true
	_seen = {}
