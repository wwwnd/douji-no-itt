extends RefCounted
class_name CardText
## 札・遺物・敵の説明の字(扇の札の短い字・はじめての札の説明の窓・ごほうび・店)。数字は rules/data から読む(ここに数字を書かない)。
## 字は tr() で英語に(scripts/i18n.gd)。

const Data := preload("res://rules/data/battle_data.gd")

const KIND_NAME := {"move": "移動", "guard": "守り", "shift": "ずらす", "attack": "攻撃", "swap": "移動", "heal": "回復",
	"guard_all": "守り", "clear": "ずらす"}

## 扇の札の 2 行目(短く)
static func short(card: Dictionary) -> String:
	match card.get("kind", ""):
		"move": return TranslationServer.translate("%d マス") % card["steps"]
		"guard":
			if card.get("share", 0) > 0: return TranslationServer.translate("守り %d+%d") % [card["block"], card["share"]]
			return TranslationServer.translate("守り %d") % card["block"]
		"guard_all": return TranslationServer.translate("2 人 守り %d") % card["block"]
		"shift": return TranslationServer.translate("ずらす %d") % card["tiles"]
		"clear": return TranslationServer.translate("まわり 消す")
		"swap": return TranslationServer.translate("入れかわる")
		"heal": return TranslationServer.translate("HP +%d") % card["heal"]
		"attack":
			var s: String = TranslationServer.translate("%d ダメージ") % card["damage"]
			if card.get("hits", 1) > 1: s = TranslationServer.translate("%d×%d") % [card["damage"], card["hits"]]
			return s
	return ""

## 効きめのマークの中の数字(札の顔の左下。マークの右に出す)
static func badge_num(card: Dictionary) -> String:
	match card.get("kind", ""):
		"move": return str(card["steps"])
		"guard", "guard_all": return str(card["block"])
		"shift": return str(card["tiles"])
		"clear": return str(card["radius"])
		"heal": return str(card["heal"])
		"swap": return str(card["block"]) if card.get("block", 0) > 0 else ""
		"attack":
			if card.get("hits", 1) > 1: return "%d×%d" % [card["damage"], card["hits"]]
			return str(card["damage"])
	return ""

## 説明の窓・ごほうびの札の本文(2〜4 行)。with_cost = false:最後の「力 n」を出さない(札の顔の丸で見える所)
static func long(card: Dictionary, with_cost := true) -> String:
	var t := func(s: String) -> String: return TranslationServer.translate(s)
	var lines := []
	match card.get("kind", ""):
		"move":
			lines.append(t.call("%d マス動く。予告のマスから出れば よけられる。") % card["steps"])
		"guard":
			lines.append(t.call("守り %d(このターンだけ。先に守りが減る)。") % card["block"])
			if card.get("share", 0) > 0: lines.append(t.call("となりにいる相棒にも 守り %d。") % card["share"])
		"guard_all":
			lines.append(t.call("2 人とも 守り %d。") % card["block"])
		"shift":
			lines.append(t.call("敵 1 体の予告を %d マスずらす。攻撃が来るマスが見えるのは ランタだけ。") % card["tiles"])
		"clear":
			lines.append(t.call("自分のまわり %d マスの予告を消す(動いたあとの場所)。") % card["radius"])
		"swap":
			lines.append(t.call("相棒と場所を入れかえる(歩いたあと)。"))
			if card.get("block", 0) > 0: lines.append(t.call("守り %d。") % card["block"])
		"heal":
			lines.append(t.call("HP を %d もどす。") % card["heal"])
		"attack":
			if card.get("hits", 1) > 1: lines.append(t.call("%d ダメージを %d 回。") % [card["damage"], card["hits"]])
			else: lines.append(t.call("%d ダメージ。") % card["damage"])
			if card.get("row", false): lines.append(t.call("ねらった敵と同じ横の列の敵みんなに。"))
			if card.get("stop", false): lines.append(t.call("その敵は このターン たたかない。"))
			lines.append(t.call("2 人で同じ敵なら 1.5 倍(連携)。ほつれは 2 倍。"))
	if card.get("exhaust", false): lines.append(t.call("この戦いで 1 回だけ。"))
	if with_cost: lines.append(t.call("エネルギー %d") % card.get("cost", 1))
	return "\n".join(lines)

static func kind_name(card: Dictionary) -> String:
	return TranslationServer.translate(KIND_NAME.get(card.get("kind", ""), ""))

static func relic(r: String) -> String:
	var fx: Dictionary = Data.RELICS.get(r, {}).get("fx", {})
	var t := func(s: String) -> String: return TranslationServer.translate(s)
	for k in fx:
		match k:
			"start_block": return t.call("戦いのはじめ、2 人とも 守り %d。") % fx[k]
			"attack_plus": return t.call("攻撃の札のダメージ +%d。") % fx[k]
			"max_hp": return t.call("2 人とも 最大 HP +%d。") % fx[k]
			"win_heal": return t.call("戦いに勝つと 2 人とも HP +%d。") % fx[k]
			"first_energy": return t.call("戦いの 1 ターン目、エネルギー +%d。") % fx[k]
	return ""
