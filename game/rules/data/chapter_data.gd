# 章・地図・戦いの組み合わせ・筋書き(練習)・ごほうび・休む・店・ふしぎ(できごと)の数字はここだけに書く(遊んで直す)。
# 札・敵・遺物の数字は battle_data.gd。くわしくは docs/設計図/章と地図.md
extends RefCounted

# ---- 戦いの組み合わせ ----
# lineup = 敵の並び(hp を書くとその数。奥の列のまん中 (2, 0) は残り秒の札に隠れるので使わない)・fray = ほつれ・safe = 練習(HP が 1 より下がらない)
# talk = 上に出す「話してみよう」(席 0 ランタ・席 1 ツムギ)・gears = 歯車のマスの数(2 章)
# script = 筋書き(1 章のボスの前まで。ターンごと):hand = 引く札(席ごと)・at = 予告の中心(敵の番号 → マス か 人の番号)・fray = ほつれの敵・talk
# gift = この戦いの前に山札に入る札(席ごと。はじめて手札に出たとき説明の窓)・unlock = 勝ったあとのごほうびに出るようになる札
# keepsake = 勝つと 2 人とももらう思い出の品(keepsake_data.gd の ITEMS。2 人の部屋に飾る)
const BATTLES := {
	"c1_first": {"name": "はじめの一歩", "fray": false, "safe": true,
		"lineup": [{"kind": "kage_nezumi", "pos": Vector2i(2, 1), "hp": 30}],
		"talk": ["攻撃が来るマスをツムギに伝えよう", "ダメージの数とねらう人を伝えよう"],
		"script": [
			{"hand": [["aruku", "aruku", "tomosu", "tomosu", "tomosu"], ["aruku", "aruku", "nuu", "tomosu", "tomosu"]], "at": {0: 0},
				"talk": ["攻撃が来る列から 上へ 1 歩 にげよう。ツムギにも「上へ」と伝えて", "「次 8」を伝えて、どこへ歩くか聞こう。針の一撃で攻撃も"]},
			{"hand": [["tomosu", "tomosu", "tomosu", "aruku", "aruku"], ["nuu", "tomosu", "tomosu", "aruku", "aruku"]], "at": {0: 1},
				"talk": ["またねらわれた。灯火の盾の守り 5 で ダメージが へる", "ツムギも灯火の盾で守れる。針の一撃も 1 枚"]},
			{"hand": [["nuu", "nuu", "tomosu", "aruku", "tomosu"], ["nuu", "nuu", "nuu", "aruku", "tomosu"]], "at": {0: 0},
				"talk": ["ツムギと同じ敵を針の一撃でねらうと 1.5 倍(連携)", "ランタと同じ敵を縫おう(連携 1.5 倍)"]},
		],
		"unlock": ["kakeashi", "itoakari", "nuitome"]},
	"c1_second": {"name": "はじめの戦い", "fray": true, "safe": true,
		"lineup": [{"kind": "kage_nezumi", "pos": Vector2i(1, 0), "hp": 30}, {"kind": "sabi_heitai", "pos": Vector2i(3, 0), "hp": 34}],
		"gift": [["terasu"], []],
		"talk": ["どちらを照らすか相談しよう", "ほつれた敵を 2 人で縫おうと伝えよう"],
		"script": [
			{"hand": [["terasu", "tomosu", "tomosu", "aruku", "aruku"], ["aruku", "nuu", "nuu", "tomosu", "aruku"]], "at": {0: Vector2i(1, 4), 1: Vector2i(3, 3)}, "fray": 0,
				"talk": ["影はらいで ねずみの列を 上へずらそう。兵隊の十字はツムギに", "ほつれの敵は針の一撃が 2 倍。十字にいるなら 左へ"]},
			{"hand": [["terasu", "tomosu", "nuu", "tomosu", "aruku"], ["nuu", "nuu", "nuu", "aruku", "tomosu"]], "at": {0: 1, 1: 0}, "fray": 1,
				"talk": ["影はらいか足取りで よけよう。ほつれはツムギに聞く", "ほつれは兵隊。ランタにも伝えて 2 人で縫おう"]},
			{"hand": [["nuu", "nuu", "tomosu", "terasu", "aruku"], ["nuu", "nuu", "nuu", "tomosu", "aruku"]], "at": {0: 0, 1: 1}, "fray": 0,
				"talk": ["のこりを 2 人で縫おう", "ほつれの敵を ねらおう"]},
		],
		"unlock": ["rounokabe", "matsuri", "hitoyasumi"]},
	"c1_moth": {"name": "蛾とインク", "fray": true, "safe": true,
		"lineup": [{"kind": "shimi_moth", "pos": Vector2i(0, 1)}, {"kind": "ink_hand", "pos": Vector2i(2, 1)}, {"kind": "shimi_moth", "pos": Vector2i(4, 1)}],
		"talk": ["インクの手のマスは 2 ターン光る。いつ来るかツムギに聞こう", "「ため あと 1」= 次のターンは来ない。ランタに伝えよう"],
		"script": [
			{"at": {0: 0, 1: 1, 2: 1}, "fray": 1,
				"talk": ["インクの手の 3×3 は 2 ターン光る。蛾は 1 マスずつ とぶ", "インクの手は「ため」。次のターンは来ない、と伝えよう"]},
			{"at": {0: 1, 2: 0}, "fray": 0,
				"talk": ["インクの手は このターン 来る。3×3 から出よう", "インクの手が来る(ため 0)。蛾は弱いので影縫いも"]},
		],
		"unlock": ["todai", "tachikiri", "irekawari"]},
	"c1_big": {"name": "大きな影ねずみ", "fray": true, "safe": true,
		"lineup": [{"kind": "big_shadow_rat", "pos": Vector2i(2, 1)}],
		"talk": ["横 2 列が光る。どの列が空いているか伝えよう", "ダメージが大きい。守るか よけるか相談しよう"],
		"script": [{"at": {0: 0}}, {"at": {0: 1}}],
		"unlock": ["yuragi"], "keepsake": "yarn"},
	"c1_boss": {"name": "ねずみの王さま", "fray": true, "boss": "king", "keepsake": "crown",
		"lineup": [{"kind": "rat_king", "pos": Vector2i(0, 1)}, {"kind": "rat_king", "pos": Vector2i(2, 1)}, {"kind": "rat_king", "pos": Vector2i(4, 1)}],
		"talk": ["しっぽのマス(光る輪)をツムギに伝えよう。そこで攻撃すると切れる", "つながっている間は 1 体が まとめてたたく。しっぽを切ろう"]},
	"c2_patrol": {"name": "見回り", "fray": true, "gears": 2,
		"lineup": [{"kind": "sabi_heitai", "pos": Vector2i(0, 0)}, {"kind": "wind_dog", "pos": Vector2i(2, 1)}, {"kind": "sabi_heitai", "pos": Vector2i(4, 0)}]},
	"c2_dance": {"name": "踊り場", "fray": true, "gears": 2,
		"lineup": [{"kind": "shimi_moth", "pos": Vector2i(0, 0), "hp": 20}, {"kind": "music_dancer", "pos": Vector2i(2, 1)}, {"kind": "shimi_moth", "pos": Vector2i(4, 0), "hp": 20}]},
	"c2_kennel": {"name": "犬小屋", "fray": true, "gears": 3,
		"lineup": [{"kind": "wind_dog", "pos": Vector2i(0, 0)}, {"kind": "wind_dog", "pos": Vector2i(2, 1)}, {"kind": "wind_dog", "pos": Vector2i(4, 0)}]},
	"c2_march": {"name": "行進", "fray": true, "gears": 2,
		"lineup": [{"kind": "sabi_heitai", "pos": Vector2i(0, 0), "hp": 44}, {"kind": "sabi_heitai", "pos": Vector2i(2, 1), "hp": 44}, {"kind": "sabi_heitai", "pos": Vector2i(4, 0), "hp": 44}]},
	"c2_cannon": {"name": "ブリキの大砲", "fray": true, "gears": 2, "keepsake": "train",
		"lineup": [{"kind": "wind_dog", "pos": Vector2i(0, 0)}, {"kind": "tin_cannon", "pos": Vector2i(2, 1)}]},
	"c2_boss": {"name": "ぜんまい将軍", "fray": true, "gears": 2, "boss": "general", "keepsake": "tin_doll",
		"lineup": [{"kind": "wind_general", "pos": Vector2i(1, 1)}],   # 2×2 は奥から 2・3 段目(いちばん奥だと残り秒の札に隠れる)
		"talk": ["十字が出ないターンは ねじを巻いている。歯車のマスも伝えよう", "「ねじまで あと n」を伝えよう。巻くターンに 2 人で攻めると 2 倍"]},
}

