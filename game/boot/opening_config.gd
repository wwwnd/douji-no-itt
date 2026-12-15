extends RefCounted
## ★ オープニングの設定(ここ 1 か所だけ書きかえれば、別のゲーム用になる)★
##
## 起動 → コアラマテリアルのロゴ → Loading(更新)→ タイトル → メニュー → ゲーム開始 で使う、
## 名前・配る先・ロゴ・背景の絵・環境音・フォント・色・字を、全部ここに持つ。
## 流れと動き(秒数・波紋・浮かび方・丸い幕)はコードの中にあり、ここには無い。タイトルのボタン(部屋を作る・部屋に入る・設定・終了)は本体の title.gd が大きなボタンで出す。
##
## 書きかえたら、かならず:  python3 tools/apply_config.py
##   (project.godot の名前・アイコン・起動の色と、書き出しの「入口に入れるファイル」をここに合わせる)
## 手順のくわしい説明:docs/別のゲームにする手順.md
##
## 決まり:この行の形(const 名前 := 値)をくずさない。道具(tools/opening_config.py)が、この形で読む。
## このファイルは「入口」(boot/)なので、変えた版は遊ぶ人の PC で 1 回だけ起動し直しの更新になる。

# ---- 1. 名前 ----
const APP_NAME := "LanternAndThread"             # exe・pck・zip・フォルダの名前(英字と数字だけ。空白なし)
const APP_DESCRIPTION := "2 人で同時にカードを出して進むダンジョン(仮)"
const GAME_TITLE := "Lantern & Thread"           # 日本語の題名「ともしといと」(作者が決めた 2026-12-14) タイトル画面に大きく出る題名(大きな英字のフォントで出る)
const TITLE_FONT_SIZE := 108               # 題名の字の大きさ(720 基準)
const TITLE_BOX_W := 1120                  # 題名を描く箱(はみ出すときは広げる)
const TITLE_BOX_H := 250

# ---- 2. 配る先(自動アップデート) ----
const UPDATE_URL := "https://example.invalid/OpeningTemplate-releases/dl/"   # ゲームが起動のたびに見る置き場所(終わりは /dl/)
const RELEASE_REPO := "https://github.com/example/OpeningTemplate-releases"  # tools/release.py が版を置くリポジトリ(site ブランチ = GitHub Pages)
const SITE_TITLE := "OpeningTemplate ダウンロード"     # ダウンロードのページの題
const SITE_NOTE := "(サンプル・テスト版)"               # ページの題名の下の小さな字

# ---- 3. ロゴ(起動してすぐ・飛ばせない)= コアラマテリアルのロゴ演出。**どのゲームでも同じ。ふつうは書きかえない** ----
const LOGO_VIDEO := "res://assets/logo/koala_material_logo.ogv"          # ロゴの動画(Ogg Theora・1920×1080・30fps・10 秒。2026-12-05 の作り直し版)
const LOGO_SOUND := "res://assets/logo/koala_material_logo_sound.wav"    # ロゴの音(動画と同じ長さ)
const LOGO_BG := Color(0, 0, 0)                # 動画の最初のコマの色(真っ黒から始まる。起動の画面とつなぎ目を見せないため、同じ色にする)
const LOGO_SAFETY := 11.5                      # 動画が流れなかったときも、この秒数で先へ進む(動画の長さ + 1.5 秒)
const LOGO_FIT := "cover"                      # 画面への合わせ方:"cover" = 縦横の比を保って画面いっぱい(はみ出た所は切る・黒い帯なし)/"contain" = 全部見せる(帯が出る)/"stretch" = 引きのばす(つぶれる)
const LOGO_ASPECT := 1.7778                     # 動画の縦横の比(1920×1080 = 16:9)
# アイコンもコアラマテリアルの印(六角形・背景は透明)。ゲームごとのアイコンにしたいときだけ、ここを差しかえる
# (お店に出す用の、暗い背景つきの正方形は assets/icon/koala_material_icon_512.png・_1024.png。iPhone は透明が使えないのでこちら)
const ICON := "res://assets/icon/koala_material_mark_256.png"    # アプリのアイコン(png)
const ICON_ICO := "res://assets/icon/koala_material.ico"         # Windows の exe のアイコン(ico・16〜256。mark_1024 から作った)

