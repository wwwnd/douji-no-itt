extends RefCounted
## ★ Loading からタイトルまでの「小さな 3D の夕暮れの世界」の置き方(物の位置・カメラ・色)。数字はここ 1 か所だけ ★
## 使うのは opening_config.gd の BG_MODE = "world" のとき。作るのは boot/title_world.gd、ドット絵の仕上げは boot/title_world.gdshader。
## 物は HAKO の GLB(res://assets/3d/<キー>.glb)だけ。地面も物(盤のマス・本の丘)で作り、空はグラデーションの色だけ、霧は環境の設定。
## 単位は HAKO と同じ(人 = 1 m・原点 = 足もと)。x = 右、y = 上、z = 手前(カメラの方)。rot = y 軸まわりの角度(度)。
## このファイルは入口(boot/)なので、本体(scripts/)の class を使わない。

const MODEL_DIR := "res://assets/3d/"

# ---- ドット絵の描き方 ----
const PIX_H := 390               # 縦のドット数の目安(横は画面の形で広げる)。じっさいは 窓の縦 ÷ 整数 k(1 ドット = 画面の k ドットで そろう)。PC 1080p・1440p は 360、スマホ(縦 1170)は 390
const WORLD_EVERY := 2            # 3D の世界は このフレーム数に 1 回だけ描く(カメラは 48 秒で 1 往復と ゆっくりなので見分けがつかない。題字が動く間は毎フレーム)。作者 2026-12-15「タイトルがラグい」
const WORLD_EVERY_DOCKED := 4     # 部屋の画面(うす暗い幕の下)では もっと まれに
const PIX_MAX := 405              # 縦のドット数の上限(越えるときは k を 1 つ上げる)。多いほど 3D を描く数が増えて重い(ブラウザ版:2026-12-15 測った。tools/test_web_perf.sh)
const DOT_MIN := 2                # 1 ドットは 画面の 2 ドット以上(ドット絵の感じを残す。作者 2026-12-14「高画質で見せれる所は見せたい」→ 案 2)
const COLOR_LEVELS := 0.0         # 1 色あたりの段(0 = 切らない:作者 2026-12-15「色数は縛らなくていい」。前は 12・6 だと「ガビガビ」)
const SKY_DITHER := 1.0           # 空(物の無い所)だけの ディザ。空は画面に止まっているので ちかちか しない(作者 2026-12-15「色の段の帯が目立つ」)
const DITHER := 0.0             # (動くカメラで点々が ちかちか しないよう弱く)4×4 の決まった模様のディザの強さ(0 = なし)
const SATURATION := 1.0            # 色あせ(1 = そのまま)。作者 2026-12-15「完全にフラット・何も設定していない初期状態の色合いでいい」
# ---- 色のトーン(作者 2026-12-14「あせても 色は 深く 濁って 濃く・全体は 少し 明るく/もどると 原色のように 明るく」)----
const EXPOSURE := 1.0             # 全体の明るさ(1 = そのまま)
const GAMMA := 1.0                 # < 1 で 暗い所を 持ち上げる(1 = そのまま。持ち上げると 白っぽい膜に見えた)
const MUD := Color(1.0, 1.0, 1.0)          # あせた所に かける 濁りの色(白 = なし。作者 2026-12-15「フィルターみたい」で なし)
const NEAR_GAIN := 1.0            # 色のある所の明るさ(1 = そのまま。ランタンのまわりの明るさは光で出す)
# ---- 案 A:ランタンのまわりだけ色・色の波(作者 2026-12-14「タイトルだけは色があって動きがある方がいい・色がついたり消えたりの波」) ----
const SAT_NEAR := 1.0             # ランタンのまわりの あざやかさ(1 = そのまま)
const COLOR_R := 0.24             # 色のある円の半径(画面の高さに対して)
const COLOR_SOFT := 0.14          # 円のふちの ぼかし
const WAVE_SEC := 9.0             # ランタンから 色の波が 出る間(秒)。波は 1 つずつ ゆっくり 広がって 消える(点滅なし)
const WAVE_SPEED := 0.16          # 波の 広がる速さ(画面の高さ / 秒)
const WAVE_W := 0.2               # 波の はば
const WAVE_K := 0.85              # 波の所で 色が もどる強さ(0〜1)
const TITLE_BOX := Vector2(0.44, 0.12)   # 題名のまわりの 色の 楕円(画面の はば・高さに対する 半分)
const TITLE_ON_SEC := 1.5         # 題名のまわりに 色が 入る長さ(& に灯が ともるのと同時に)
const TITLE_GLOW := 0.0           # 題名のまわりの 色と明るさ(1 = SAT_NEAR・NEAR_GAIN)。作者 2026-12-15「ロゴのうしろの光がポワーンってなってるのいらない」で 0
const TITLE_DIM := 0.0           # 字とボタンの うしろの うすい暗さ(0 = なし。作者 2026-12-15「完全にフラット・何も設定していない初期状態の色合いでいい」)
const TITLE_DIM_SIZE := 0.62      # その広がり
const TITLE_DOCK_UV := Vector2(0.5, 0.1)   # 部屋の画面などで 題字を よける先(画面の 0〜1。上の まん中)
const TITLE_DOCK_SCALE := 0.5             # よけたときの 大きさ
const TITLE_WAVE_SEC := 6.0       # 題字の 色の波:左から右へ 1 回 通る秒
const TITLE_WAVE_LOW := 0.45      # 波の 谷で 字の あざやかさが ここまで 下がる(1 = 下がらない)
const SHADE_BANDS := 0.0         # 陰の段(0 = なめらか。作者 2026-12-15「色の段差が出過ぎ」。前は HAKO の 4 段)