# ---- 章 ----
# fixed = 1 本道の地図([マスの種類, 戦いの名前])/2 章は first → 分かれ道(fork の中から種で 2 本・どれも 3 マス)→ last(休む → ボス)
# マスの種類:battle 戦い / elite 強い敵 / treasure 宝 / event ふしぎ / shop 店 / rest 休む / boss ボス
# timed = 1 ターンの時間を数えるか(1 章は練習で時間なし)・unlock_all = この章から全部の札がごほうびに出る・hp_rate = 敵の HP の倍率(lineup に hp を書いた敵には かけない)
const CHAPTERS := [
	{"name": "夕ぐれの野原", "timed": false,
		"fixed": [["battle", "c1_first"], ["battle", "c1_second"], ["treasure", ""], ["battle", "c1_moth"],
			["elite", "c1_big"], ["rest", ""], ["boss", "c1_boss"]]},
	{"name": "ブリキの町", "timed": true, "unlock_all": true, "hp_rate": 1.4,
		"battles": ["c2_patrol", "c2_dance", "c2_kennel", "c2_march"], "elite": "c2_cannon", "boss": "c2_boss",
		"first": ["battle"],
		"fork": [["battle", "event", "battle"], ["shop", "battle", "event"], ["treasure", "elite", "shop"], ["event", "elite", "battle"]],
		"last": ["rest", "boss"],
		"events": ["tea", "music_box", "tin_shop", "two_doors"]},
]

