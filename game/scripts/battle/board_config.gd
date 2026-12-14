extends RefCounted
## 戦いの盤(3D)の置き方・カメラ・光の数字。ここ 1 か所だけ(UI の色と大きさは scripts/ui/battle_theme.gd)。
## 単位は HAKO と同じ(人 = 1 m・原点 = 足もと)。x = 右、y = 上、z = 手前。マス (x, y) は 世界の (x - 2, 0, y - 2)。
## ドット絵の描き方はタイトルの世界と同じ考え(縦 360 ドットに描いて広げる・陰 4 段・色を減らしてディザ)。

const MODEL_DIR := "res://assets/3d/"
const PIX_H := 360               # 縦のドット数(横は画面の形で広げる)
const COLOR_LEVELS := 7.0        # 1 色あたりの段(盤の印が読めるよう、タイトルより 1 段多い)
const DITHER := 0.6
const SATURATION := 0.88
const VIGNETTE := 0.45
const SHADE_BANDS := 4.0
const GLOW_GAIN := 2.4

const TILE_TOP := 0.15           # マスの上の面の高さ
const MARK_SIZE := 0.92          # マスの印の大きさ(1 マスに対して)

# ---- カメラ:盤をななめ上から。画面の左に寄せるのは frustum のずらし(ゆがませない) ----
const CAM_POS := Vector3(0.0, 17.0, 10.5)   # 遠くから(奥のマスが小さくなりすぎない)・見下ろし約 58 度
const CAM_LOOK := Vector3(0.0, 0.0, 0.3)
const CAM_FOV := 34.0
const CAM_NEAR := 0.5
## 盤のまん中を出す場所(画面の幅・高さに対して 0〜1)。BattleScreen が盤の場所から決めて渡す
const BOARD_CENTER_DEFAULT := Vector2(0.24, 0.45)

# ---- 光(タイトルの世界と同じ夕方) ----
const AMBIENT := Color(0.34, 0.37, 0.55)
const AMBIENT_ENERGY := 1.25
const SUN_COLOR := Color(0.90, 0.62, 0.50)
const SUN_ENERGY := 1.25
const SUN_ROT := Vector3(-50.0, -200.0, 0.0)
const FOG_COLOR := Color(0.10, 0.08, 0.12)
const FOG_DENSITY := 0.035
const LANTERN_COLOR := Color(1.0, 0.62, 0.28)
const LANTERN_ENERGY := 1.6
const LANTERN_RANGE := 2.6
const LANTERN_OFFSET := Vector3(0.24, 0.42, 0.06)

# ---- 人形と敵 ----
const DOLL_KEYS := {"tomoshi": "tomoshi_mori", "hariko": "hariko"}
const ENEMY_KEYS := {"kage_nezumi": "shadow_rat", "sabi_heitai": "rust_soldier"}
const DOLL_ROT := 15.0           # 人形の向き(度。0 = 手前(カメラ)を向く。顔が見えるよう手前向き)
const ENEMY_ROT := 0.0           # 敵の向き(手前を向く)
const HOP_H := 0.35              # 攻撃のときの跳ねる高さ

# ---- 盤のまわりの景色(HAKO の物だけ) ----
const GROUND := {"x0": -9, "x1": 9, "z0": -9, "z1": 5, "y": -0.45}   # 盤の外にしく、低いマス(盤より下)
const GROUND_TINT := Color(0.45, 0.42, 0.55)   # 盤の外のマスを暗く・青く(盤と見分ける)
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
