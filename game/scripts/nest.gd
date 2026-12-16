extends RefCounted
class_name Nest
## 2 人の部屋(相棒ごと)。思い出の品と、どこに飾ったか。user://nest.json に覚える(この端末で)。くわしくは docs/設計図/部屋.md。
## 相棒は端末の印(me)で見分ける:相棒ごとに別の部屋(知らない相手と遊ぶと新しい部屋)。部屋は 2 人の端末の両方に同じ物を持つ。
## はじめ:地図に来たら "hi"(印だけ)→ 受けた側が部屋を送る。待ち合いに入るたび相棒をわすれる(new_partner)。
## そろえ方:つながっている間、変えるたびに部屋をまるごと相棒へ送る("pal" kind "nest")。数 n の大きいほうが勝つ(同じなら印の大きいほう)。
##   受けた物が古ければ、こちらの部屋を送り返す(reply。返事には返さない)。品は 2 人の分を足し合わせる(どちらかが持てば 2 人の物)。
## 消えない保存:部屋 1 つ(相棒 1 人分)を「合言葉」(CODE_HEAD + base64 の JSON)にして書き出し・読みこみ(export_code・import_code)。
##   2 人のセーブ(途中の続き・クリアの記録。scripts/pair_save.gd)も同じ合言葉に入る。
## 試し(Gfx.no_save)のときは書かない。相棒の印が分からない間(手もとの試し)は "solo" の部屋。

const KD := preload("res://rules/data/keepsake_data.gd")
const PATH := "user://nest.json"
const VERSION := 1   # {"version": 1, "me": 印, "pairs": {部屋の名前: {"items": [品], "spots": {所: 品}, "n": 数, "at": 最後に変えた時(秒)}}}
const CODE_HEAD := "LT1-"   # 合言葉のはじめ(形を変えたら数を上げる)
const ID_MAX := 32

static var _d := {}
static var _loaded := false
static var mate := ""          # いまの相棒の印("" = まだ知らない)
static var mate_here := false  # 相棒がいま部屋にいる
static var rev := 0            # 変わるたびに +1(部屋の画面が見て描き直す)
static var note := ""          # 最後の知らせ(相棒が動かした など)。画面が出したら消す
static var net = null          # 送り先(地図の画面が入れる・戦いへ行くときも同じ物)

static func _load() -> void:
	if _loaded: return
	_loaded = true
	_d = SaveFile.read(PATH, VERSION)
	if not (_d.get("me") is String) or str(_d["me"]).length() < 8:
		_d["me"] = Crypto.new().generate_random_bytes(8).hex_encode()
	if not (_d.get("pairs") is Dictionary): _d["pairs"] = {}

static func _save() -> void:
	if Gfx.no_save: return
	SaveFile.write(PATH, _d, VERSION)

static func me() -> String:
	_load()
	return str(_d["me"])

## いまの部屋の名前:2 人の印を並べた物(どちらの端末でも同じ)
static func key() -> String:
	if mate == "": return "solo"
	var a := [me(), mate]; a.sort()
	return "%s+%s" % a

## いまの部屋({"items", "spots", "n"})。無ければ作る
static func room() -> Dictionary:
	_load()
	var k := key()
	if not (_d["pairs"].get(k) is Dictionary): _d["pairs"][k] = {"items": [], "spots": {}, "n": 0}
	return _d["pairs"][k]

static func items() -> Array: return room()["items"]
static func item_at(spot: String) -> String: return str(room()["spots"].get(spot, ""))
static func spot_of(item: String) -> String:
	var s: Dictionary = room()["spots"]
	for k in s:
		if s[k] == item: return k
	return ""

static func _changed(send := true) -> void:
	room()["at"] = int(Time.get_unix_time_from_system())
	rev += 1
	_save()
	if send: send_room()

## 品をもらう(もう持っていれば何もしない)。空いている所(SPOTS の順)に置く。新しく入ったら true
static func gain(item: String) -> bool:
	if not KD.ITEMS.has(item) or items().has(item): return false
	var r := room()
	r["items"].append(item)
	_place_loose(r)
	r["n"] = int(r["n"]) + 1
	_changed()
	return true

