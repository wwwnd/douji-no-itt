extends Node
class_name Bgm
## BGM を流す所(1 か所)。使い方:Bgm.play(self, "battle")・Bgm.stop(self)。場面が変わっても /root/BgmPlayer が鳴らし続ける。
## 曲は作者の Suno(docs/設計図/BGM.md)。tools/make_bgm.py が、くり返し用に整えて game/assets/bgm/<名前>.ogg に書く。
## 大きさは効果音より控えめ。全体は VOLUME_DB、1 曲ずつの差は TRIM_DB だけで直す。設定「BGM の大きさ」と「音を消す」に連動する。
## ブラウザ版は Godot で鳴らさず、ページの Web Audio に OGG をわたして鳴らす(WEB_JS):スレッドなしの Godot は、STREAM だと 1 フレームごとに
## 音を混ぜるので 絵が重いと とぎれ、SAMPLE だと 曲の頭で 全部を一度に ほどいて止まり(戦いの入りで 0.4 秒)、くり返しも LOOP_FROM を使わない。
## Web Audio は 別のスレッドで ほどき・鳴らし・くり返す(loopStart)ので、絵の重さに左右されない。OGG は importer="keep" でそのまま持つ。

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
var _web: JavaScriptObject       # ブラウザ版:ページの Web Audio で鳴らす所(WEB_JS)
var _web_last := -1.0

static func stream(name: String) -> AudioStream:
	if not _cache.has(name):
		var b := bytes(name)
		var st = AudioStreamOggVorbis.load_from_buffer(b) if not b.is_empty() else null
		if st is AudioStreamOggVorbis:
			st.loop = LOOP_FROM.get(name, -1.0) >= 0.0
			st.loop_offset = maxf(0.0, LOOP_FROM.get(name, 0.0))
		_cache[name] = st
	return _cache[name]

