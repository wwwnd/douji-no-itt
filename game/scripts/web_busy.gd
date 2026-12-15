extends RefCounted
class_name WebBusy
## ブラウザ版:右下の回るマークと「通信中…」(ページの頭に足した物・tools/apply_extra.py の HEAD_INCLUDE)。
## CSS で回るので、ゲームが読みこみやシェーダーの組み立てで止まっていても回り続ける(作者 2026-12-15「バーが動いてない時 不安」)。
## ページを開いたときから出ていて、タイトルが出たら消す。部屋でつないでいる間・戦いに入る幕の裏でも出す。ブラウザ版でなければ何もしない。

static func show(on: bool) -> void:
	if not OS.has_feature("web"): return
	JavaScriptBridge.eval("window.__ltBusy && window.__ltBusy(%s, %s)" % ["true" if on else "false", JSON.stringify(TranslationServer.translate("通信中…"))], true)
