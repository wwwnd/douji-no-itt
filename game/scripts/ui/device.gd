extends RefCounted
class_name Device
## 端末の種類を見分ける(1 か所)。スマホ・タブレット(タッチ)と、パソコン(マウスとキーボード)で出し分ける。
##   Device.touch() … タッチの画面がある(iPhone・Android・タッチのブラウザ)。安全な場所(切り欠き・下のバー)をあける。キーの案内は出さない。
##   Device.pc()    … タッチが無い(パソコンのブラウザ・ネイティブの PC 版)。安全な場所はせまく、キーの案内とマウスの「乗った」見た目。
## 試し:--device=touch / --device=pc で決め打ち。
## どちらでも、同じ部屋・同じサーバー・同じ通信(net/)で一緒に遊べる。ちがうのは見せ方と手だけ。

static var force := ""           # "" = 見分ける・"touch"・"pc"
static var _args_read := false

static func touch() -> bool:
	if not _args_read:
		_args_read = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--device="): force = a.substr(9)
	if force != "": return force == "touch"
	return DisplayServer.is_touchscreen_available()

static func pc() -> bool:
	return not touch()
