#!/usr/bin/env python3
"""Godot の書き出しテンプレート(.tpz = zip・1.2GB)から、ブラウザ用(web_nothreads)の部分だけを取り出す。
HTTP の範囲指定(Range)で、zip の目次と必要なファイルだけをダウンロードする(数十 MB)。
2026-11-20 自動更新の段階 1。使い方: python3 tools/fetch_win_templates.py [--version 4.7.2]
置き場所: ~/.local/share/godot/export_templates/<版>.stable/(C# 版は <版>.stable.mono/)
ゲームに .csproj があるときは、自動で C# 版のテンプレートを取る(--mono でも同じ。C# 版にはブラウザ用が入っていないので取らない)。
"""
import os, sys, struct, zlib, urllib.request, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_config

WANT = ("version.txt", "web_nothreads_release.zip", "web_nothreads_debug.zip")


def get(url, start, end):
    req = urllib.request.Request(url, headers={"Range": f"bytes={start}-{end}"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", default="4.7.2")
    ap.add_argument("--linux", action="store_true", help="Linux 用も取る(自動更新の通しの試し用)")
    ap.add_argument("--windows", action="store_true", help="Windows 用も取る(作者の PC で遊ぶ版)")
    ap.add_argument("--mono", action="store_true", help="C# 版(.NET)のテンプレートを取る(.csproj があれば自動)")
    a = ap.parse_args()
    global WANT
    mono = a.mono or opening_config.is_mono()
    if mono: WANT = ("version.txt",)
    if a.linux: WANT = WANT + ("linux_release.x86_64",)
    if a.windows: WANT = WANT + ("windows_release_x86_64.exe", "windows_release_x86_64_console.exe")
    url = (f"https://github.com/godotengine/godot/releases/download/"
           f"{a.version}-stable/Godot_v{a.version}-stable_{'mono_' if mono else ''}export_templates.tpz")
    dest = os.path.expanduser(f"~/.local/share/godot/export_templates/{a.version}.stable" + (".mono" if mono else ""))
    if all(os.path.exists(os.path.join(dest, w)) for w in WANT):
        print("[skip] テンプレートはもうあります:", dest); return
    os.makedirs(dest, exist_ok=True)
    with urllib.request.urlopen(urllib.request.Request(url, method="HEAD"), timeout=60) as r:
        size = int(r.headers["Content-Length"])
    tail = get(url, size - 65536, size - 1)
    i = tail.rfind(b"PK\x05\x06")
    if i < 0: sys.exit("zip の終わりの印が見つからない")
    cd_size, cd_off = struct.unpack("<II", tail[i + 12:i + 20])
    cd = get(url, cd_off, cd_off + cd_size - 1)
    p = 0
    found = {}
    while p < len(cd) and cd[p:p + 4] == b"PK\x01\x02":
        method, = struct.unpack("<H", cd[p + 10:p + 12])
        csize, usize = struct.unpack("<II", cd[p + 20:p + 28])
        nlen, elen, clen = struct.unpack("<HHH", cd[p + 28:p + 34])
        loff, = struct.unpack("<I", cd[p + 42:p + 46])
        name = cd[p + 46:p + 46 + nlen].decode()
        base = name.split("/")[-1]
        if base in WANT:
            found[base] = (method, csize, usize, loff)
        p += 46 + nlen + elen + clen
    for w in WANT:
        if w not in found: sys.exit(f"テンプレートの中に {w} がない")
        method, csize, usize, loff = found[w]
        hdr = get(url, loff, loff + 29)
        nlen, elen = struct.unpack("<HH", hdr[26:30])
        start = loff + 30 + nlen + elen
        data = get(url, start, start + csize - 1)
        if method == 8: data = zlib.decompress(data, -15)
        elif method != 0: sys.exit(f"{w}: 知らない圧縮 {method}")
        if len(data) != usize: sys.exit(f"{w}: 大きさがちがう")
        with open(os.path.join(dest, w), "wb") as f: f.write(data)
        print(f"[ok] {w} {usize/1e6:.1f}MB")
    print("置き場所:", dest)


if __name__ == "__main__":
    main()
