# 戦いの数字はここだけに書く(すべて仮。遊んで直す)。
extends RefCounted

const BOARD_W := 5
const BOARD_H := 5
const TURN_SECONDS := 30      # 1 ターンの時間のはじめの値(画面とサーバーが使う)
const TURN_SECONDS_CHOICES := [30, 45, 60]   # 部屋を作る人が選べる 1 ターンの時間(設定の「ターンの時間」)
const HAND_SIZE := 5          # 毎ターン引く枚数
const ENERGY := 3             # 毎ターンの力(カードに使う量。画面の呼び方は battle_theme.gd の WORD_POWER)
const COMBO_RATE := 1.5       # 2 人で同じ敵を攻撃したときの倍率(切り捨て)

# カード 4 種。cost = 使う力
const CARDS := {
	"aruku": {"name": "歩く", "cost": 1, "kind": "move", "steps": 1},
	"tomosu": {"name": "灯す", "cost": 1, "kind": "guard", "block": 5},
	"terasu": {"name": "照らす", "cost": 1, "kind": "shift", "tiles": 1},
	"nuu": {"name": "縫う", "cost": 1, "kind": "attack", "damage": 6},
}

# 人形 2 体。deck = はじめの山札 10 枚
const DOLLS := {
	"tomoshi": {"name": "ともし守り", "hp": 30, "start": Vector2i(1, 4),
		"deck": ["aruku", "aruku", "aruku", "tomosu", "tomosu", "tomosu", "tomosu",
			"terasu", "nuu", "nuu"]},
	"hariko": {"name": "針子", "hp": 30, "start": Vector2i(3, 4),
		"deck": ["aruku", "aruku", "aruku", "tomosu", "tomosu",
			"nuu", "nuu", "nuu", "nuu", "nuu"]},
}

# 敵 2 種。intent = 予告の形(row = 横 1 列 / cross = 十字)
# aim_rate = 予告の中心を「生きている人のマス」にする割合(0.0〜1.0。ほかは盤のどこか)
const ENEMIES := {
	"kage_nezumi": {"name": "影ねずみ", "hp": 20, "damage": 8, "intent": "row", "aim_rate": 0.5},
	"sabi_heitai": {"name": "錆びた兵隊", "hp": 28, "damage": 11, "intent": "cross", "aim_rate": 0.5},
}

# はじめの戦い 1 つ分の敵の並び
const FIRST_BATTLE := [
	{"kind": "kage_nezumi", "pos": Vector2i(1, 0)},
	{"kind": "sabi_heitai", "pos": Vector2i(3, 0)},
]