## 品を所へ動かす。そこに別の品があれば入れかえる
static func move(item: String, spot: String) -> void:
	if not items().has(item) or not KD.SPOTS.has(spot): return
	var r := room()
	var from := spot_of(item)
	var other := item_at(spot)
	if from == spot: return
	r["spots"].erase(from)
	if other != "" and from != "": r["spots"][from] = other
	r["spots"][spot] = item
	r["n"] = int(r["n"]) + 1
	note = ""
	_changed()

## 置き場所の無い品を、空いている所へ(所が足りなければ しまったまま)
static func _place_loose(r: Dictionary) -> void:
	for it in r["items"]:
		var placed := false
		for s in r["spots"]:
			if r["spots"][s] == it: placed = true
		if placed: continue
		for s in KD.SPOTS:
			if not r["spots"].has(s): r["spots"][s] = it; break

# ---- 通信 ----
## 部屋をまるごと相棒へ(reply = 古い物を受けたときの返事)
static func send_room(reply := false) -> void:
	if net == null or not net.has_method("send_pal"): return
	var r := room()
	net.send_pal({"kind": "nest", "id": me(), "reply": reply, "nest": {"items": r["items"], "spots": r["spots"], "n": r["n"]}})

## 地図に来たとき:相棒に自分の印を知らせる(受けた相棒が部屋を送ってくる)
static func hello() -> void:
	if net == null or not net.has_method("send_pal"): return
	net.send_pal({"kind": "hi", "id": me()})

## 新しい部屋(待ち合い)に入るとき:前の相棒をわすれる(ちがう相手の部屋をまぜない)
static func new_partner() -> void:
	mate = ""; mate_here = false; note = ""; rev += 1

## 部屋に入った・出た(相棒の地図に「相棒が部屋にいる」)
static func send_here(inside: bool) -> void:
	if net == null or not net.has_method("send_pal"): return
	net.send_pal({"kind": "in" if inside else "out", "id": me()})

## 相棒から届いた "pal"
static func receive(msg: Dictionary) -> void:
	var id = msg.get("id")
	if not (id is String) or id.length() < 8 or id.length() > ID_MAX or id == me(): return
	if id != mate:
		mate = id; mate_here = false; rev += 1
	match str(msg.get("kind", "")):
		"hi": send_room()      # 相棒が地図に来た:この 2 人の部屋を送る
		"in": mate_here = true; rev += 1
		"out": mate_here = false; rev += 1
		"nest":
			var newer := merge(msg.get("nest"), id)
			if not newer and not bool(msg.get("reply", false)): send_room(true)

## 相棒の部屋を合わせる。相棒のほうが新しければ true(置き場所は相棒の物になる)
static func merge(raw, their_id: String) -> bool:
	var t := _clean(raw)
	if t.is_empty(): return false
	var r := room()
	var before := JSON.stringify(r)
	var newer := _join(r, t, int(t["n"]) > int(r["n"]) or (int(t["n"]) == int(r["n"]) and their_id > me()))
	if JSON.stringify(r) != before:
		if newer: note = "相棒が部屋を飾りかえた"
		_changed(false)
	return newer

## よそから来た部屋を確かめた形に({"items", "spots", "n"}。形がちがえば {})
static func _clean(raw) -> Dictionary:
	if not (raw is Dictionary): return {}
	var items := []
	var ri = raw.get("items", [])
	if ri is Array:
		for it in ri:
			if it is String and KD.ITEMS.has(it) and not items.has(it): items.append(it)
	var spots := {}
	var sp = raw.get("spots", {})
	if sp is Dictionary:
		for s in sp:
			if KD.SPOTS.has(s) and sp[s] is String and items.has(sp[s]) and not spots.values().has(sp[s]): spots[s] = sp[s]
	var n := maxi(0, int(raw.get("n", 0))) if typeof(raw.get("n")) in [TYPE_INT, TYPE_FLOAT] else 0
	return {"items": items, "spots": spots, "n": n}

## 部屋 r に t を足す:品は足し合わせ、take なら置き場所と数は t の物。take を返す
static func _join(r: Dictionary, t: Dictionary, take: bool) -> bool:
	if take:
		r["spots"] = t["spots"]
		r["n"] = t["n"]
	for it in t["items"]:
		if not r["items"].has(it): r["items"].append(it)
	_place_loose(r)
	return take