# ---- 空(色だけ)・霧・光 ----
const SKY_TOP := Color(0.20, 0.27, 0.52)     # 空の上(夕方の青。作者 2026-12-15「タイトル画面暗すぎる」。前は 0.10, 0.11, 0.20)
const SKY_MID := Color(0.56, 0.42, 0.62)        # 空のまん中(むらさき)
const SKY_LOW := Color(1.0, 0.64, 0.40)         # 地平の近く(夕焼け)
const SKY_HORIZON_Y := 0.40                     # 地平のだいたいの高さ(画面の上 0 〜 下 1)
const FOG_COLOR := Color(0.62, 0.48, 0.60)      # 霧(遠い物が地平の色にとける)
const FOG_DENSITY := 0.0          # 霧なし(作者 2026-12-15「完全にフラット・何も設定していない初期状態の色合いでいい」)
const AMBIENT := Color(1.0, 1.0, 1.0)        # まわりの光(白 = 色をつけない。作者 2026-12-15「完全にフラット・何も設定していない初期状態の色合いでいい」)
const AMBIENT_ENERGY := 0.75
const SUN_COLOR := Color(1.0, 1.0, 1.0)      # 日の光(白 = 色をつけない)
const SUN_ENERGY := 1.6
const SUN_ROT := Vector3(-14.0, -150.0, 0.0)    # 日の向き(度)
const LANTERN_COLOR := Color(1.0, 0.62, 0.28)   # ランタのランタンの光(画面でただ 1 つの暖かい光)
const LANTERN_ENERGY := 3.6      # まわりより はっきり明るい(作者 2026-12-15「ランタンを持っている人のまわりとの明暗の差は出したい」)
const LANTERN_RANGE := 3.2
const LANTERN_PULSE := 0.04                      # 環境音の拍ごとに、ランタンが少しだけ明るくなる(0 = なし)
const LANTERN_OFFSET := Vector3(0.24, 0.42, 0.06)  # ランタの足もとから見たランタンの火の場所(向きは置いた向きで回る)
const HALO_COLOR := Color(1.0, 0.60, 0.25)      # ランタンのまわりのにじみ(画面の上で足す)
const HALO_SIZE := 0.05                          # にじみの大きさ(画面の高さに対して)
const HALO_STRENGTH := 0.55
const GLOW_GAIN := 2.6                           # 光る所(ランタンの火・ねずみの目)の明るさ
const VIGNETTE := 0.0                           # 四すみの暗さ(0 = なし。作者 2026-12-15「完全にフラット・何も設定していない初期状態の色合いでいい」)
const CENTER_DARK := 0.0                        # 題名とメニューの所(まん中の上から下)を暗く空ける強さ

