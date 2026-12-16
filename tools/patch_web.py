#!/usr/bin/env python3
"""ブラウザ版の書き出し(build/web/index.js)に足す直し(縦持ちの横画面・画面の細かさを 3 倍まで)。書き出しのあと毎回よぶ(何回よんでも同じ)。
  python3 tools/patch_web.py build/web/index.js

縦向きのスマホでも横画面で遊ぶ(作者 2026-12-15「スマホの向き固定でも強制で横画面に」):
  ページが縦長でタッチの端末のときは、画面(canvas)を横長の大きさで作り、CSS で 90° 回して置く(回し方は apply_extra.py の HEAD_INCLUDE)。
  Godot はページの大きさから canvas の大きさを決め、指の場所を canvas の四角から計算するので、その 2 か所を
  window.__ltRotated()(回しているか)を見て 縦横を入れかえるようにする。回していなければ もとの計算のまま。
"""
import sys

PATCHES = [
    # 1) canvas の大きさ:回しているときは ページの 縦 × 横 を 横 × 縦 に
    ("width=Math.floor(window.innerWidth*scale);height=Math.floor(window.innerHeight*scale)",
     "const ltR=!!(window.__ltRotated&&window.__ltRotated());"
     "width=Math.floor((ltR?window.innerHeight:window.innerWidth)*scale);height=Math.floor((ltR?window.innerWidth:window.innerHeight)*scale)"),
    # 3) 画面の細かさ:スマホの 3 倍の画面は 3 倍のまま くっきり描く(作者 2026-12-16「全部 3 倍」。2 倍は 1.5 倍に引きのばされ 字がぼやけた)。それより細かい画面も 3 倍まで
    ("getPixelRatio:function(){return GodotDisplayScreen.hidpi?window.devicePixelRatio||1:1}",
     "getPixelRatio:function(){return GodotDisplayScreen.hidpi?Math.min(3,window.devicePixelRatio||1):1}"),
    # 2) 指・マウスの場所:回しているときは 画面の右上が canvas の左上(canvas の x = 画面の下向き・y = 画面の左向き)
    ("computePosition:function(evt,rect){const canvas=GodotConfig.canvas;",
     "computePosition:function(evt,rect){const canvas=GodotConfig.canvas;"
     "if(window.__ltRotated&&window.__ltRotated()){const k=canvas.width/Math.max(1,window.innerHeight);"
     "return[evt.clientY*k,(window.innerWidth-evt.clientX)*k]}"),
]
MARK = "window.__ltRotated"


def patch(path: str) -> int:
    s = open(path, encoding="utf-8").read()
    if MARK in s:
        print("patch_web: もう直してある"); return 0
    for old, new in PATCHES:
        if s.count(old) != 1:
            print(f"patch_web: NG 見つからない(Godot の版が変わった?):{old[:60]}"); return 1
        s = s.replace(old, new)
    open(path, "w", encoding="utf-8").write(s)
    print("patch_web: OK"); return 0


if __name__ == "__main__":
    sys.exit(patch(sys.argv[1] if len(sys.argv) > 1 else "build/web/index.js"))
