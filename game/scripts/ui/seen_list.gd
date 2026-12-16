extends RefCounted
## 「もう見た物」の一覧を user:// に覚える(見た札 CardBook・見た話 StoryBook が使う。この端末で、席ごとではない)。
## ファイルの形(SaveFile):{"version": 1, "seen": {名前: true}}。版 0(版のない形)は {名前: true} がそのまま並んでいた。
## 試し(Gfx.no_save)のときは書かない(覚えるのは このプロセスの間だけ)。

const VERSION := 1

var path: String
var _seen := {}
var _loaded := false

func _init(file_path: String) -> void:
	path = file_path

func seen(key: String) -> bool:
	_load()
	return _seen.has(key)

func mark(key: String) -> void:
	_load()
	_seen[key] = true
	if Gfx.no_save: return
	SaveFile.write(path, {"seen": _seen}, VERSION)

## 試し用:見たことを全部わすれる(ファイルは消さない)
func forget() -> void:
	_loaded = true
	_seen = {}

func _load() -> void:
	if _loaded: return
	_loaded = true
	var d := SaveFile.read(path, VERSION, _migrate)
	if d.get("seen") is Dictionary: _seen = d["seen"]

static func _migrate(d: Dictionary, from: int) -> Dictionary:
	if from < 1: return {"seen": d}
	return d
