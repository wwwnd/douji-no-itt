extends Node
class_name Bgm
## BGM を流す所(1 か所)。使い方:Bgm.play(self, "battle")・Bgm.stop(self)。場面が変わっても /root/BgmPlayer が鳴らし続ける。
## 曲は作者の Suno(docs/設計図/BGM.md)。tools/make_bgm.py が、くり返し用に整えて game/assets/bgm/<名前>.ogg に書く。
## 大きさは効果音より控えめ。全体は VOLUME_DB、1 曲ずつの差は TRIM_DB だけで直す。設定「BGM の大きさ」と「音を消す」に連動する。

const DIR := "res://assets/bgm/"
const NODE_NAME := "BgmPlayer"
## くり返しの頭(秒)。終わりまで来たらここへもどる(make_bgm.py が出した値)。-1 = くり返さない(勝ち・負け)
const LOOP_FROM := {"title": 33.1, "explore": 2.8, "battle": 22.3, "boss": 2.0, "win": -1.0, "lose": -1.0}
const VOLUME_DB := -12.0         # ファイルは -20 LUFS にそろえてある → 鳴る大きさは約 -32 LUFS(効果音を隠さない)
const TRIM_DB := {}              # 1 曲だけ大きい・小さいとき:{"boss": -2.0}
const FADE := 1.2                # 入れかわりの秒

static var user := 1.0           # 設定の「BGM の大きさ」(0〜1)
static var muted := false
static var _cache := {}
static var _made: Bgm

var current := ""
var _pl: Array[AudioStreamPlayer] = []
var _gain := [0.0, 0.0]
var _goal := [0.0, 0.0]
var _speed := [1.0, 1.0]
var _on := 0

static func stream(name: String) -> AudioStream:
	if not _cache.has(name):
		var p := DIR + name + ".ogg"
		var st = load(p) if ResourceLoader.exists(p) else null
		if st is AudioStreamOggVorbis:
			st.loop = LOOP_FROM.get(name, -1.0) >= 0.0
			st.loop_offset = maxf(0.0, LOOP_FROM.get(name, 0.0))
		_cache[name] = st
	return _cache[name]

## いま BGM が聞こえる設定か(聞こえないときは、代わりに効果音を鳴らす所がある)
static func audible() -> bool:
	return not muted and user > 0.0

static func play(from: Node, name: String, fade := FADE) -> void:
	var n := _node(from, true)
	if n: n._switch(name, fade)

static func stop(from: Node, fade := FADE) -> void:
	var n := _node(from, false)
	if n: n._switch("", fade)

static func _node(from: Node, make: bool) -> Bgm:
	if from == null or not from.is_inside_tree(): return null
	var root := from.get_tree().root
	var n = root.get_node_or_null(NODE_NAME)
	if n == null and is_instance_valid(_made): n = _made     # 作ったばかりで、まだ足されていない
	if n == null and make:
		n = Bgm.new(); n.name = NODE_NAME
		root.add_child.call_deferred(n)      # 場面の _ready の中からは、すぐには足せない
		_made = n
	return n

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new(); p.volume_db = -80.0
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM     # ブラウザ版の既定(sample)では OGG がくり返さない
		add_child(p); _pl.append(p)

func _ready() -> void:
	if current != "": _pl[_on].play()        # 足される前に play が呼ばれていたとき

func _switch(name: String, fade: float) -> void:
	if name == current: return
	current = name
	_goal[_on] = 0.0; _speed[_on] = 1.0 / maxf(0.05, fade)
	if name == "": return
	_on = 1 - _on
	var st := stream(name)
	if st == null:
		push_warning("BGM が無い: " + name); return
	var p := _pl[_on]
	p.stream = st
	var jingle: bool = LOOP_FROM.get(name, -1.0) < 0.0
	_gain[_on] = 1.0 if jingle else 0.0       # 短い曲は頭から聞かせる
	_goal[_on] = 1.0; _speed[_on] = 1.0 / maxf(0.05, fade)
	_apply(_on)
	if is_inside_tree(): p.play()

func _process(dt: float) -> void:
	for i in 2:
		if not _pl[i].playing: continue
		_gain[i] = move_toward(_gain[i], _goal[i], _speed[i] * dt)
		_apply(i)
		if _gain[i] <= 0.0 and _goal[i] <= 0.0: _pl[i].stop()

func _apply(i: int) -> void:
	var k: float = _gain[i] * user * (0.0 if muted else 1.0)
	_pl[i].volume_db = VOLUME_DB + float(TRIM_DB.get(current if i == _on else "", 0.0)) + linear_to_db(k) if k > 0.001 else -80.0
