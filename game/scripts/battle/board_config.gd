extends RefCounted
## 戦いの盤(3D)の置き方・カメラ・光の数字。ここ 1 か所だけ(UI の色と大きさは scripts/ui/battle_theme.gd)。
## 単位は HAKO と同じ(人 = 1 m・原点 = 足もと)。x = 右、y = 上、z = 手前。マス (x, y) は 世界の (x - 2, 0, y - 2)。
## 描き方はタイトルの世界と同じ(ドット絵の加工はしない:作者 2026-12-16「ドット絵加工完全になくして 3D に」)。

const MODEL_DIR := "res://assets/3d/"
const RENDER_MAX_H := 1170        # 3D を描く短い辺(横持ちは縦・縦持ちは横)のドット数の上限(窓の縦がこれより大きいときだけ縮めて描き、なめらかに のばす)。スマホ(縦 1170)はそのまま 1170(作者 2026-12-16「全部 3 倍」)。重いときは下げる
const MSAA := Viewport.MSAA_4X    # 3D の縁の ギザギザを消す
const MSAA_HIDPI := Viewport.MSAA_2X   # 縦 HIDPI_H より細かく描くとき(スマホの 3 倍の画面)。1 ドットが小さいので 2x でも ギザギザは見えず、重さは約半分
const HIDPI_H := 900
# ---- 動的解像度(boot/dyn_res.gd):間に合わない端末だけ 3D を描く大きさを下げる。字と札(2D)は下げない ----
const DYN_SLOW_FPS := 40.0       # 1 秒の平均がこれより遅いと 1 段さげる
const DYN_FAST_FPS := 55.0       # これより速いまま DYN_UP_SEC 続いたら 1 段もどす
const DYN_STEP := 0.85           # 1 段 = 縦を 0.85 倍
const DYN_MIN_K := 0.5           # いちばん下(上限 1170 の半分 = 585。スマホで 1 pt を 1.5 ドット)
const DYN_CHECK_SEC := 1.0       # 測る窓
const DYN_UP_SEC := 6.0
const DYN_LOCK_SEC := 10.0       # もどしてから これより早く遅くなったら、その段より上へは もどさない(行ったり来たりしない)
const DYN_WAIT_SEC := 2.0        # 見え始め・大きさを変えた直後は測らない(作り直しの ひっかかり)
const WARM_DELAY_SEC := 1.5      # 部屋を開いてから 戦いの温め(battle_warm.gd)を始めるまで。部屋が出る動きの間は 重い組み立てをしない
const SOFT_RENDER_MAX_H := 480    # GPU が使えず CPU で描いているとき(Gfx.software_gpu)の縦の上限。MSAA も切る
const SATURATION := 1.0           # 全体の あざやかさ(1 = そのまま。作者 2026-12-15「完全にフラット・何も設定していない初期状態の色合いでいい」)
const VIGNETTE := 0.0             # 四すみの暗さ(0 = なし。作者 2026-12-15「完全にフラット・何も設定していない初期状態の色合いでいい」)
const SHADE_BANDS := 0.0          # 陰の段(0 = なめらか。作者 2026-12-15「色の段差が出過ぎ」。前は 4)
const GLOW_GAIN := 2.4

const TILE_TOP := 0.15           # マスの上の面の高さ
const MARK_SIZE := 0.92          # マスの印の大きさ(1 マスに対して)
const STRIPE_A_STRONG := 0.85    # 設定「予告の模様を濃く」のときの模様の濃さ(ふだんは BattleTheme.INTENT_STRIPE_A)

# ---- カメラ:盤をななめ上から。画面の左に寄せるのは frustum のずらし(ゆがませない) ----
const CAM_POS := Vector3(0.0, 10.5, 11.7)   # 見下ろし約 42 度(人形の顔と体が見える。見直し #2・MOTHER 2 の斜め見下ろし)
## 盤が小さく置かれたとき(スマホ・奥の敵の頭をよけたとき)は、奥のマスが押せる高さ(44 pt)になるまで 見下ろしの角度を上げる(この範囲で。度)
const CAM_PITCH_MIN := 42.0
const CAM_PITCH_MAX := 68.0
const CAM_LOOK := Vector3(0.0, 0.0, 0.3)
const CAM_FOV := 30.0
const CAM_NEAR := 0.5
## 盤のまん中を出す場所(画面の幅・高さに対して 0〜1)。BattleScreen が盤の場所から決めて渡す
const BOARD_CENTER_DEFAULT := Vector2(0.24, 0.45)

