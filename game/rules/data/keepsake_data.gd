# 思い出の品と、はなし(会話)の表。数字と文はここだけ(足し方は docs/設計図/足し方.md・しくみは docs/設計図/部屋.md)。
# 品は強い敵・ボスをたおすと 2 人とも同じ物をもらう(chapter_data の BATTLES の "keepsake")。2 人の部屋に飾る。
# はなしの行は [話す人, 文]。話す人:"lanta" ランタ/"tsumugi" ツムギ/"" 地の文(名前を出さない)。
extends RefCounted

# 品:name = 呼び名・talk = 部屋で「思い出す」を押したときのはなし
const ITEMS := {
	"yarn": {"name": "毛糸玉", "talk": [
		["tsumugi", "この毛糸…ふたりで マフラーを編んだときの。"],
		["lanta", "とちゅうで こんがらがって、ふたりで笑ったっけ。"]]},
	"crown": {"name": "紙の王冠", "talk": [
		["lanta", "これ、ぼくが作った王冠だ。"],
		["tsumugi", "わたしの誕生日に くれたんだよね。少し大きすぎた。"]]},
	"train": {"name": "ブリキの汽車", "talk": [
		["tsumugi", "ぜんまいを巻くと 走る汽車。"],
		["lanta", "いつか ふたりで ほんものに乗ろうって、言ってた気がする。"]]},
	"tin_doll": {"name": "ぜんまいのブリキ人形", "talk": [
		["lanta", "ブリキの人形…ふたりで 選んだんだ。"],
		["tsumugi", "おそろいのを ひとつずつ。もう片方は どこだろう。"]]},
}

# 部屋の飾る所(置く順 = 新しい品が入る順)。画面の上の場所は scripts/ui/battle_theme.gd の NEST_SPOTS
const SPOTS := ["shelf_l", "shelf_r", "window", "desk", "floor_l", "floor_r"]
const SPOT_NAMES := {"shelf_l": "棚の左", "shelf_r": "棚の右", "window": "窓辺", "desk": "机の上", "floor_l": "床の左", "floor_r": "床の右"}

# はじめの話(1 章のはじめの地図に入るとき。scripts/ui/prologue.gd)
const PROLOGUE := [
	["", "夕ぐれの絵本の国で、ふたりは目をさました。"],
	["lanta", "あいつらは、なにもかもを奪っていく。それだけしか、いまはわからない。"],
	["tsumugi", "わたしたちの大切な記憶や気持ちまで、取られちゃったのかな？"],
	["lanta", "きっと、大事なものを たくさん奪われたんだ。"],
	["tsumugi", "じゃあ、取り返しに行こう。ふたりで。"],
]

# 章の終わり(その章のボスのあと。1 回だけ):章の番号 → はなし
const CHAPTER_TALK := {
	1: [["lanta", "思い出が ひとつ もどってきた。"],
		["tsumugi", "「紙の王冠」…ふたりの部屋に 飾ろうよ。"],
		["lanta", "次は ブリキの町だ。きっと まだ 取り返せる。"]],
	2: [["tsumugi", "ブリキの人形…これも、ふたりの思い出。"],
		["lanta", "少しずつ 思い出してきた。なぜ ここに いるのか。"]],
}

const NAMES := {"lanta": "ランタ", "tsumugi": "ツムギ"}
