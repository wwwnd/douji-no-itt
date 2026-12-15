extends RefCounted
class_name Voice
## しゃべる音(会話の字が流れるときの「ごにょごにょ」)を鳴らす所(1 か所)。使い方:Voice.say(self, "lanta", "あ", 3)
## 音は tools/make_voice.py が合成で作る(game/assets/voice/<声>_<母音>.ogg)。字の母音(あいうえお)の音を、人ごとの高さで鳴らす。
## 大きさは設定の「効果音」に合わせる(Sfx.user_db・Sfx.muted)。地の文("")は鳴らさない。くわしくは docs/設計図/効果音.md の終わり。

const DIR := "res://assets/voice/"
const STYLE := "c"                 # 声の種類(a ぽにょ・b オルゴール・c フェルトのぽこ)。作者が試聴で選ぶ
const PITCH := {"lanta": 0.8, "tsumugi": 1.22}   # 人ごとの高さ(ランタ 低め・ツムギ 高め)
const ASK_PITCH := 1.06            # 「?」で終わる行は少し上げる
const WOBBLE := 0.05               # 1 つずつの高さの揺れ(同じ音の くり返しに聞こえない)
const EVERY := 2                   # 何字に 1 回鳴らすか
const VOLUME_DB := -6.0            # 効果音の大きさにこれを足す
const KANA := {
	"a": "あかさたなはまやらわがざだばぱぁゃアカサタナハマヤラワガザダバパァャ",
	"i": "いきしちにひみりぎじぢびぴぃイキシチニヒミリギジヂビピィ",
	"u": "うくすつぬふむゆるぐずづぶぷぅゅんウクスツヌフムユルグズヅブプゥュン",
	"e": "えけせてねへめれげぜでべぺぇエケセテネヘメレゲゼデベペェ",
	"o": "おこそとのほもよろをごぞどぼぽぉょオコソトノホモヨロヲゴゾドボポォョ",
}
const QUIET := " 　「」『』…ー・、。!?！？"   # 鳴らさない字

static var _cache := {}
static var _player: AudioStreamPlayer

static func vowel(ch: String) -> String:
	for v in KANA:
		if KANA[v].contains(ch): return v
	return "aiueo"[ch.unicode_at(0) % 5]     # 漢字など:字で決める(いつも同じ音)

## i = 行の中の何字目(EVERY 字に 1 回)・ask = 「?」で終わる行
static func say(from: Node, who: String, ch: String, i: int, ask := false) -> void:
	if Sfx.muted or who == "" or not PITCH.has(who) or ch == "" or QUIET.contains(ch) or i % EVERY != 0: return
	if from == null or not from.is_inside_tree(): return
	var key := "%s_%s" % [STYLE, vowel(ch)]
	if not _cache.has(key):
		var p := DIR + key + ".ogg"
		_cache[key] = load(p) if ResourceLoader.exists(p) else null
	if _cache[key] == null: return
	if _player == null or not is_instance_valid(_player):
		_player = AudioStreamPlayer.new(); _player.name = "VoicePlayer"
		_player.process_mode = Node.PROCESS_MODE_ALWAYS
		from.get_tree().root.add_child(_player)
	_player.stream = _cache[key]
	_player.volume_db = VOLUME_DB + Sfx.user_db
	_player.pitch_scale = float(PITCH[who]) * (ASK_PITCH if ask else 1.0) * (1.0 + randf_range(-WOBBLE, WOBBLE))
	_player.play()