# ---- 光(タイトルの世界と同じ夕方) ----
const AMBIENT := Color(1.0, 1.0, 1.0)        # まわりの光(白 = 色をつけない。作者 2026-12-15「完全にフラット・何も設定していない初期状態の色合いでいい」)
const AMBIENT_ENERGY := 0.6
const SUN_COLOR := Color(1.0, 1.0, 1.0)
const SUN_ENERGY := 1.2
const SUN_ROT := Vector3(-50.0, -200.0, 0.0)
const FOG_COLOR := Color(0.10, 0.08, 0.12)
const FOG_DENSITY := 0.0          # 霧なし(作者 2026-12-15「完全にフラット・何も設定していない初期状態の色合いでいい」)
const LANTERN_COLOR := Color(1.0, 0.62, 0.28)
const LANTERN_ENERGY := 4.0       # まわりより はっきり明るい(作者 2026-12-15「ランタンを持っている人のまわりとの明暗の差は出したい」)
const LANTERN_RANGE := 2.8
const LANTERN_OFFSET := Vector3(0.24, 0.42, 0.06)
## 前からのうすい光(夕日は奥からの逆光なので、そのままだと人形の顔が黒い影になる)。青みの月の光で、顔と服の色を読めるようにする
const FILL_COLOR := Color(1.0, 1.0, 1.0)
const FILL_ENERGY := 0.5
const FILL_ROT := Vector3(-38.0, 8.0, 0.0)      # カメラの側から、奥へ
## ふちの光(逆光の夕日が 輪郭に当たる)。人形 = 夕日の色、敵 = 暗いむらさき(敵は暗く・でも形は読める)
const RIM_DOLL := Color(1.0, 0.66, 0.42)
const RIM_ENEMY := Color(0.70, 0.55, 0.85)
const RIM_GAIN := 0.85
const RIM_POWER := 2.6
## 1 ドットの縁(物を大きくした裏返しの殻)。敵 = くすんだ紙の色(明るさ 55 %)で暗いマスから形を浮かせる(見直し #1)、人形 = 墨
const EDGE_ENEMY := Color(0.62, 0.55, 0.47)
const EDGE_DOLL := Color(0.07, 0.05, 0.10)
const EDGE_W := 0.007            # 縁の太さ(m)。作者 2026-12-15「もっと細く」→ 半分
const EDGE_PUSH := 0.12          # 縁の殻を カメラから 奥へ ずらす(m)。同じ体の 手前の面に 線が かからない
## 地平の夕日のにじみ(盤のうしろの空)
const HORIZON_GLOW := Color(0.20, 0.09, 0.06)
## ランタンのゆらぎ(火の明るさが ゆっくり ゆれる。「おさえる」の設定では止める)
const LANTERN_FLICKER := 0.04                   # ±4 %(ディザの点がちかちかしないよう小さく)
const LANTERN_FLICKER_SEC := Vector2(0.8, 1.3)  # 波の長さ(点滅でなく、ゆるい波)
const HALO_SIZE := 0.9                           # ランタンのまわりの光の輪(世界の大きさ)
const HALO_A := 0.55
## 足もとの影(物が マスに立っている感じ)
const CONTACT_SHADOW := Vector2(0.78, 0.62)     # だ円の横 × 奥(マスに対して)
const CONTACT_SHADOW_A := 0.55
const CONTACT_SHADOW_COLOR := Color(0.04, 0.03, 0.10)   # 影は灰でなく青寄り(見た目.md)
## 待っている間の小さな動き(息をする)
const IDLE_BOB := 0.02                           # 縦にのびちぢみ(1.0↔1.02)
const IDLE_SEC := 2.4                            # 1 回の息(2 体はずらす)
## 空気の中の ちり(古い紙の粉)。光る物ではなく、紙の色で うすく
const MOTE_COUNT := 28
const MOTE_COLOR := Color(0.93, 0.82, 0.62, 0.35)
const MOTE_BOX := Vector3(9.0, 3.0, 7.0)
const MOTE_SIZE := 0.045
## 当たったときに 一瞬 明るく(物の色が紙の色へ)
const HIT_FLASH := 0.75
const HIT_FLASH_SEC := 0.18
## 敵の攻撃で画面が少しゆれる(画面の高さに対して。「おさえる」では 0)
const CAM_KICK := 0.008
## 色がもどる(勝ったとき):勝った所から外へ、色が段々に広がる。盤の仕上げ shaders/battle_pixel.gdshader が描く
const RESTORE_TILE_SEC := 0.12                  # 1 マス分 広がる秒
const RESTORE_SEC := 1.2                        # 景色(街灯・祭壇)まで
const RESTORE_SAT := 1.6                        # もどった色の あざやかさ(ふだんは SATURATION)
# 色のトーン(作者 2026-12-14「あせても 色は 深く 濁って 濃く・全体は 少し 明るく/もどると 原色のように 明るく」)
const EXPOSURE := 1.0                             # 全体の明るさ(光そのものを明るくしたので 仕上げでは上げない)
const GAMMA := 1.0                                # < 1 で 暗い所を 持ち上げる(1 = そのまま。持ち上げると 白っぽい膜に見えた)
const MUD := Color(1.0, 1.0, 1.0)                      # あせた所に かける 濁りの色(白 = なし)
const RESTORE_GAIN := 1.3                        # もどった所の 明るさ
const RESTORE_WARM := Color(1.10, 1.02, 0.88)     # もどった所を少し暖かく
const RESTORE_STEPS := 6.0                       # 1 段ずつ(なめらかでなく 段で広がる・ドットらしく)

