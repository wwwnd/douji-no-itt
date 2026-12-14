extends RefCounted
class_name StoryBook
## 見た話(はじめの話 "prologue" など)。user://seen_story.json に覚える(この端末で)。見たら次の回からは出さない。
## 試し(Gfx.no_save)のときは書かない(覚えるのは このプロセスの間だけ)。

const PATH := "user://seen_story.json"
const VERSION := 1   # ファイルの形の版(SaveFile):{"version": 1, "seen": {話: true}}
static var _seen := {}
static var _loaded := false

static func _load() -> void:
	if _loaded: return
	_loaded = true
	var d := SaveFile.read(PATH, VERSION, _migrate)
	if d.get("seen") is Dictionary: _seen = d["seen"]

## 版 0(版のない形)はまだ書いたことがない。来たら {話: true} の並びとして読む
static func _migrate(d: Dictionary, from: int) -> Dictionary:
	if from < 1: return {"seen": d}
	return d

static func seen(key: String) -> bool:
	_load()
	return _seen.has(key)

static func mark(key: String) -> void:
	_load()
	_seen[key] = true
	if Gfx.no_save: return
	SaveFile.write(PATH, {"seen": _seen}, VERSION)

## 試し用:見たことを全部わすれる(ファイルは消さない)
static func forget() -> void:
	_loaded = true
	_seen = {}
