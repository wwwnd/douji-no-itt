extends RefCounted
class_name I18n
## 言葉の切りかえ(英語・日本語)。はじめは English。
## しくみ:コードの中の日本語の文をそのまま「見出し」にして、英語の訳をこの表 1 か所に持つ。
##  ・日本語のとき:そのまま出す。英語のとき:Godot の翻訳(TranslationServer)が表の英語に置きかえる。
##  ・Label や Button に日本語をそのまま入れれば自動で訳される。%s や %d が入る文は tr("…") % [...] で訳す。
## **オープニング(タイトルのメニュー・終わる確認)の字は boot/opening_config.gd の TEXT にある**(ここが自動で取りこむ)。
## 新しい字を足したら、ここに英語を 1 行足す(足し忘れは日本語のまま出る)。

const Cfg := preload("res://boot/opening_config.gd")
const LANGS := ["en", "ja"]
const LANG_NAMES := {"en": "English", "ja": "日本語"}

const EN := {
	# ---- 操作の名前・キーの名前 ----
	"前へ": "Forward", "後ろへ": "Back", "左へ": "Left", "右へ": "Right",
	"ジャンプ": "Jump", "調べる": "Interact",
	"左クリック": "Left Click", "右クリック": "Right Click", "ホイールクリック": "Wheel Click",
	"ホイール上": "Wheel Up", "ホイール下": "Wheel Down", "マウス %d": "Mouse %d", "キー %d": "Key %d", "(なし)": "(none)",
	# ---- メニュー(設定の窓) ----
	"メニュー": "Menu", "設定": "Settings",
	"表示": "Display", "操作": "Controls",
	"ゲームに戻る(Esc)": "Resume (Esc)", "閉じる(Esc)": "Close (Esc)",
	"タイトルに戻る": "Title Screen", "ゲームを終わる": "Quit Game",
	"はい": "Yes", "いいえ": "No",
	"タイトルに戻りますか?\nいまの場所を自動で保存します。": "Return to the title screen?\nYour progress is saved here.",
	"ゲームを終わりますか?\nいまの場所を保存し、次はここから。": "Quit the game?\nYour progress is saved. You will resume here.",
	"言語": "Language",
	"画質": "Quality",
	"低": "Low", "中": "Medium", "高": "High", "最高": "Ultra",
	"軽さを優先。": "Lightest. For slower PCs.",
	"ふつうの PC 向け。": "Balanced.",
	"きれいさ優先(はじめの値)。": "Sharp and smooth. Default.",
	"いちばんきれい。とても重い。": "Best image. Very heavy.",
	"全画面": "Fullscreen",
	"垂直同期": "V-Sync",
	"画質を「%s」にしました": "Quality: %s",
	"はじめの割り当てに戻す": "Reset to Default", "はじめの割り当てに戻しました": "Controls reset",
	"キーを押す…": "Press a key…",
	"「%s」:キーかマウスのボタンを押す(Esc でやめる)": "%s: press a key or mouse button (Esc to cancel)",
	"やめました": "Cancelled",
	"「%s」を %s に。「%s」は %s に": "%s → %s.  %s → %s",
	"「%s」を %s に": "%s → %s",
	# ---- サンプルのゲーム画面(scripts/main.gd。自分のゲームに置きかえたら消す) ----
	"ここからゲームが始まります": "The game starts here",
	"(サンプルの場面です。Esc でメニュー)": "(Sample scene. Press Esc for the menu)",
	"はじめから始めました": "Started a new game",
	"つづきから始めました": "Continued from your save",
}

static var _ready_done := false
static var _t_en: Translation
static var _t_ja: Translation

## 表を Godot の翻訳に入れる(1 回だけ)
static func setup() -> void:
	if _ready_done: return
	_ready_done = true
	var t := Translation.new(); t.locale = "en"
	# 日本語は見出しそのまま。表が無いと Godot が英語(予備の言葉)へ逃げるので、同じ字の表を入れておく
	var j := Translation.new(); j.locale = "ja"
	for k in EN.keys():
		t.add_message(k, EN[k]); j.add_message(k, k)
	for k in Cfg.TEXT.keys():       # オープニングの字(見出し = 日本語)
		t.add_message(Cfg.TEXT[k][1], Cfg.TEXT[k][0]); j.add_message(Cfg.TEXT[k][1], Cfg.TEXT[k][1])
	TranslationServer.add_translation(t)
	TranslationServer.add_translation(j)
	_t_en = t; _t_ja = j

## 自分のゲームの字を足す({日本語: 英語})。ゲームの画面の _ready のはじめに呼ぶ(何回呼んでもよい)
static func add_words(en_by_ja: Dictionary) -> void:
	setup()
	for k in en_by_ja.keys():
		_t_en.add_message(k, en_by_ja[k]); _t_ja.add_message(k, k)

static func set_lang(lang: String) -> void:
	setup()
	TranslationServer.set_locale(lang if lang in LANGS else "en")
	UiTheme.refresh_fonts()    # 英語と日本語でフォントが入れかわる

## 大きな英字用:言葉の設定にかかわらず英語を返す(表に無い字はそのまま)
static func en(key: String) -> String:
	for k in Cfg.TEXT.keys():
		if Cfg.TEXT[k][1] == key: return Cfg.TEXT[k][0]
	return EN.get(key, key)