# ---- 人形と敵 ----
## 人形の見た目(HAKO の 4 種・作者 2026-12-15「選べるようにして全部採用」)。プレイヤーの "look"(0〜3)で選ぶ。無い・外れた数は 0
const DOLL_LOOKS := {"tomoshi": ["tomoshi_mori_a", "tomoshi_mori_b", "tomoshi_mori_c", "tomoshi_mori_d"],
	"hariko": ["hariko_a", "hariko_b", "hariko_c", "hariko_d"]}
static func doll_key(doll: String, look: int = 0) -> String:
	var l: Array = DOLL_LOOKS[doll]
	return l[look] if look >= 0 and look < l.size() else l[0]
## 敵の種類(ルールの kind)→ GLB の名前(HAKO)。GLB が無い kind は ENEMY_STAND_IN で今の 2 体を色と大きさを変えて出す
const ENEMY_KEYS := {"kage_nezumi": "shadow_rat", "sabi_heitai": "rust_soldier",
	"shimi_moth": "shimi_moth", "ink_hand": "ink_hand", "big_shadow_rat": "big_shadow_rat",
	"rat_king": "rat_king", "rat_king_side": "rat_king_side", "rat_king_tail": "rat_king_tail",
	"wind_dog": "wind_dog", "music_dancer": "music_dancer", "tin_cannon": "tin_cannon", "wind_general": "wind_general"}
const ENEMY_FALLBACK := "shadow_rat"
## GLB がまだ無い敵の代わり。key = 代わりに出す GLB・tint = 色をかける・scale = 大きさ(2×2 の敵は ENEMY_BIG_SCALE も)
const ENEMY_STAND_IN := {
	"shimi_moth": {"key": "shadow_rat", "tint": Color(0.80, 0.74, 1.10), "scale": 0.7},
	"ink_hand": {"key": "rust_soldier", "tint": Color(0.45, 0.45, 0.70), "scale": 1.0},
	"big_shadow_rat": {"key": "shadow_rat", "tint": Color(0.85, 0.80, 0.95), "scale": 1.35},
	"rat_king": {"key": "shadow_rat", "tint": Color(1.25, 1.05, 0.70), "scale": 1.15},
	"wind_dog": {"key": "shadow_rat", "tint": Color(1.20, 0.85, 0.65), "scale": 0.95},
	"music_dancer": {"key": "rust_soldier", "tint": Color(1.15, 0.85, 1.05), "scale": 0.9},
	"tin_cannon": {"key": "rust_soldier", "tint": Color(0.85, 0.95, 1.10), "scale": 1.3},
	"wind_general": {"key": "rust_soldier", "tint": Color(1.25, 0.95, 0.70), "scale": 1.0},
}
const ENEMY_BIG_SCALE := 1.35    # 代わりの形で出す 2×2 の敵の大きさ(HAKO の将軍は 2×2 の大きさで作ってあるので 1)
const GEAR_TILE := "gear_tile"   # 2 章の歯車のマス(board_view.set_gear_tiles で 盤のマスと入れかえる)
const KING_TAIL_KEY := "rat_king_tail"   # 王さまの間の しっぽの結び目(しっぽでつながっている間だけ)
## ぜんまい将軍の ねじまき(GLB の中の形の名前と、回す軸の高さ m・HAKO の数字)
const GENERAL_KEY_PART := "ねじまき"
const GENERAL_KEY_Y := 0.861   # HAKO の KY 1.05 × 全体の倍率 0.82
const GENERAL_KEY_SEC := 2.4    # 1 回まわる秒(ゆっくり。点滅なし)

