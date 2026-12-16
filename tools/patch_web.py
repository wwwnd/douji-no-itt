#!/usr/bin/env python3
"""ブラウザ版の書き出し(build/web/index.js)に足す直し(画面の細かさを 2 倍まで)。書き出しのあと毎回よぶ(何回よんでも同じ)。
  python3 tools/patch_web.py build/web/index.js
"""
import sys

PATCHES = [
    # 画面の細かさ:スマホ(3 倍)も 2 倍までで描く。字と札を描く重さが約 3 割へる(208 → 140 ms・作者 2026-12-15「2 倍にする」)。3D はもともとドットの大きさ
    ("getPixelRatio:function(){return GodotDisplayScreen.hidpi?window.devicePixelRatio||1:1}",
     "getPixelRatio:function(){return GodotDisplayScreen.hidpi?Math.min(2,window.devicePixelRatio||1):1}"),
]
MARK = "Math.min(2,window.devicePixelRatio||1)"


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
