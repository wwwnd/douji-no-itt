# 戦いの数字はここだけに書く(すべて仮。遊んで直す)。
extends RefCounted

const BOARD_W := 5
const BOARD_H := 5
const TURN_SECONDS := 20      # 1 ターンの時間のはじめの値(画面とサーバーが使う。時間なしのステージは数えない)
const TURN_SECONDS_CHOICES := [20, 30, 45]   # 部屋を作る人が選べる 1 ターンの時間(設定の「ターンの時間」)
const HAND_SIZE := 5          # 毎ターン引く枚数
const ENERGY := 3             # 毎ターンの力(カードに使う量。画面の呼び方は battle_theme.gd の WORD_POWER)
const COMBO_RATE := 1.5       # 2 人で同じ敵を攻撃したときの倍率(切り捨て)
const FRAY_RATE := 2          # ほつれ:毎ターン敵 1 体(種で決める)が、その回だけ「縫う」をこの倍で受ける(連携の 1.5 倍とは重ねない)。針子だけに見える
const DAMAGE_ROLL := [-2, 0, 2]   # 敵の次のダメージ = 敵の damage + この中の 1 つ(種で決める)。針子だけに見える
const STAGE_HEAL := 10        # ステージに勝って次へ進むとき、2 人の HP をもどす量(最大まで。倒れていた人も起きる)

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
	"kage_nezumi": {"name": "影ねずみ", "hp": 30, "damage": 8, "intent": "row", "aim_rate": 0.5},
	"sabi_heitai": {"name": "錆びた兵隊", "hp": 40, "damage": 11, "intent": "cross", "aim_rate": 0.5},
}

# ステージ(勝つと次へ。負けたら 1 から)。lineup = 敵の並び(奥の列のまん中 (2, 0) は残り秒の札に隠れるので使わない)・hp_rate = 敵の HP の倍率(四捨五入)
# timed = false なら時間なし(練習)。fray = false ならほつれなし(はじめは 2 人で話すことを 1 つにしぼる)。talk = 上に出す「話してみよう」(席 0 ともし守り・席 1 針子。字は scripts/i18n.gd)
const STAGES := [
	{"name": "はじめの一歩", "hp_rate": 1.4, "timed": false, "fray": false,
		"talk": ["光るマスを針子に伝えよう", "ダメージの数とねらう人を伝えよう"],
		"lineup": [{"kind": "kage_nezumi", "pos": Vector2i(2, 1)}]},
	{"name": "はじめの戦い", "hp_rate": 1.0, "timed": false,
		"talk": ["どちらを照らすか相談しよう", "ほつれた敵を 2 人で縫おうと伝えよう"],
		"lineup": [{"kind": "kage_nezumi", "pos": Vector2i(1, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(3, 0)}]},
	{"name": "ねずみの群れ", "hp_rate": 1.0, "timed": true, "talk": [],
		"lineup": [{"kind": "kage_nezumi", "pos": Vector2i(0, 0)}, {"kind": "kage_nezumi", "pos": Vector2i(2, 1)},
			{"kind": "kage_nezumi", "pos": Vector2i(4, 0)}]},
	{"name": "見回り", "hp_rate": 1.1, "timed": true, "talk": [],
		"lineup": [{"kind": "sabi_heitai", "pos": Vector2i(0, 0)}, {"kind": "kage_nezumi", "pos": Vector2i(2, 1)},
			{"kind": "sabi_heitai", "pos": Vector2i(4, 0)}]},
	{"name": "行進", "hp_rate": 1.2, "timed": true, "talk": [],
		"lineup": [{"kind": "sabi_heitai", "pos": Vector2i(0, 0)}, {"kind": "sabi_heitai", "pos": Vector2i(2, 1)},
			{"kind": "sabi_heitai", "pos": Vector2i(4, 0)}]},
]

# はじめの戦い 1 つ分の敵の並び(テストと釣り合いの試しが使う。ステージ 2 と同じ)
const FIRST_BATTLE := [
	{"kind": "kage_nezumi", "pos": Vector2i(1, 0)},
	{"kind": "sabi_heitai", "pos": Vector2i(3, 0)},
]