## 敵の見た目:{key, tint, scale}。GLB があればそれ(色はそのまま)、無ければ ENEMY_STAND_IN
static func enemy_look(kind: String, size: int = 1) -> Dictionary:
	var key: String = ENEMY_KEYS.get(kind, kind)
	if ResourceLoader.exists(MODEL_DIR + key + ".glb"):
		return {"key": key, "tint": Color.WHITE, "scale": 1.0}
	var big := ENEMY_BIG_SCALE if size >= 2 else 1.0
	var si: Dictionary = ENEMY_STAND_IN.get(kind, {"key": ENEMY_FALLBACK, "tint": Color.WHITE, "scale": 1.0})
	return {"key": si["key"], "tint": si["tint"], "scale": si["scale"] * big}

const DOLL_ROT := 20.0           # 人形の向き(度。0 = 手前(カメラ)を向く。顔が見えるよう手前向き)
const ENEMY_ROT := 0.0           # 敵の向き(手前を向く)
const HOP_H := 0.35              # 攻撃のときの跳ねる高さ
const ACTOR_SCALE := 1.2         # 人形・敵だけ大きく(盤の上だけ。見直し #2)
const ACTOR_LEAN := -16.0        # 人形・敵を 足もとを軸に少しカメラへ傾ける(度。上から見ても顔が見える。ジオラマの見せ方)
const ACTOR_LIFT := Color(0.10, 0.10, 0.17)   # いちばん暗い色(髪・黒い布)を 青い暗さへ持ち上げる(黒くつぶさない。影は青寄り)
const ENEMY_LIFT := Color(0.20, 0.17, 0.27)   # 敵は もっと持ち上げる(作者 2026-12-15「敵が見えづらい」。影の敵でも 形と顔が読める)
## 攻撃の手ごたえ:予兆(しゃがむ)→ ヒット(前へ)+止め → 余韻(もどる)。合計は EV_MAX 以内(見直し #14)
const ATK_WIND := 0.10           # 予兆の秒
const ATK_SQUAT := 0.9           # 予兆で しゃがむ高さ
const ATK_HIT := 0.15            # ヒットの秒
const ATK_REACH := 0.4           # 前へ出るマス
const ATK_STOP := 0.05           # 当たった所で止める秒(ヒットストップ)
const ATK_BACK := 0.20           # 余韻の秒
## 倒れる:布がしぼむ(高さ 1 → 0.6)(見直し #24)
const DOWN_SQUASH := 0.6
const DOWN_TILT := 70.0
## 盤のマス:紙の色と青の 2 色を あざやかに(作者 2026-12-15)。予告の印は BattleTheme.INTENT_* を濃くして 盤より目立たせる
const TILE_TINT_PAPER := Color(1.0, 1.0, 1.0)
const TILE_TINT_BLUE := Color(1.0, 1.0, 1.0)
const TILE_SAT := 1.0              # 作者 2026-12-15「マス目が暗いし色が淡い」→ うすめない(前は 0.6・紙のマスは 0.8 倍)
## マスは面ごとに 1 色(GLB の点の色の平均:[上の面, ふち])。点の色の むらが色の段で斜めの帯になり、明るいマスだけに出ていたため(作者 2026-12-15「両方とも平らに」)
## 色は linear(画面の色 = sRGB で 紙 ≒ #DBCBAD・青 ≒ #7C96BA)。前は GLB の点の色の平均で 暗い茶と灰青だった
const TILE_FLAT_PAPER := [Color(0.70, 0.60, 0.42), Color(0.45, 0.37, 0.24)]
const TILE_FLAT_BLUE := [Color(0.20, 0.31, 0.50), Color(0.12, 0.19, 0.33)]
## 祭壇:ふだんは石の灰、色がもどると金
const ALTAR_GOLD := Color(1.35, 1.1, 0.6)
## 入りの演出:マスが まん中から順に下から上がる(戦いの始まり)
const INTRO_TILE_SEC := 0.28
const INTRO_STAGGER := 0.045     # まん中からの 1 マスごとの おくれ
const INTRO_DROP := 1.6          # どれだけ下から

