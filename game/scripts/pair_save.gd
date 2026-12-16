extends RefCounted
class_name PairSave
## 2 人セットのセーブ(相棒ごと)。user://pair_save.json に、2 人の印の組(Nest と同じ名前「印A+印B」)ごとに 1 つ。くわしくは docs/設計図/部屋.md。
## 中身:{"run": 途中の続き(rules/run_save.gd の形。null = 無い), "marks": [席 0 の印, 席 1 の印], "at": しまった時(秒), "clears": [{"id", "at"}]}
## しまう:サーバーの "run" に save(地図・ごほうび・休む・宝・店・ふしぎ・章の終わり)が来るたび、2 人の端末の両方で(keep)。
## 全部クリア("run" の cleared)→ 続きは null にして、クリアの記録(回数と日付)を足す。思い出の品と部屋(Nest)は別で、消さない。
## 続ける:待ち合いで 2 人の印が分かったら、この 2 人のセーブを出す(offer)→ サーバーが新しいほうを使う →「つづきから」。
## 消えない保存:部屋の「記録」の合言葉・ファイルに いっしょに入る(Nest.export_code・import_code)。試し(Gfx.no_save)のときは書かない。

const PATH := "user://pair_save.json"
const VERSION := 1
const MAX_CLEARS := 100      # クリアの記録をいくつまで覚えるか(古い物から捨てる)

static var _d := {}
static var _loaded := false

static func _load() -> void:
	if _loaded: return
	_loaded = true
	_d = SaveFile.read(PATH, VERSION)
	if not (_d.get("pairs") is Dictionary): _d["pairs"] = {}

static func _save() -> void:
	if Gfx.no_save: return
	SaveFile.write(PATH, _d, VERSION)

## 2 人の印の組の名前(並べかえて + でつなぐ。Nest.key と同じ)
static func key_of(marks: Array) -> String:
	var a := [str(marks[0]), str(marks[1])]; a.sort()
	return "%s+%s" % a

static func _entry(k: String) -> Dictionary:
	_load()
	if not (_d["pairs"].get(k) is Dictionary): _d["pairs"][k] = {"run": null, "marks": [], "at": 0, "clears": []}
	return _d["pairs"][k]

## サーバーの "run" を受けたとき(章の画面):save があれば しまう・cleared ならクリアの記録
static func keep(msg: Dictionary, seat: int) -> void:
	var marks = msg.get("pair")
	if not (marks is Array) or marks.size() != 2 or seat < 0 or seat > 1 or str(marks[seat]) != Nest.me(): return
	var e := _entry(key_of(marks))
	var now := int(Time.get_unix_time_from_system())
	if msg.get("save") is Dictionary:
		e["run"] = msg["save"]; e["marks"] = [str(marks[0]), str(marks[1])]; e["at"] = now
	elif msg.get("cleared") is String:
		e["run"] = null; e["at"] = now
		if not e["clears"].any(func(c): return c is Dictionary and c.get("id") == msg["cleared"]):
			e["clears"].append({"id": msg["cleared"], "at": now})
			if e["clears"].size() > MAX_CLEARS: e["clears"] = e["clears"].slice(-MAX_CLEARS)
	else:
		return
	_save()

## この 2 人の続き({} = 無い)
static func resume_of(marks: Array) -> Dictionary:
	_load()
	var e = _d["pairs"].get(key_of(marks))
	return e if e is Dictionary and e.get("run") is Dictionary else {}

## 待ち合いで 2 人の印が分かったとき:続きがあればサーバーへ出す。出したら true
static func offer(net, marks: Array) -> bool:
	if net == null or not net.has_method("send_offer"): return false
	var e := resume_of(marks)
	if e.is_empty(): return false
	net.send_offer(e["run"], e["marks"], int(e["at"]))
	return true

## 部屋の「記録」の 1 行に出す物:{"chapter": 続きの章(0 = 無い), "clears": 回数, "at": 秒}
static func summary(k: String) -> Dictionary:
	_load()
	var e = _d["pairs"].get(k)
	if not (e is Dictionary): return {"chapter": 0, "clears": 0, "at": 0}
	var r = e.get("run")
	return {"chapter": int(r.get("chapter", 0)) if r is Dictionary else 0, "clears": (e.get("clears", []) as Array).size() if e.get("clears") is Array else 0, "at": int(e.get("at", 0))}

## セーブのある組の名前
static func keys() -> Array:
	_load()
	return _d["pairs"].keys()

## 合言葉・ファイルに入れる物(無ければ null)
static func export_entry(k: String):
	_load()
	var e = _d["pairs"].get(k)
	return e.duplicate(true) if e is Dictionary else null

## 合言葉・ファイルから:組 k へ(書き出した端末の印 their_me が この端末の印に変わったときは、セーブの印も変える)。
## すでにあれば、続きは しまった時の新しいほう・クリアの記録は足し合わせ
static func import_entry(k: String, raw, their_me: String) -> void:
	if not (raw is Dictionary): return
	var marks = raw.get("marks")
	var r = raw.get("run")
	if not (marks is Array) or marks.size() != 2: marks = []
	marks = marks.map(func(m): return Nest.me() if str(m) == their_me and not k.split("+").has(their_me) else str(m))
	var e := _entry(k)
	var at := int(raw.get("at", 0)) if typeof(raw.get("at")) in [TYPE_INT, TYPE_FLOAT] else 0
	if r is Dictionary and marks.size() == 2 and key_of(marks) == k and (not (e["run"] is Dictionary) or at > int(e["at"])):
		e["run"] = r; e["marks"] = marks; e["at"] = at
	var cl = raw.get("clears")
	if cl is Array:
		for c in cl:
			if c is Dictionary and c.get("id") is String and not e["clears"].any(func(x): return x.get("id") == c["id"]):
				e["clears"].append({"id": c["id"], "at": int(c.get("at", 0)) if typeof(c.get("at")) in [TYPE_INT, TYPE_FLOAT] else 0})
	_save()
