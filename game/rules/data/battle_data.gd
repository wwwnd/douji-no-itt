# 戦いの数字はここだけに書く(すべて仮。遊んで直す)。
extends RefCounted

const BOARD_W := 5
const BOARD_H := 5
const TURN_SECONDS := 20      # 1 ターンの時間のはじめの値(画面とサーバーが使う。時間なしの 1 章は数えない)
const TURN_SECONDS_CHOICES := [20, 30, 45]   # 部屋を作る人が選べる 1 ターンの時間(設定の「ターンの時間」)
const HAND_SIZE := 5          # 毎ターン引く枚数
const ENERGY := 3             # 毎ターンの力(カードに使う量。画面の呼び方は battle_theme.gd の WORD_POWER)
const COMBO_RATE := 1.5       # 2 人で同じ敵を攻撃したときの倍率(切り捨て)
const FRAY_RATE := 2          # ほつれ:毎ターン敵 1 体(種で決める)が、その回だけ「縫う」をこの倍で受ける(連携の 1.5 倍とは重ねない)。針子だけに見える
const DAMAGE_ROLL := [-2, 0, 2]   # 敵の次のダメージ = 敵の damage + この中の 1 つ(種で決める)。針子だけに見える

# カード。cost = 使う力。doll = 持てる人形(tomoshi / hariko / any)。rare = 稀さ(start はじめ / common 並 / rare 宝。ごほうびに出る割合は chapter_data の RARE_WEIGHT)
# up = 1 枚強くした(休む・できごと)ときに上書きする数字。カードの名前に「+」が付く(例 "nuu+")。exhaust = この戦いで 1 回だけ(使うと戦いの間は消える)
# kind:move(steps マス動く)/guard(守り block。share = となりの相棒にも)/shift(敵 1 体の予告を tiles マスずらす)/attack(damage。hits 回・stop = その敵はこのターン攻撃しない・row = ねらった敵と同じ横の列の敵みんな)
#  /swap(相棒と場所を入れかえる。移動の段)/heal(HP をもどす)/guard_all(2 人とも守り)/clear(自分のまわり radius マスの予告を消す。守りの段・ともし守りが見るマス)
# 見える物の分け方と合わせる:ともし守りの札はマス(予告)をいじる・守る。針子の札は数(ダメージ・ねらう人・ほつれ)を見て攻める
const CARDS := {
	"aruku": {"name": "歩く", "cost": 1, "kind": "move", "steps": 1, "doll": "any", "rare": "start", "up": {"cost": 0}},
	"kakeashi": {"name": "かけ足", "cost": 1, "kind": "move", "steps": 2, "doll": "any", "rare": "common", "up": {"cost": 0}},
	"irekawari": {"name": "入れかわり", "cost": 0, "kind": "swap", "doll": "any", "rare": "common", "up": {"block": 3}},
	"hitoyasumi": {"name": "ひと休み", "cost": 1, "kind": "heal", "heal": 4, "exhaust": true, "doll": "any", "rare": "common", "up": {"heal": 7}},
	"tomosu": {"name": "灯す", "cost": 1, "kind": "guard", "block": 5, "doll": "tomoshi", "rare": "start", "up": {"block": 8}},
	"terasu": {"name": "照らす", "cost": 1, "kind": "shift", "tiles": 1, "doll": "tomoshi", "rare": "start", "up": {"cost": 0}},
	"itoakari": {"name": "糸灯り", "cost": 1, "kind": "guard", "block": 3, "share": 3, "doll": "tomoshi", "rare": "common", "up": {"block": 5, "share": 5}},
	"rounokabe": {"name": "ろうの壁", "cost": 2, "kind": "guard", "block": 10, "doll": "tomoshi", "rare": "common", "up": {"block": 14}},
	"todai": {"name": "灯台", "cost": 1, "kind": "clear", "radius": 1, "doll": "tomoshi", "rare": "common", "up": {"cost": 0}},
	"yuragi": {"name": "ゆらめき", "cost": 1, "kind": "shift", "tiles": 2, "doll": "tomoshi", "rare": "common", "up": {"cost": 0}},
	"yoake": {"name": "夜明け", "cost": 2, "kind": "guard_all", "block": 10, "exhaust": true, "doll": "tomoshi", "rare": "rare", "up": {"block": 14}},
	"nuu": {"name": "縫う", "cost": 1, "kind": "attack", "damage": 6, "doll": "hariko", "rare": "start", "up": {"damage": 9}},
	"nuitome": {"name": "縫いとめ", "cost": 1, "kind": "attack", "damage": 3, "stop": true, "doll": "hariko", "rare": "common", "up": {"damage": 6}},
	"matsuri": {"name": "まつり縫い", "cost": 2, "kind": "attack", "damage": 5, "hits": 2, "doll": "hariko", "rare": "common", "up": {"damage": 7}},
	"tachikiri": {"name": "裁ち切り", "cost": 2, "kind": "attack", "damage": 7, "row": true, "doll": "hariko", "rare": "common", "up": {"damage": 10}},
	"kinnohari": {"name": "金の針", "cost": 3, "kind": "attack", "damage": 20, "doll": "hariko", "rare": "rare", "up": {"damage": 28}},
}
const UP_MARK := "+"   # 強くした札の名前の印