# ---- カメラ(ゆっくり横にパン) ----
const CAM_POS := Vector3(0.0, 2.5, 8.4)
const CAM_LOOK := Vector3(0.0, 0.8, -1.0)
const CAM_FOV := 38.0
const CAM_PAN_X := 0.55          # 左右に動く幅(m)
const CAM_PAN_SEC := 48.0        # 1 往復の秒数
const CAM_LOOK_PAN := 0.35       # 見る先も少しだけ同じ向きに(1 = カメラと同じだけ)

# ---- 地面(盤のマスを並べる) ----
# 手前:紙と青の盤のマスを交互に(board_paper / board_blue)
const GROUND_NEAR := {"x0": -6, "x1": 6, "z0": -3, "z1": 4, "scale": 1.0}
# 奥:同じマスを大きくして、霧の中までしく
const GROUND_FAR := {"x0": -11, "x1": 11, "z0": -9, "z1": -2, "scale": 2.4}

# ---- 物 ----
# key = GLB の名前・pos = 足もとの場所・rot = 向き(度)・s = 大きさ・glow = 光る所を光らせる(ランタンの火・ねずみの目)・lamp = 暖かい光を置く(ランタだけ)
const PROPS := [
	# 手前:人形 2 体(メニューのある画面のまん中を空けて、左右に)
	{"key": "tomoshi_mori", "pos": Vector3(-1.9, 0.15, 2.4), "rot": 18.0, "s": 1.0, "glow": true, "lamp": true},
	{"key": "hariko", "pos": Vector3(1.95, 0.15, 2.2), "rot": -22.0, "s": 1.0},
	{"key": "spool", "pos": Vector3(2.6, 0.15, 2.9), "rot": 30.0, "s": 0.8},
	{"key": "button_stone", "pos": Vector3(-2.8, 0.15, 3.1), "rot": 10.0, "s": 1.0},
	{"key": "button_stone", "pos": Vector3(0.9, 0.15, 4.4), "rot": 70.0, "s": 0.7},
	# 中ほど:祭壇・本の丘・紙の家・街灯(火の消えた)・針の柵
	{"key": "altar", "pos": Vector3(-3.1, 0.15, 0.6), "rot": 25.0, "s": 1.3},
	{"key": "street_lantern", "pos": Vector3(-1.9, 0.15, -0.6), "rot": 0.0, "s": 1.15},
	{"key": "street_lantern", "pos": Vector3(3.3, 0.15, 0.2), "rot": 0.0, "s": 1.15},
	{"key": "book_hill", "pos": Vector3(4.3, 0.15, -0.8), "rot": -20.0, "s": 2.0},
	{"key": "book_hill", "pos": Vector3(-4.8, 0.15, -1.6), "rot": 35.0, "s": 2.4},
	{"key": "paper_house", "pos": Vector3(-4.0, 0.15, -3.4), "rot": 30.0, "s": 1.6},
	{"key": "paper_house", "pos": Vector3(2.6, 0.15, -3.2), "rot": -25.0, "s": 1.4},
	{"key": "paper_house", "pos": Vector3(5.4, 0.15, -4.8), "rot": -40.0, "s": 1.8},
	{"key": "needle_fence", "pos": Vector3(-1.2, 0.15, -2.2), "rot": 0.0, "s": 1.0},
	{"key": "needle_fence", "pos": Vector3(0.0, 0.15, -2.3), "rot": 4.0, "s": 1.0},
	{"key": "needle_fence", "pos": Vector3(1.2, 0.15, -2.2), "rot": -3.0, "s": 1.0},
	{"key": "spool", "pos": Vector3(-2.6, 0.15, -1.9), "rot": 0.0, "s": 1.0},
	{"key": "button_stone", "pos": Vector3(1.9, 0.15, -0.9), "rot": 40.0, "s": 1.2},
	# 奥の暗がり:影ねずみ・錆びた兵隊(小さく)
	{"key": "shadow_rat", "pos": Vector3(-2.2, 0.0, -6.5), "rot": 150.0, "s": 0.9, "glow": true},
	{"key": "shadow_rat", "pos": Vector3(3.6, 0.0, -7.5), "rot": -160.0, "s": 0.8, "glow": true},
	{"key": "rust_soldier", "pos": Vector3(-5.6, 0.0, -7.2), "rot": 20.0, "s": 1.0},
	{"key": "rust_soldier", "pos": Vector3(6.4, 0.0, -9.0), "rot": -15.0, "s": 1.0},
	# 奥:遠くの塔と枯れ木、地平の本の丘
	{"key": "far_tower", "pos": Vector3(7.5, 0.0, -17.0), "rot": 0.0, "s": 2.6},
	{"key": "dead_tree", "pos": Vector3(-6.0, 0.0, -9.5), "rot": 40.0, "s": 2.0},
	{"key": "dead_tree", "pos": Vector3(-10.5, 0.0, -14.0), "rot": -30.0, "s": 2.6},
	{"key": "dead_tree", "pos": Vector3(9.5, 0.0, -11.0), "rot": 100.0, "s": 1.8},
	{"key": "book_hill", "pos": Vector3(-12.0, -0.4, -20.0), "rot": 10.0, "s": 7.0},
	{"key": "book_hill", "pos": Vector3(-3.0, -0.8, -24.0), "rot": 60.0, "s": 6.0},
	{"key": "book_hill", "pos": Vector3(12.0, -0.6, -22.0), "rot": -30.0, "s": 7.5},
	{"key": "book_hill", "pos": Vector3(4.0, -0.9, -26.0), "rot": 80.0, "s": 5.5},
]