# ---- 4. 背景の絵(Loading からタイトルまで続く) ----
const BG_MODE := "world"         # "world" = HAKO の物を並べた小さな 3D の世界(置き方は boot/title_world_config.gd)/"picture" = 下の BG_FILES の絵
const BG_DIR := "res://boot/bg/"
const BG_FILES := ["sample_bg_1.jpg", "sample_bg_2.jpg", "sample_bg_3.jpg"]   # この順にめぐる(16:9 の JPEG。1 枚だけでもよい。左下は字を置くので暗く)
const BG_HOLD := 11.0            # 絵が 2 枚以上あるとき、次の絵へ移るまでの秒数
const BG_MIX := 3.5              # 絵が入れかわる秒数
const BG_DARK := 0.8             # 全体の明るさ(小さいほど暗い)
const BG_STRENGTH := 1.0         # ゆらぎ(屈折)の強さ
const BEAT_LEN := 1.7            # 脈 1 回の秒数。環境音の拍と同じにする(tools/make_sample_assets.py の BEAT)
const BG_PULSE_COLOR := Color(0.16, 0.16, 0.18)   # 脈のたびに、絵の「赤みの強い所」に足す光の色(RELIQUIAE は血の赤 0.30, 0.02, 0.012)
const BG_FOG_COLOR := Color(0.045, 0.047, 0.052)  # 霧の色
const BG_SHINE_COLOR := Color(0.18, 0.18, 0.19)   # 透明なかたまりの表面のつやの色
const BG_NOTEX_BASE := Color(0.016, 0.017, 0.020) # 絵が 1 枚も無いときの、計算だけの模様の色(下地)
const BG_NOTEX_VEIN := Color(0.20, 0.21, 0.24)    # 同じく、すじの色
const BG_NOTEX_HAZE := Color(0.03, 0.03, 0.035)   # 同じく、もやの色

# ---- 5. 環境音(Loading からタイトルまで続く) ----
const AMBIENCE := "res://boot/sample_amb.ogg"   # つなぎ目のない輪の音(Ogg Vorbis)
const AMBIENCE_DB := -80.0                      # 音の大きさ(dB)。-80 = 聞こえない(作者 2026-12-14「ローディングのゴーーーを消して」。拍は画面の脈に使うので音の輪は残す)

# ---- 6. フォント ----
const FONT_DISPLAY := "res://fonts/NotoSans-VF.ttf"       # 大きな英字(題名・「Loading」)
const FONT_EN := "res://fonts/NotoSans-VF.ttf"            # 英語の文章・メニュー(太さを変えられるフォント)
const FONT_JA := "res://fonts/MPLUS1p-Regular.ttf"        # 日本語の文章・メニュー
const FONT_JA_HEAD := "res://fonts/MPLUS1p-Bold.ttf"      # 日本語の見出し
const FONT_DISPLAY_WEIGHT := 300    # 大きな英字の太さ(0 = フォントそのまま。太さを変えられるフォントのときだけ 100〜900)
const FONT_EN_WEIGHT := 500        # 英語の文章の太さ(太さを変えられないフォントなら 0)
const FONT_EN_HEAD_WEIGHT := 700   # 英語の見出しの太さ
const FONT_EN_LNUM := false        # 数字の高さをそろえる(Cormorant Garamond のような、数字が上下するフォントのとき true)

