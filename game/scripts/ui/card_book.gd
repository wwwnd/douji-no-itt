extends RefCounted
class_name CardBook
## 見たことのある札(はじめて手札に出たときだけ説明の窓を出す)。user://seen_cards.json に覚える(席ごとではなく この端末で)。
## 試し(Gfx.no_save)のときは書かない(覚えるのは このプロセスの間だけ)。

const PATH := "user://seen_cards.json"
const VERSION := 1   # ファイルの形の版(SaveFile):{"version": 1, "seen": {札: true}}
static var _seen := {}
static var _loaded := false

static func _load() -> void:
	if _loaded: return
	_loaded = true
	var d := SaveFile.read(PATH, VERSION, _migrate)
	if d.get("seen") is Dictionary: _seen = d["seen"]

## 版 0(前の形)は {札: true} がそのまま並んでいた
static func _migrate(d: Dictionary, from: int) -> Dictionary:
	if from < 1: return {"seen": d}
	return d

static func seen(base: String) -> bool:
	_load()
	return _seen.has(base)

static func mark(base: String) -> void:
	_load()
	_seen[base] = true
	if Gfx.no_save: return
	SaveFile.write(PATH, {"seen": _seen}, VERSION)

## 試し用:見たことを全部わすれる(ファイルは消さない)
static func forget() -> void:
	_loaded = true
	_seen = {}
