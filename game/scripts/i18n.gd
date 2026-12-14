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
	# ---- 部屋の画面(scripts/room_screen.gd) ----
	"ふたりで あそぶ": "Play Together", "部屋を作る": "Create Room", "あいことばで入る": "Join with Code",
	"あいことばを入れる": "Enter Code", "消す": "Del", "入る": "Join", "もどる": "Back", "やめる": "Cancel", "タイトルへ": "Title",
	"1 人が部屋を作り、もう 1 人が あいことば(4 けた)で入る": "One player creates a room. The other joins with its 4-digit code.",
	"相棒から聞いた 4 けたの数字": "The 4-digit code from your partner",
	"つないでいる…": "Connecting…", "相棒を待っている…": "Waiting for your partner…",
	"この あいことば を相棒に伝える": "Tell your partner this code",
	"サーバー %s": "Server %s", "サーバーのアドレスがおかしい(%s)": "Bad server address (%s)",
	"サーバーにつながらない。少し待ってもう一度": "Cannot reach the server. Wait a moment and try again.",
	"部屋が閉じた": "The room was closed", "サーバーとの通信が切れた": "Lost connection to the server",
	"その あいことば の部屋はない": "No room has that code", "その部屋はもう 2 人いる": "That room is already full",
	"サーバーがこんでいる。少し待ってもう一度": "The server is busy. Try again soon.",
	"ゲームの版がちがう。新しくしてもう一度": "Game version mismatch. Please update.",
	"うまくいかなかった(%s)": "Something went wrong (%s)",
	# ---- 戦いの画面(scripts/battle/battle_screen.gd) ----
	"決定": "Go", "待つ…": "Wait…", "取り消し": "Undo", "山札": "Deck", "もう一度": "Again",
	"ターン %d": "Turn %d", "ターン %d・残り %d 秒": "Turn %d · %d s left",
	"%s(あなた)HP %d/%d 守り %d": "%s (you) HP %d/%d Block %d", "力": "Power",
	"相棒 %s HP %d": "Partner %s HP %d", "・決めた": " · ready",
	"移動": "Move", "守り": "Guard", "ずらす": "Shift", "攻撃": "Attack",
	"歩く": "Step", "灯す": "Kindle", "照らす": "Shine", "縫う": "Stitch",
	"ともし守り": "Lampkeeper", "針子": "Seamstress", "影ねずみ": "Shadow Rat", "錆びた兵隊": "Rusty Soldier",
	"上": "up", "下": "down", "左": "left", "右": "right",
	"%d マス動く": "Move %d", "守り %d": "Block %d", "予告を\nずらす %d": "Shift\nwarning %d", "%d ダメージ": "%d damage",
	"%d 番め": "#%d",
	"%s HP %d/%d": "%s HP %d/%d", "・次 %d ダメージ": " · hits for %d", "・たおした": " · defeated",
	"みんなが動いている…": "Resolving…", "倒れている。相棒を見守る": "You are down. Watch your partner.",
	"相棒を待っている": "Waiting for your partner", "動く先:光るマスをタップ": "Tap a glowing tile to move",
	"ねらう敵:光るマスをタップ": "Tap an enemy to target", "予告をずらす向き:光るマスをタップ": "Tap a glowing tile to shift the warning",
	"カードをタップ(もう一度で外す)→ 決定": "Tap cards (tap again to remove), then Go",
	"山札 %d 枚\n捨て札 %d 枚\n%s": "Deck %d\nDiscard %d\n%s",
	"連携 %s": "Combo %s", "(守り %d)": " (blocked %d)",
	"勝ち": "Victory", "負け": "Defeat", "おしまい": "Ended",
	"色が少しだけ もどった(ターン %d)": "A little color returned (turn %d)", "2 人とも倒れた": "Both of you fell",
	"相棒がもどらなかった": "Your partner did not come back",
	"相棒の通信が切れた(%d 秒まで待つ)": "Partner disconnected (waiting up to %d s)", "相棒がもどった": "Partner is back",
	"通信が切れた。つなぎ直している…": "Connection lost. Reconnecting…",
	"相棒は「もう一度」を押した": "Your partner wants a rematch",
	"相棒がタイトルへもどった": "Your partner left for the title screen", "時間が過ぎて部屋が閉じた": "Time ran out. The room was closed.",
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
