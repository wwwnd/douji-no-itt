extends RefCounted
class_name I18n
## 言葉の切りかえ(英語・日本語)。はじめは English。
## しくみ:コードの中の日本語の文をそのまま「見出し」にして、英語の訳をこの表 1 か所に持つ。
##  ・日本語のとき:そのまま出す。英語のとき:Godot の翻訳(TranslationServer)が表の英語に置きかえる。
##  ・Label や Button に日本語をそのまま入れれば自動で訳される。%s や %d が入る文は tr("…") % [...] で訳す。
## **オープニング(タイトルのメニュー・終わる確認)の字は boot/opening_config.gd の TEXT にある**(ここが自動で取りこむ)。
## 新しい字を足したら、ここに英語を 1 行足す(足し忘れは日本語のまま出る)。

const Cfg := preload("res://boot/opening_config.gd")
const Run := preload("res://scripts/i18n_run.gd")     # 章・札・敵などの英語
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
	"つないでいる…": "Connecting…", "通信中…": "Loading…", "相棒を待っている…": "Waiting for your partner…",
	"この あいことば を相棒に伝える": "Tell your partner this code",
	"サーバー %s": "Server %s", "サーバーのアドレスがおかしい(%s)": "Bad server address (%s)",
	"サーバーにつながらない。少し待ってもう一度": "Cannot reach the server. Wait a moment and try again.",
	"サーバーを起こしています(1 分ほど)": "Waking up the server (about 1 minute)",
	"しばらく だれも遊ばないと サーバーは ねむる。起きたら自動でつながる": "The server sleeps when nobody plays for a while. You will be connected when it wakes.",
	"部屋が閉じた": "The room was closed", "サーバーとの通信が切れた": "Lost connection to the server",
	"その あいことば の部屋はない(もう閉じたかも)": "No room has that code (it may have closed)", "その部屋はもう 2 人いる": "That room is already full",
	# 部屋の待ち合い・招待のリンク・タイトルの終了(2026-12-15)
	"招待のリンクをコピー": "Copy invite link", "コピーした。相棒に送る": "Copied. Send it to your partner",
	"自分の見た目": "Your look", "自分の見た目(%s)": "Your look (%s)", "見た目 %d": "Look %d", "相棒の見た目": "Partner's look",
	"1 ターン": "Turn", "スタート": "Start", "部屋に入る": "Join Room", "部屋を作った": "Room created", "部屋に入った": "You joined the room",
	"部屋のあいことば": "Room code", "作った人の「スタート」を待っている": "Waiting for the host to press Start",
	"画面をタップすると、部屋 %s に入る": "Tap the screen to join room %s",
	"ブラウザ版では、タブを閉じて終わります": "In the browser, close the tab to quit", "版 %s": "Build %s",
	"サーバーがこんでいる。少し待ってもう一度": "The server is busy. Try again soon.",
	"ゲームの版がサーバーとちがう。ページを読みこみ直す(アプリは新しくする)と なおる": "Your game version differs from the server. Reload the page (or update the app) to fix it.",
	"うまくいかなかった(%s)": "Something went wrong (%s)",
	# ---- 戦いの画面(scripts/battle/battle_screen.gd) ----
	"決定": "Go", "←\n戻す": "←\nUndo", "山札": "Deck", "もう一度": "Again",
	"ターン %d": "Turn %d",
	"力": "Power",
	"移動": "Move", "守り": "Guard", "ずらす": "Shift", "攻撃": "Attack",
	"歩く": "Step", "灯す": "Kindle", "照らす": "Shine", "縫う": "Stitch",
	"ランタ": "Lanta", "ツムギ": "Tsumugi", "影ねずみ": "Shadow Rat", "錆びた兵隊": "Rusty Soldier",
	"上": "up", "下": "down", "左": "left", "右": "right",
	"%d マス": "%d tile", "守り %d": "Block %d", "ずらす %d": "Shift %d", "%d ダメージ": "%d damage",
	"%d 番め": "#%d",
	"みんなが動いている…": "Resolving…", "倒れている。相棒を見守る": "You are down. Watch your partner.",
	"相棒を待っている": "Waiting for your partner", "動く先:点滅するマスをタップ": "Tap a blinking tile to move",
	"!あなたは攻撃が来るマスにいる。動くか守ろう": "! You are on an attack tile. Move or guard",
	"!敵があなたをねらっている。ランタに安全なマスを聞こう": "! An enemy is aiming at you. Ask Lanta for a safe tile",
	"ねらう敵:点滅するマスをタップ": "Tap an enemy to target", "予告をずらす向き:点滅するマスをタップ": "Tap a blinking tile to shift the warning",
	"山札 %d 枚\n捨て札 %d 枚\n%s": "Deck %d\nDiscard %d\n%s",
	"勝ち": "Victory", "おしまい": "Ended", "色が少しだけ もどった": "A little color returned",
	"相棒がもどらなかった": "Your partner did not come back",
	"相棒がもどった": "Partner is back",
	"相棒は「もう一度」を押した": "Your partner wants a rematch",
	# 案 2(タロットの扇)
	"取り消す": "Cancel", "%s(あなた)": "%s (you)", "✓ 決めた": "✓ Ready", "選んでいる…": "Choosing…",
	"えらぶ": "Pick", "マス": "Tile", "札をタップ(もう一度で外す)": "Tap a card (tap again to remove)",
	"よければ右下の「決定」": "Then press Go (bottom right)", "札を出した・%s を待っている": "Cards set · waiting for %s",
	"あと %d 秒": "%d s left", "時間切れ:決めた札で動く": "Time up: acting with chosen cards", "連携": "Combo", "次 %d": "Next %d", "たおした敵 %d / %d": "Enemies down %d / %d",
	"― ターン %d ―": "— Turn %d —", "夜が きた": "Night Falls",
	# ---- 章・見える情報を 2 人で分ける ----
	"練習:時間なし": "Practice: no timer",
	"話してみよう:%s": "Talk: %s", "相棒に聞こう": "Ask your partner",
	"見える:攻撃が来るマス": "You see: attack tiles", "? ダメージ・ねらう人・ほつれ": "? Damage, target, fray", "? ダメージ・ねらう人": "? Damage, target",
	"見える:ダメージ・ねらう人・ほつれ": "You see: damage, target, fray", "見える:ダメージ・ねらう人": "You see: damage, target", "? 攻撃が来るマス": "? Attack tiles",
	"次 ?": "Next ?", "次 %d→%s": "Next %d→%s", "どこか": "anywhere", "あなた": "you", "相棒": "partner", "ほつれ ×%d": "Fray ×%d",
	"全部 クリア": "All Clear", "次へ:HP が %d もどる": "Next: HP +%d",
	"次へ": "Next", "相棒は「%s」を押した": "Your partner pressed \"%s\"", "Enter %s": "Enter  %s",
	"攻撃が来るマスをツムギに伝えよう": "Tell Tsumugi the attack tiles", "ダメージの数とねらう人を伝えよう": "Tell the damage and who is targeted",
	"どちらを照らすか相談しよう": "Decide together which light to shift", "ほつれた敵を 2 人で縫おうと伝えよう": "Call the frayed enemy and sew it together",
	"2 人とも倒れた。\nランタンの火は まだ小さく残っている": "You both fell.\nThe lantern still glows, faintly.",
	"― 糸が きれた ―": "— The Thread Broke —", "まって いる": "Waiting", "― 山札 ―": "— Deck —",
	"やめて戻る": "Leave", "まつ": "Wait",
	"%s との つながりが切れました。\nつなぎ直すのを待っています…": "Lost the link with %s.\nWaiting for them to reconnect…",
	"サーバーとの つながりが切れました。\nつなぎ直しています…": "Lost the link to the server.\nReconnecting…",
	"あと %d 秒 待ちます。": "Waiting %d more seconds.", "1 ターン %d 秒": "%d s per turn", "1 ターン %d 秒(2 章から)": "%d s per turn (from Chapter 2)",
	# 設定:遊びやすさ
	"遊びやすさ": "Accessibility", "字の大きさ": "Text Size", "小": "Small", "大": "Large",
	"動きを減らす(ゆれ・画面のふちの赤・数の動きを止める)": "Reduce Motion (no shake, red edge or moving numbers)",
	"音": "Sound", "効果音の大きさ": "Sound Volume", "音を消す": "Mute", "BGM の大きさ": "Music Volume", "なし": "Off",
	"音を消しても、決めた・相棒が決めた・ダメージ・残り秒・つながり は全部 画面の字と印で分かります。": "Even when muted, every cue (decisions, damage, timer, connection) is shown on screen.",
	"動きを減らす": "Reduce Motion", "ゆれ・画面のふちの赤・数の動きを止める": "No shake, red edge or moving numbers",
	"予告の模様を濃く": "Strong Warning Patterns", "敵の予告のしま・格子をはっきり": "Bolder stripes and grids on enemy warnings",
	"ターンの時間": "Turn Time", "%d 秒": "%d s",
	"ターンの時間は、部屋を作る人の設定を 2 人で使います(2 章から。1 章は練習で時間なし)。": "Turn time follows the room creator's setting (from Chapter 2; Chapter 1 is untimed practice).",
	"― メニュー ―": "— Menu —",
	# 設定の窓(1 枚・大きなボタン)と部屋の秒
	"― 設定 ―": "— Settings —", "ゲームに戻る": "Resume", "閉じる": "Close",
	"BGM": "Music", "効果音": "Sound", "ふつう": "Normal", "切": "Off", "入": "On", "作る人は 1 ターンの秒も選ぶ(2 章から)": "The creator also picks the seconds per turn (from Chapter 2)",
	"相棒がタイトルへもどった": "Your partner left for the title screen", "時間が過ぎて部屋が閉じた": "Time ran out. The room was closed.",
	# パソコン(マウスとキーボード)
	"キーボードの数字でも打てる(Backspace 消す・Enter 入る)": "You can also type the digits (Backspace to delete, Enter to join)",
	"札をクリック(右クリックで外す)": "Click a card (right-click to undo)",
	"動く先:点滅するマスをクリック": "Where to move: click a blinking tile", "ねらう敵:点滅するマスをクリック": "Target: click a blinking tile",
	"予告をずらす向き:点滅するマスをクリック": "Push the warning: click a blinking tile",
	"Enter もう一度": "Enter  Play again", "Esc メニュー": "Esc  Menu",
	"1〜5 札": "1-5  Cards", "Enter 決定": "Enter  Confirm", "Backspace 戻す": "Backspace  Undo", "右クリック 外す": "Right-click  Undo",
	"矢印・WASD マス": "Arrows/WASD  Tile", "Enter・Space 決める": "Enter/Space  Choose", "Backspace やめる": "Backspace  Cancel",
	"Backspace 取り消す": "Backspace  Take back",
	"横長にしてください": "Please make the window wider", "この画面は横長で遊びます(窓を広げるか、端末を横に)": "This game is played in landscape (widen the window or turn your device)",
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
	for d in [EN, Run.EN]:
		for k in d.keys():
			t.add_message(k, d[k]); j.add_message(k, k)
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
	return EN.get(key, Run.EN.get(key, key))