# 札 1 枚の数字(強くした札 "nuu+" は up を上書き)。知らない札は {}
static func card(id) -> Dictionary:
	if not (id is String): return {}
	var up: bool = id.ends_with(UP_MARK)
	var base: String = id.trim_suffix(UP_MARK) if up else id
	if not CARDS.has(base): return {}
	var c: Dictionary = CARDS[base].duplicate()
	if up:
		if not c.has("up"): return {}
		for k in c["up"]: c[k] = c["up"][k]
		c["name"] = c["name"] + UP_MARK
	c["id"] = id
	c["base"] = base
	return c

static func has_card(id) -> bool:
	return not card(id).is_empty()

# 人形 2 体。deck = はじめの山札 10 枚(1 章のはじめは歩く・灯す・縫うだけ。照らすは 1 章の 2 戦目でもらう = chapter_data)
# fill = ごほうび・店の札が足りないときにうめる札(前から順に。1 つ目は候補が 0 枚のときの 1 枚)
const DOLLS := {
	"tomoshi": {"name": "ともし守り", "hp": 30, "start": Vector2i(1, 4),
		"deck": ["aruku", "aruku", "aruku", "tomosu", "tomosu", "tomosu", "tomosu",
			"terasu", "nuu", "nuu"],
		"first_deck": ["aruku", "aruku", "aruku", "tomosu", "tomosu", "tomosu", "tomosu", "nuu", "nuu", "nuu"],
		"fill": ["tomosu", "aruku", "terasu"]},
	"hariko": {"name": "針子", "hp": 30, "start": Vector2i(3, 4),
		"deck": ["aruku", "aruku", "aruku", "tomosu", "tomosu",
			"nuu", "nuu", "nuu", "nuu", "nuu"],
		"first_deck": ["aruku", "aruku", "aruku", "tomosu", "tomosu", "nuu", "nuu", "nuu", "nuu", "nuu"],
		"fill": ["nuu", "aruku", "tomosu"]},
}

