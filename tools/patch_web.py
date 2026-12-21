#!/usr/bin/env python3
"""ブラウザ版の書き出し(build/web/index.js)に足す直し(画面の細かさを 3 倍まで・ホーム画面に追加の全画面)。書き出しのあと毎回よぶ(何回よんでも同じ)。
  python3 tools/patch_web.py build/web/index.js

ホーム画面に追加(作者 2026-12-16):index.js の横に manifest.json とアイコンを置く(ページの頭のタグは apply_extra.py の HEAD_INCLUDE)。
  display=fullscreen:Android は上の帯も消す・iPhone は URL バーなし(standalone と同じ)。向きは書かない(縦でも横でも遊べる)。
  service worker は置かない(古い版が残らないように。公開.md)。
"""
import json
import os
import shutil
import sys

ICON_512 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "assets", "icon", "koala_material_icon_512.png")
MANIFEST = {
    "name": "ともしといと", "short_name": "ともしといと",
    "start_url": "./", "scope": "./", "display": "fullscreen",
    "background_color": "#000000", "theme_color": "#000000",
    "icons": [{"src": "icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "any"}],
}

PATCHES = [
    # 画面の細かさ:スマホの 3 倍の画面は 3 倍のまま くっきり描く(作者 2026-12-16「全部 3 倍」。2 倍は 1.5 倍に引きのばされ 字がぼやけた)。それより細かい画面も 3 倍まで
    ("getPixelRatio:function(){return GodotDisplayScreen.hidpi?window.devicePixelRatio||1:1}",
     "getPixelRatio:function(){return GodotDisplayScreen.hidpi?Math.min(3,window.devicePixelRatio||1):1}"),
]
MARK = "Math.min(3,window.devicePixelRatio||1)"


def home_files(out_dir: str) -> None:
    """ホーム画面に追加のための manifest.json とアイコン(暗い背景つき。iPhone は透明が黒になるため)"""
    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(MANIFEST, f, ensure_ascii=False, indent=1)
    for name in ("apple-touch-icon.png", "icon-512.png"):
        shutil.copyfile(ICON_512, os.path.join(out_dir, name))
    print("patch_web: manifest.json とアイコン OK")


def patch(path: str) -> int:
    home_files(os.path.dirname(os.path.abspath(path)))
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