# ---- ごほうび・休む・店 ----
const REWARD_CARDS := 3               # 戦いのあと、席ごとに 3 枚から 1 枚(飛ばせる)
const RARE_WEIGHT := 15               # ごほうび・店に「宝」の札が出る重さ(並 は 100 - これ)
const GOLD := {"battle": 10, "elite": 18, "boss": 25}   # 勝ったときの糸巻き(席ごと)
const REST_HEAL := 12                 # 休む:HP をもどす量
const CHAPTER_HEAL := 1.0             # 章をこえたとき HP をもどす割合(最大に対して)
const SHOP_CARDS := 3                 # 店:席ごとの札の数
const REMOVABLE := ["aruku", "tomosu", "nuu"]   # ふしぎの remove で消せる はじめの札(前から順にさがす)
## ごほうび・できごとの card の種類 → 入る札の kind(battle_data の CARDS の kind)。pool / rare は kind で分けない
const CARD_POOL_KINDS := {"attack": ["attack", "move"], "guard": ["guard", "shift", "clear", "guard_all", "heal"]}
const PRICE := {"common": 14, "rare": 32, "relic": 30, "remove": 20}

# ---- ふしぎ(できごと)----
# 2 人がそれぞれ a か b を選ぶ。同じ物を選んだら「おそろい」で same のおまけも付く。fx は選んだ人に効く(relic・gold_need は 2 人の物)
# fx:hp(もどす/へる)・gold(糸巻き)・card("attack"/"guard"/"rare"/"pool" の 1 枚)・upgrade(札 1 枚を強く)・remove(はじめの札を 1 枚けす)・
#     next_block(次の戦いのはじめの守り)・relic(遺物 1 つ。2 人で 1 つ)
const EVENTS := {
	"tea": {"name": "しおりのお茶", "text": "しおりが お茶を いれてくれた。",
		"a": {"label": "飲む", "fx": {"hp": 8}}, "b": {"label": "つつんでもらう", "fx": {"gold": 12}},
		"same": {"a": {"gold": 12}, "b": {"hp": 8}}},
	"music_box": {"name": "こわれたオルゴール", "text": "ねじの外れたオルゴールが 道に落ちている。",
		"a": {"label": "直す", "fx": {"upgrade": 1}}, "b": {"label": "鳴らす", "fx": {"next_block": 6}},
		"same": {"a": {"next_block": 6}, "b": {"upgrade": 1}}},
	"tin_shop": {"name": "ブリキの店主", "text": "ブリキの店主が ひそひそ声で よびとめる。",
		"a": {"label": "札を売る", "fx": {"remove": 1, "gold": 15}}, "b": {"label": "遺物を買う", "fx": {"gold": -30, "relic": 1}, "gold_need": 30},
		"same": {"a": {"gold": 5}, "b": {"gold": 15}}},
	"two_doors": {"name": "2 つの扉", "text": "赤い扉と 青い扉。どちらも 少しだけ 開いている。",
		"a": {"label": "赤い扉", "fx": {"card": "attack"}}, "b": {"label": "青い扉", "fx": {"card": "guard"}},
		"same": {"a": {"card": "rare"}, "b": {"card": "rare"}}},
}