# ---- 題字(HAKO の「タイトルの字」= 1 字 1 パーツの GLB)----
# タイトルで題名が浮かぶとき(本体が big_ripple を呼ぶとき)に、2D の題名の場所へ 3D の字を出す。
# 字は灰色で 1 字ずつ立ち上がり、& に灯がともると、そこから左右へ 1 字ずつ色がもどる(作者 2026-12-14「色を取り戻していく系だとわかるタイトル」)。
# 動きはどれも 1 回だけ・ゆっくり(点滅なし)。TITLE_KEY を "" にすると 3D の字は出さず、2D の題名にもどる。
const TITLE_KEY := "title_letters"
const TITLE_DIST := 6.0          # カメラからの きょり(m)
const TITLE_CAP_H := 0.105       # 大文字の高さ(画面の高さに対して)。字の GLB は大文字 = 0.5 m
const TITLE_MAX_W := 0.86        # 横はばの上限(画面のはばに対して。細い窓では小さくする)
const TITLE_TILT := -8.0         # 少し上を向ける(度。上からの光で字の上のふちが明るくなる)
const TITLE_SELF_LIGHT := 0.95  # 字が自分の色で少し光る(日は奥から当たるので、前の面が暗くならないように)
const TITLE_GREY := 0.95         # 色がもどる前の灰色の明るさ(字の明るさに かける)
const TITLE_SHADOW := Vector3(0.035, -0.05, -0.08)   # 字の うしろの 影の ずれ(字の大きさの単位 m・右下 奥)。背景がにぎやかでも字の形が読める
const TITLE_SHADOW_COLOR := Color(0.07, 0.06, 0.11)
const TITLE_POP_DELAY := 0.1     # 波紋から 1 字目が立ち上がるまで(秒)
const TITLE_POP_GAP := 0.07      # 1 字ずつの間(秒)
const TITLE_POP_SEC := 0.55      # 1 字が立ち上がる長さ(秒)
const TITLE_POP_DROP := 0.25     # 立ち上がる前の下への ずれ(m)
const TITLE_LIGHT_AT := 1.6      # & に灯がともる(秒・波紋から)
const TITLE_LIGHT_SEC := 0.8
const TITLE_AMP_GLOW := 0.55     # & の光る強さ
const TITLE_COLOR_GAP := 0.16    # & から となりの字へ 色が うつる間(秒)
const TITLE_COLOR_SEC := 0.7     # 1 字の色がもどる長さ(秒)
