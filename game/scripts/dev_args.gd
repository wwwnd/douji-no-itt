extends RefCounted
## 作者の手もとの試しと撮る道具の引数(godot … -- --local など)を 1 か所で読む。遊ぶ人の画面では何も無い(全部 false・空)。
## 使える物:--local(通信なしで、手もとのルールと自動の相棒で遊ぶ)/--stage=戦いの名前(--local のはじめ。chapter_data の BATTLES・"map2" = 2 章の地図)/
##   --seed=n/--lose(自動の手がわざと負ける。--local なら相棒も)/--auto=create|join|link と --auto-code=ファイル(自動で部屋を作る・入る。tools/room_shots.sh)/
##   --shot-battle=ファイル と --shot-battle-sec=秒(戦いが始まって少しあとの画面を撮る)/--game-menu=秒・--game-title=秒(メニューを開く・タイトルに戻る。tools/record_opening.sh)/
##   --fresh-cards(はじめての札の説明を全部もう一度)/--fresh-story(見た話をわすれる)/--prologue(試しでも はじめの話を出す)
## ほかの所が読む物:--server・--room(net/net_client.gd)/--device(scripts/ui/device.gd)/--lang など(scripts/gfx.gd)/タイトルの --title-*(scripts/title.gd)

static var _args := {}
static var _read := false

static func _all() -> Dictionary:
	if not _read:
		_read = true
		for a in OS.get_cmdline_user_args():
			var kv := a.trim_prefix("--").split("=", true, 1)
			_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return _args

static func has(key: String) -> bool:
	return _all().has(key)

static func value(key: String, default := "") -> String:
	return str(_all().get(key, default))

## 自動の手で動かす(--local・--auto)
static func auto() -> bool:
	return has("auto") or has("local")