# ---- 相棒ごとの一覧・書き出し・読みこみ(部屋の画面の「記録」) ----
## 部屋の一覧(品のある部屋・2 人のセーブのある組・いまの部屋。新しい順):
## [{"key", "mate": 相棒の印, "items": 数, "at": 秒, "now": いまの部屋か, "chapter": 続きの章(0 = 無い), "clears": クリアの回数}]
static func slots() -> Array:
	_load()
	var out := []
	var ks: Array = _d["pairs"].keys()
	for k in PairSave.keys():
		if not ks.has(k) and k.split("+").has(me()): ks.append(k)
	for k in ks:
		var r = _d["pairs"].get(k, {})
		if not (r is Dictionary): continue
		var cnt: int = (r.get("items", []) as Array).size() if r.get("items") is Array else 0
		var ps := PairSave.summary(k)
		if cnt == 0 and k != key() and ps["chapter"] == 0 and ps["clears"] == 0: continue
		out.append({"key": k, "mate": _other(k, me()), "items": cnt, "at": maxi(int(r.get("at", 0)), ps["at"]), "now": k == key(),
			"chapter": ps["chapter"], "clears": ps["clears"]})
	out.sort_custom(func(a, b): return a["now"] if a["now"] != b["now"] else a["at"] > b["at"])
	return out

## 部屋の名前 k の、印 id でないほう("solo" なら "")
static func _other(k: String, id: String) -> String:
	var p := k.split("+")
	if p.size() != 2: return ""
	return p[1] if p[0] == id else p[0]

## 部屋 k を合言葉に
static func export_code(k: String) -> String:
	_load()
	var r = _d["pairs"].get(k)
	var pair = PairSave.export_entry(k)
	if not (r is Dictionary):
		if pair == null: return ""
		r = {}
	var d := {"me": me(), "key": k, "nest": {"items": r.get("items", []), "spots": r.get("spots", {}), "n": r.get("n", 0)}}
	if pair != null: d["pair"] = pair
	return CODE_HEAD + Marshalls.utf8_to_base64(JSON.stringify(d))

## 合言葉(またはファイルの中身)を読みこむ。うまくいけば部屋の名前、だめなら ""。
## 部屋の名前に この端末の印があれば その部屋へ足す/無くて この端末に品のある部屋が 1 つも無ければ 書き出した端末の印を引きつぐ
## (消えたあとの もどし:相棒からは前と同じ人に見える)/それ以外は 相棒の印 + この端末の印 の部屋へ。
## 同じ部屋がもうあれば 品は足し合わせ、置き場所は 変えた数の多いほう。
static func import_code(text: String) -> String:
	_load()
	var s := text.strip_edges().replace("\n", "").replace("\r", "").replace(" ", "")
	var at := s.find(CODE_HEAD)
	if at < 0: return ""
	var j := JSON.new()
	if j.parse(Marshalls.base64_to_utf8(s.substr(at + CODE_HEAD.length()))) != OK or not (j.data is Dictionary): return ""
	var d: Dictionary = j.data
	var t := _clean(d.get("nest"))
	var their_me := str(d.get("me", ""))
	var k := str(d.get("key", ""))
	if t.is_empty() or their_me.length() < 8 or their_me.length() > ID_MAX: return ""
	if k != "solo":
		var p := k.split("+")
		if p.size() != 2 or not p.has(their_me) or p[0].length() < 8 or p[1].length() < 8 or p[0].length() > ID_MAX or p[1].length() > ID_MAX: return ""
		if not p.has(me()):
			if slots().all(func(x): return x["items"] == 0):
				_d["me"] = their_me                     # 消えたあとの もどし:前の印を引きつぐ
				_d["pairs"] = {}
			else:
				var a := [me(), _other(k, their_me)]; a.sort()
				k = "%s+%s" % a
	if not (_d["pairs"].get(k) is Dictionary): _d["pairs"][k] = {"items": [], "spots": {}, "n": 0}
	var r: Dictionary = _d["pairs"][k]
	_join(r, t, int(t["n"]) >= int(r["n"]))
	r["at"] = int(Time.get_unix_time_from_system())
	if k != "solo" and d.has("pair"): PairSave.import_entry(k, d["pair"], their_me)
	rev += 1
	_save()
	if k == key() or str(_d["me"]) == their_me:
		hello()        # 印を引きついだときも 相棒が知る
	if k == key(): send_room()
	return k

## 試し用:部屋を全部わすれる(ファイルは消さない)
static func forget() -> void:
	_loaded = true
	_d = {"me": Crypto.new().generate_random_bytes(8).hex_encode(), "pairs": {}}
	mate = ""; mate_here = false; rev += 1
