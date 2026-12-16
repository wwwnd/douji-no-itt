#!/usr/bin/env python3
"""このゲームだけの足し(tools/apply_config.py が呼ぶ)。
ブラウザ版(Web)の書き出しのプリセットを、export_presets.cfg の終わりに足す(apply_config.py が毎回書き直すので、ここで持つ)。
書き出し:godot --headless --path game --export-release "Web" ../build/web/index.html
"""


# ページの頭に足す物(" は使わない。cfg の字の中に入るため)
# 1) viewport-fit=cover:iPhone の横持ちで、切り欠きの側にも絵を描く(なかったので左に黒い帯が出ていた。押す物は前から左右 48 pt をよける)
# 2) 右下の回るマークと「通信中…」(作者 2026-12-15「バーが動いてない時 不安」)。CSS の動きなので、ゲームが読みこみで止まっていても回る。
#    ページを開いたときから出て、本体が window.__ltBusy(false) で消す(タイトルが出たとき・scripts/web_busy.gd)。
# 4) ホーム画面に追加して開くと URL バーなしの全画面(作者 2026-12-16)。manifest.json とアイコンは tools/patch_web.py が書き出しの横に置く。
#    black-translucent:iPhone の上の帯の下まで絵を描く(帯の字はゲームの上に重なる。横持ちでは帯が出ない)
# 3) 縦向きのスマホ(向きの固定)でも横画面:縦長でタッチの端末なら canvas を 90° 回す。大きさと指の場所は tools/patch_web.py が index.js を直す
HEAD_INCLUDE = (
    "<meta name='viewport' content='width=device-width, user-scalable=no, initial-scale=1.0, viewport-fit=cover'>"
    "<meta name='apple-mobile-web-app-capable' content='yes'><meta name='mobile-web-app-capable' content='yes'>"
    "<meta name='apple-mobile-web-app-status-bar-style' content='black-translucent'>"
    "<meta name='apple-mobile-web-app-title' content='ともしといと'><meta name='theme-color' content='#000000'>"
    "<link rel='apple-touch-icon' href='apple-touch-icon.png'><link rel='manifest' href='manifest.json'>"
    "<style>#lt-busy{position:fixed;right:max(18px,env(safe-area-inset-right));bottom:max(14px,env(safe-area-inset-bottom));"
    "display:flex;align-items:center;gap:10px;z-index:10;pointer-events:none;color:#efe3cc;"
    "font:600 15px/1 -apple-system,'Hiragino Sans','Noto Sans JP',sans-serif;text-shadow:0 1px 3px #000;transition:opacity .4s}"
    "#lt-busy.off{opacity:0}#lt-busy i{width:18px;height:18px;border:3px solid rgba(239,227,204,.25);border-top-color:#f0a050;"
    "border-radius:50%;animation:ltspin .9s linear infinite}@keyframes ltspin{to{transform:rotate(360deg)}}</style>"
    "<script>(function(){var ja=(navigator.language||'').indexOf('ja')==0,el=null,on=true,txt=ja?'通信中…':'Loading…';"
    "function put(){if(!el){if(!document.body)return;el=document.createElement('div');el.id='lt-busy';"
    "el.innerHTML='<i></i><span></span>';document.body.appendChild(el);}"
    "el.lastChild.textContent=txt;el.className=on?'':'off';}"
    "window.__ltBusy=function(v,t){on=!!v;if(t)txt=t;put();};"
    "document.addEventListener('DOMContentLoaded',put);"
    "var mq=window.matchMedia('(orientation: portrait) and (pointer: coarse)');window.__ltRotated=function(){return mq.matches;};})();</script>"
    "<style>@media (orientation: portrait) and (pointer: coarse){#canvas{position:fixed!important;top:0!important;left:100vw!important;"
    "transform-origin:0 0!important;transform:rotate(90deg)!important;}"
    "#lt-busy{right:auto;left:44px;bottom:150px;transform:rotate(90deg);transform-origin:0 0;}}</style>"
)


def extra_presets(c):
    """export_presets.cfg の終わりに足す字(apply_config.py が使う)"""
    return '''
[preset.4]

name="Web"
platform="Web"
runnable=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="../build/web/index.html"

[preset.4.options]

custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include="@HEAD@"
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
'''.replace("@HEAD@", HEAD_INCLUDE)


def apply(c, check):
    return []
