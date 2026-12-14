extends RefCounted
class_name Sfx
## 効果音を鳴らす所(1 か所)。使い方:Sfx.play(self, "card_decide")
## 音は tools/make_sfx.py が合成で作る(game/assets/sfx/*.ogg)。一覧と使う所は docs/設計図/音.md。
## 作者の希望(2026-12-14):優しい・小さめ・低め。全体の大きさは VOLUME_DB、1 つずつの差は TRIM_DB だけで直す。
## 同じ音が続くとき(歩く・札を選ぶ)は高さを少しだけ揺らして、くり返しの耳ざわりを消す。

const DIR := "res://assets/sfx/"
const NAMES := ["ui_tap", "ui_back", "card_select", "card_unselect", "card_decide", "partner_decide", "cards_flip",
	"step", "bump", "sew", "kindle", "shine", "combo", "chord", "enemy_warn", "enemy_attack", "enemy_restore",
	"hurt", "block", "down", "revive", "map_step", "reward", "relic", "page_turn", "tick"]
const VOLUME_DB := -4.0          # 全体(小さめ)。設定の「効果音の大きさ」はこれに足す
const TRIM_DB := {}              # 1 つだけ大きい・小さいとき:{"tick": -2.0}
const WOBBLE := {"step": 0.04, "card_select": 0.03, "map_step": 0.03, "ui_tap": 0.02}   # 高さの揺れ(割合)
const VOICES := 8                # 同時に鳴らせる数

static var user_db := 0.0        # 設定の「効果音の大きさ」(dB)
static var muted := false
static var _cache := {}
static var _pool: Array[AudioStreamPlayer] = []
static var _next := 0

static func stream(name: String) -> AudioStream:
	if not _cache.has(name):
		var p := DIR + name + ".ogg"
		_cache[name] = load(p) if ResourceLoader.exists(p) else null
	return _cache[name]

static func play(from: Node, name: String) -> void:
	if muted or from == null or not from.is_inside_tree(): return
	var st := stream(name)
	if st == null:
		push_warning("効果音が無い: " + name); return
	var pl := _player(from.get_tree())
	pl.stream = st
	pl.volume_db = VOLUME_DB + user_db + float(TRIM_DB.get(name, 0.0))
	var w: float = WOBBLE.get(name, 0.0)
	pl.pitch_scale = 1.0 + randf_range(-w, w)
	pl.play()

static func _player(tree: SceneTree) -> AudioStreamPlayer:
	_pool = _pool.filter(func(p): return is_instance_valid(p))
	var holder := tree.root.get_node_or_null("SfxPlayers")
	if holder == null:
		holder = Node.new(); holder.name = "SfxPlayers"
		holder.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child(holder)
		_pool.clear()
	if _pool.size() < VOICES:
		var p := AudioStreamPlayer.new(); holder.add_child(p); _pool.append(p); return p
	_next = (_next + 1) % _pool.size()
	return _pool[_next]