## OGG のファイルそのもの(importer="keep" なので、書き出しにも そのまま入る)
static func bytes(name: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(DIR + name + ".ogg")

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
	if OS.has_feature("web") and _web_setup(): return
	for i in 2:
		var p := AudioStreamPlayer.new(); p.volume_db = -80.0
		add_child(p); _pl.append(p)

func _ready() -> void:
	if _web: return
	if current != "": _pl[_on].play()        # 足される前に play が呼ばれていたとき

func _switch(name: String, fade: float) -> void:
	if name == current: return
	current = name
	if _web: _web_switch(name, fade); return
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
	if _web:
		var g := _web_gain(current)
		if absf(g - _web_last) > 0.0001: _web_last = g; _web.call("volume", g)
		return
	for i in 2:
		if not _pl[i].playing: continue
		_gain[i] = move_toward(_gain[i], _goal[i], _speed[i] * dt)
		_apply(i)
		if _gain[i] <= 0.0 and _goal[i] <= 0.0: _pl[i].stop()

func _apply(i: int) -> void:
	var k: float = _gain[i] * user * (0.0 if muted else 1.0)
	_pl[i].volume_db = VOLUME_DB + float(TRIM_DB.get(current if i == _on else "", 0.0)) + linear_to_db(k) if k > 0.001 else -80.0

# ---- ブラウザ版:ページの Web Audio で鳴らす ----
## 曲ごとに Web Audio の 音の元(くり返しは loopStart = LOOP_FROM・loopEnd = 曲の終わり)と 大きさ(GainNode)。入れかわりは 大きさの坂で重ねる。
## 音の道は latencyHint "playback"(音を先に多めにためて鳴らす。スマホで絵や通信が重いときに ガビっと とぎれない。BGM は遅れても困らない)。
## ほどいた曲は 2 つまで持つ(1 曲 約 30〜60 MB。スマホのメモリを空ける)。最初にどこかを押す・キーを打つまで ブラウザが鳴らさないので、そのとき resume。タブを隠すと止める。
const WEB_JS := """
window.__ltBgm = window.__ltBgm || (() => {
  let ctx = null, out = null, cur = null, want = null;
  const bufs = new Map(), wait = new Map(), KEEP = 2;
  const wake = () => { if (ctx && ctx.state !== "running" && !document.hidden) ctx.resume(); };
  const setup = () => {
    if (ctx) return;
    const AC = window.AudioContext || window.webkitAudioContext;
    try { ctx = new AC({ latencyHint: "playback" }); } catch (e) { ctx = new AC(); }
    out = ctx.createGain(); out.connect(ctx.destination);
    for (const e of ["pointerdown", "pointerup", "touchend", "mousedown", "keydown"]) window.addEventListener(e, wake, true);
    document.addEventListener("visibilitychange", () => { if (document.hidden) ctx.suspend(); else wake(); });
  };
  const fadeOut = (n, sec) => {
    const t = ctx.currentTime;
    n.g.gain.cancelScheduledValues(t); n.g.gain.setValueAtTime(n.g.gain.value, t);
    n.g.gain.linearRampToValueAtTime(0, t + sec); n.s.stop(t + sec + 0.05);
  };
  const start = (w) => {
    const b = bufs.get(w.name); if (!b) return;
    bufs.delete(w.name); bufs.set(w.name, b);
    const s = ctx.createBufferSource(); s.buffer = b;
    if (w.from >= 0) { s.loop = true; s.loopStart = Math.min(w.from, b.duration - 0.1); s.loopEnd = b.duration; }
    const g = ctx.createGain(); const t = ctx.currentTime;
    if (w.from >= 0 && w.fade > 0) { g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(w.gain, t + w.fade); }
    else g.gain.setValueAtTime(w.gain, t);
    s.connect(g); g.connect(out); s.start();
    cur = { s, g, name: w.name };
  };
  return {
    has: (name) => bufs.has(name) || wait.has(name),
    load: (name, b64) => {
      setup();
      const bin = atob(b64); const u = new Uint8Array(bin.length);
      for (let i = 0; i < bin.length; i++) u[i] = bin.charCodeAt(i);
      wait.set(name, true);
      ctx.decodeAudioData(u.buffer).then((b) => {
        wait.delete(name); bufs.set(name, b);
        while (bufs.size > KEEP) { const k = [...bufs.keys()].find((x) => !cur || x !== cur.name); bufs.delete(k); }
        if (want && want.name === name && !(cur && cur.name === name)) start(want);
      }, () => wait.delete(name));
    },
    play: (name, from, gain, fade) => {
      setup(); wake();
      if (cur) { fadeOut(cur, Math.max(0.05, fade)); cur = null; }
      want = { name, from, gain, fade };
      if (bufs.has(name)) start(want);
    },
    stop: (fade) => { want = null; if (ctx && cur) { fadeOut(cur, Math.max(0.05, fade)); cur = null; } },
    volume: (gain) => {
      if (want) want.gain = gain;
      if (!cur) return;
      const t = ctx.currentTime; cur.g.gain.cancelScheduledValues(t); cur.g.gain.setTargetAtTime(gain, t, 0.05);
    },
    state: () => (ctx ? ctx.state : "none") + " " + (cur ? cur.name : "-"),
  };
})();
"""

func _web_setup() -> bool:
	JavaScriptBridge.eval(WEB_JS, true)
	_web = JavaScriptBridge.get_interface("__ltBgm")
	return _web != null

func _web_gain(name: String) -> float:
	if name == "" or muted: return 0.0
	return db_to_linear(VOLUME_DB + float(TRIM_DB.get(name, 0.0))) * user

func _web_switch(name: String, fade: float) -> void:
	if name == "":
		_web.call("stop", fade); return
	if not _web.call("has", name):
		var b := bytes(name)
		if b.is_empty():
			push_warning("BGM が無い: " + name); return
		_web.call("load", name, Marshalls.raw_to_base64(b))
	_web_last = _web_gain(name)
	_web.call("play", name, float(LOOP_FROM.get(name, -1.0)), _web_last, fade)
