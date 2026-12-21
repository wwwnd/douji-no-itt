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
# 5) ホーム画面に追加の案内(作者 2026-12-22「タイトル画面の前に出せる?」):スマホでふつうのブラウザから開いたとき、読みこみの上に出す。
#    出さない:ホーム画面から開いた・PC・招待のリンク(?room=。追加すると部屋の番号が消えるため)・「次から出さない」を押した(localStorage)。
#    裏ではゲームの読みこみが進む。縦持ちでは canvas と同じく 90° 回す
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
    "<style>#lt-a2hs{position:fixed;top:0;left:0;width:100vw;height:100vh;z-index:20;display:flex;align-items:center;justify-content:center;"
    "background:rgba(10,8,6,.94);color:#efe3cc;font:500 15px/1.6 -apple-system,'Hiragino Sans','Noto Sans JP',sans-serif;"
    "padding:16px max(24px,env(safe-area-inset-right)) 16px max(24px,env(safe-area-inset-left));box-sizing:border-box}"
    "#lt-a2hs .b{max-width:460px;text-align:center}#lt-a2hs b{display:block;font-size:18px;color:#f0c080;margin-bottom:6px}"
    "#lt-a2hs ol{text-align:left;margin:6px 0 4px;padding-left:1.4em}#lt-a2hs button{font:inherit;font-weight:700;border:0;"
    "border-radius:10px;padding:10px 20px;margin:8px 6px 0;background:#f0a050;color:#1a120a}"
    "#lt-a2hs button.s{background:transparent;color:#efe3cc;border:1px solid rgba(239,227,204,.5)}</style>"
    "<script>(function(){if(location.search.indexOf('room=')>=0)return;if(!matchMedia('(pointer: coarse)').matches)return;"
    "if(navigator.standalone===true||matchMedia('(display-mode: fullscreen)').matches||matchMedia('(display-mode: standalone)').matches)return;"
    "try{if(localStorage.getItem('lt_a2hs_off'))return;}catch(e){}"
    "var ios=/iPhone|iPad|iPod/.test(navigator.userAgent)||(navigator.platform=='MacIntel'&&navigator.maxTouchPoints>1),"
    "ja=(navigator.language||'').indexOf('ja')==0,t=ja?{h:'ホーム画面に追加すると、全画面で遊べます',"
    "s:ios?['画面の下(または上)の 共有ボタン(□に↑)を押す','「ホーム画面に追加」を選ぶ(なければ下へずらす)']:['右上の ︙(メニュー)を押す','「ホーム画面に追加」または「アプリをインストール」を選ぶ'],"
    "e:'ホーム画面の「ともしといと」から開く',p:'このまま遊ぶ',n:'次から出さない'}:{h:'Add to Home Screen to play full screen',"
    "s:ios?['Tap the Share button (square with an arrow)','Choose Add to Home Screen']:['Tap the menu (three dots)','Choose Add to Home screen or Install app'],"
    "e:'Open it from the icon on your Home Screen',p:'Play in browser',n:'Don&#39;t show again'};"
    "function show(){var d=document.createElement('div');d.id='lt-a2hs';"
    "d.innerHTML='<div class=b><b></b><ol><li></li><li></li><li></li></ol><button class=p></button><button class=s></button></div>';"
    "d.querySelector('b').textContent=t.h;var li=d.querySelectorAll('li');li[0].textContent=t.s[0];li[1].textContent=t.s[1];li[2].textContent=t.e;"
    "d.querySelector('.p').textContent=t.p;d.querySelector('.s').innerHTML=t.n;"
    "d.querySelector('.p').onclick=function(){d.remove();};"
    "d.querySelector('.s').onclick=function(){try{localStorage.setItem('lt_a2hs_off','1');}catch(e){}d.remove();};"
    "document.body.appendChild(d);}"
    "if(document.body)show();else document.addEventListener('DOMContentLoaded',show);})();</script>"
    "<style>@media (orientation: portrait) and (pointer: coarse){#canvas{position:fixed!important;top:0!important;left:100vw!important;"
    "transform-origin:0 0!important;transform:rotate(90deg)!important;}"
    "#lt-busy{right:auto;left:44px;bottom:150px;transform:rotate(90deg);transform-origin:0 0;}"
    "#lt-a2hs{left:100vw;width:100vh;height:100vw;transform-origin:0 0;transform:rotate(90deg);}}</style>"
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