# 敵。intent = 予告の形(row 横 1 列 / rows2 横 2 列 / cross 十字 / cross2 十字 2 つ / x ななめ × / box 3×3 / col 縦 1 列 / cols2 縦 2 列 / ring 自分のまわり 8 マス)
# aim_rate = 予告の中心を「生きている人のマス」にする割合(0.0〜1.0。ほかは盤のどこか)
# mark = 盤の予告の模様(0 しま / 1 格子)・shape = 形の印(circle 丸 / square 四角 / triangle 三角 / diamond ひし形 / star 星 / hex 六角)。色だけで分けない
# move = 攻撃のあと動く(hop 1 マスとぶ / dash 予告の列へ走る / approach ねらう人へ 1 マス)。every = 何ターンに 1 回攻撃するか(ためるあいだも予告は同じ。ためる数は針子だけに見える)
# size = 何マス四方(2 = 2×2)。wind = ねじを巻くまでのターン(そのターンは攻撃しない・2 人で連携すると WIND_RATE 倍。のこりは針子だけに見える)
# king = しっぽでつながる(chapter_data のボス)。gold = たおしたときの糸巻き(ごほうび)
const ENEMIES := {
	"kage_nezumi": {"name": "影ねずみ", "hp": 30, "damage": 8, "intent": "row", "aim_rate": 0.5, "mark": 0, "shape": "circle"},
	"sabi_heitai": {"name": "錆びた兵隊", "hp": 40, "damage": 11, "intent": "cross", "aim_rate": 0.5, "mark": 1, "shape": "square"},
	"shimi_moth": {"name": "しみ蛾", "hp": 10, "damage": 5, "intent": "x", "aim_rate": 0.6, "mark": 1, "shape": "triangle", "move": "hop"},
	"ink_hand": {"name": "インクの手", "hp": 26, "damage": 14, "intent": "box", "aim_rate": 0.7, "mark": 0, "shape": "diamond", "every": 2},
	"big_shadow_rat": {"name": "大きな影ねずみ", "hp": 80, "damage": 9, "intent": "rows2", "aim_rate": 0.6, "mark": 0, "shape": "circle"},
	"rat_king": {"name": "ねずみの王さま", "hp": 44, "damage": 6, "intent": "row", "aim_rate": 0.7, "mark": 0, "shape": "star", "king": true},
	"wind_dog": {"name": "ぜんまい犬", "hp": 22, "damage": 8, "intent": "col", "aim_rate": 0.6, "mark": 1, "shape": "triangle", "move": "dash"},
	"music_dancer": {"name": "オルゴールの踊り子", "hp": 32, "damage": 7, "intent": "ring", "aim_rate": 0.8, "mark": 0, "shape": "hex", "move": "approach"},
	"tin_cannon": {"name": "ブリキの大砲", "hp": 70, "damage": 18, "intent": "cols2", "aim_rate": 0.7, "mark": 1, "shape": "diamond", "every": 2},
	"wind_general": {"name": "ぜんまい将軍", "hp": 190, "damage": 13, "intent": "cross2", "aim_rate": 0.8, "mark": 1, "shape": "star", "size": 2, "wind": 3},
}
const WIND_RATE := 2          # ねじを巻くターンに 2 人で同じ敵を攻撃したときの倍率(連携の 1.5 倍のかわり。ほつれとも重ねない)
const KING_TIE_RATE := 1.0    # しっぽでつながっている間:先頭の 1 体が 生きている体の数 × damage × これ でたたく
const KING_TAILS := [[Vector2i(1, 1), Vector2i(1, 2), Vector2i(0, 2)], [Vector2i(3, 1), Vector2i(3, 2), Vector2i(4, 2)]]   # しっぽの先が出るマス(毎ターン種で 1 つずつ。ともし守りだけに見える)
const GEAR_BOSS_TILES := 8    # ぜんまい将軍の HP が半分を切ると、歯車のマスがこの数まで広がる
const SAFE_HP := 1            # 練習(筋書き)の戦いでは HP がこれより下がらない(しおりが糸でつなぎとめる)

# 遺物(2 人の物。宝・強い敵・店)。fx = 効きめ(rules/run.gd・battle_setup.gd・battle_phases.gd が読む)
const RELICS := {
	"rousoku": {"name": "予備のろうそく", "fx": {"start_block": 4}},
	"yubinuki": {"name": "銀の指ぬき", "fx": {"attack_plus": 1}},
	"itomaki": {"name": "大きな糸巻き", "fx": {"max_hp": 6}},
	"oshibana": {"name": "押し花のしおり", "fx": {"win_heal": 4}},
	"haribako": {"name": "針箱", "fx": {"first_energy": 1}},
}

# はじめの戦い 1 つ分の敵の並び(テストと釣り合いの試しが使う。ステージ 2 と同じ)
const FIRST_BATTLE := [
	{"kind": "kage_nezumi", "pos": Vector2i(1, 0)},
	{"kind": "sabi_heitai", "pos": Vector2i(3, 0)},
]