# ---- 7. 色 ----
# 字
const C_TEXT := Color(0.92, 0.92, 0.93)          # ふつうの字
const C_TEXT_SUB := Color(0.72, 0.72, 0.74)      # 補足の字・選ばれていないメニュー
const C_TEXT_HI := Color(1.0, 1.0, 1.0)          # 乗ったとき・選ばれているときの字
const C_TEXT_OFF := Color(0.48, 0.48, 0.50)      # 使えないボタンの字
const C_TEXT_ACCENT := Color(0.96, 0.96, 0.97)   # 題名・「Loading」・見出し
const C_ACCENT := Color(0.80, 0.82, 0.86)        # 差し色(メニューの細い線・ゲージ・選ばれている印)
const C_DANGER := Color(0.72, 0.36, 0.34)        # 「終わる」など、戻れない操作の線と枠
const C_SHADOW := Color(0, 0, 0, 0.8)            # 絵の上に乗る字の影
const C_PRESS := Color(1, 1, 1)                  # Press Any Key の字(うすさはコードがぽやぽやさせる)
# Loading のゲージ
const C_BAR_BG := Color(0.03, 0.03, 0.035, 0.72)    # 溝
const C_BAR_LINE := Color(0.58, 0.59, 0.62, 0.85)   # 細い枠
const C_BAR_OUTER := Color(0, 0, 0, 0.65)           # 枠の外の黒いふち
# タイトル
const C_TITLE_DIM := Color(0, 0, 0, 0.18)           # 動く背景の上にかける暗さ(まん中だけ。強さは a)
const C_TITLE_BG_TOP := Color(0.10, 0.10, 0.105)    # 背景の部品が無いとき(場面だけ試すとき)の下地・上
const C_TITLE_BG_BOTTOM := Color(0.03, 0.03, 0.035) # 同じく・下
# 設定の窓(タイトルの Settings・ゲーム中のメニュー)
const C_DIM := Color(0.02, 0.02, 0.025, 0.62)       # 窓を開いたときに後ろを暗くする
const C_PANEL := Color(0.085, 0.085, 0.09, 0.96)
const C_PANEL_BORDER := Color(0.42, 0.42, 0.44)
const C_RULE := Color(0.80, 0.82, 0.86, 0.45)       # 区切りの細い線
const C_BTN := Color(0.15, 0.15, 0.155)
const C_BTN_BORDER := Color(0.34, 0.34, 0.36)
const C_BTN_HOVER := Color(0.21, 0.21, 0.22)
const C_BTN_HOVER_BORDER := Color(0.74, 0.75, 0.78)
const C_BTN_PRESS := Color(0.11, 0.11, 0.115)
const C_BTN_OFF := Color(0.12, 0.12, 0.125)
const C_NOTICE := Color(0.92, 0.92, 0.80)           # 設定の知らせ

# ---- 8. 字(英語, 日本語)。はじめに出るのは英語。言葉は設定の窓で切りかえる ----
const LOADING_TITLE := "Loading"            # Loading 画面の大きな英字
const LOADING_TITLE_JA := "読みこみ中"      # 日本語のとき、その上に小さく出る訳
const PRESS_ANY_KEY := "Press Any Key"      # タイトルの下でぽやぽやする字(訳さない)
const TEXT := {
	# Loading 画面
	"check": ["Checking for updates", "更新を確かめています"],
	"dl": ["Updating", "更新しています"],
	"restart": ["Restarting to finish the update", "入れかえて起動し直します"],
	"offline": ["Offline. Starting the current version", "つながらないので、いまの版で始めます"],
	"wait": ["Waiting for a connection", "つながるのを待っています"],
	"broken": ["Could not start. Please start the game again", "始められませんでした。もう一度起動してください"],
	# タイトルのボタン(作者の決定 2026-12-15:大きなボタン 4 つ。部屋を作る・部屋に入る・設定・終了。つづきから・はじめから は無し)
	"create": ["Create Room", "部屋を作る"],
	"join": ["Join Room", "部屋に入る"],
	"settings": ["Settings", "設定"],
	# 終わる確認(丸い幕)
	"quit": ["Quit", "終了"],
	"return": ["Return", "戻る"],
}

## 字を取り出す(入口・本体のどちらからも使う)
static func en(key: String) -> String:
	return TEXT[key][0]

static func ja(key: String) -> String:
	return TEXT[key][1]

## 英語の文章用のフォント(太さつき・日本語は予備のフォントで出る)。入口の Loading 画面と本体の UiTheme が同じ作り方をする
static func make_en_font(weight: int, fallback: Font) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = load(FONT_EN)
	var ts := TextServerManager.get_primary_interface()
	if weight > 0: v.variation_opentype = {ts.name_to_tag("wght"): weight}
	if FONT_EN_LNUM: v.opentype_features = {ts.name_to_tag("lnum"): 1}
	if fallback: v.fallbacks = [fallback]
	return v

## 大きな英字のフォント
static func make_display_font() -> Font:
	var f: Font = load(FONT_DISPLAY)
	if FONT_DISPLAY_WEIGHT <= 0: return f
	var v := FontVariation.new(); v.base_font = f
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): FONT_DISPLAY_WEIGHT}
	return v