# ---- 技の光(SKILLVFXFORGE の Godot 書き出し。res://vfx_forge/ に丸ごと置く。元の数字は skill-vfx-forge の effects/tomoshi/*.json) ----
const VFX_DIR := "res://vfx_forge/tomoshi/"
const VFX_SCALE := 0.85          # forge は人 1.8 m・ここは人形 1.2 m(1.0 × ACTOR_SCALE)
const VFX_SPOTS := {             # 出す場所(どれも足もと = マスの上の面。forge の中で高さが決まっている)
	"sew": {"y": 0.0},           # 縫う:敵に縫い目
	"combo": {"y": 0.0, "s": 1.15},   # 連携:一段大きく
	"light": {"y": 0.0},         # 灯す:人形の足もとの輪
	"shine": {"y": 0.0, "s": 0.8},    # 照らす:予告のマス
	"enemy_hit": {"y": 0.0, "s": 0.75}, # 敵の一撃:予告のマスの上だけ
	"restore": {"y": 0.0, "s": 1.3},  # 色がもどる:最後にたおした敵のマス
	"rat_crush": {"y": 0.0, "s": 0.8},     # ねずみの王さまの 3 体重ね:予告のマス 1 つずつ(敵の一撃の重い版)
	"general_cross": {"y": 0.0, "s": 0.75}, # ぜんまい将軍の十字:予告のマス 1 つずつ
	"winding": {"y": 0.0, "s": 1.6},       # ねじ巻き中の印:将軍の足もと(2 × 2 マス)。fx_enemy("winding", i)
}

# ---- 盤のまわりの景色(HAKO の物だけ) ----
const GROUND := {"x0": -9, "x1": 9, "z0": -9, "z1": 5, "y": -0.45}   # 盤の外にしく、低いマス(盤より下)
const GROUND_ART := ["res://assets/battle/ground_ch1.webp", "res://assets/battle/ground_ch2.webp"]   # 盤の外の地面の絵(章ごと。1 章 夕ぐれの野原・2 章 ブリキの町。tools/make_battle_ground.py)。無い章は 1 章の絵
const GROUND_ART_RECT := Rect2(-9.5, -9.5, 19.0, 15.0)   # 地面の絵をしく広さ(x・z。GROUND に 0.5 ずつ足した物)
const GROUND_TINT := Color(1.0, 1.0, 1.0)      # 地面の絵にかける色(白 = そのまま。作者 2026-12-15「何も設定してない初期状態の色合い」。前は暗く・青く 0.58, 0.56, 0.68)
const PROPS := [
	{"key": "altar", "pos": Vector3(0.0, -0.45, -4.2), "rot": 0.0, "s": 1.3},
	{"key": "street_lantern", "pos": Vector3(-3.6, -0.45, -2.6), "rot": 0.0, "s": 1.1},
	{"key": "street_lantern", "pos": Vector3(3.6, -0.45, -2.6), "rot": 0.0, "s": 1.1},
	{"key": "book_hill", "pos": Vector3(-6.0, -0.45, -6.0), "rot": 35.0, "s": 2.2},
	{"key": "book_hill", "pos": Vector3(6.5, -0.45, -5.5), "rot": -20.0, "s": 2.0},
	{"key": "spool", "pos": Vector3(3.8, -0.45, 1.2), "rot": 30.0, "s": 0.8},
	{"key": "button_stone", "pos": Vector3(-3.6, -0.45, 1.6), "rot": 10.0, "s": 1.0},
	{"key": "needle_fence", "pos": Vector3(4.6, -0.45, -1.0), "rot": 90.0, "s": 1.0},
	{"key": "dead_tree", "pos": Vector3(5.6, -0.45, -2.6), "rot": 0.0, "s": 1.2},
]
