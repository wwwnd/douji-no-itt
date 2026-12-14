#!/usr/bin/env python3
"""game/boot/opening_config.gd(オープニングの設定)を、Python の道具から読む。
読める形:  const 名前 := "字" / 数字 / true・false / Color(r, g, b[, a]) / ["字", "字"]   (1 行に 1 つ)
使い方:  from opening_config import load;  c = load();  c["APP_NAME"]
        python3 tools/opening_config.py        # 読めた中身を一覧で出す
"""
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATH = os.path.join(ROOT, "game", "boot", "opening_config.gd")


def is_mono():
    """ゲームに C#(.csproj)があるか。あれば Godot の C# 版(.NET)と、その書き出しテンプレートを使う"""
    g = os.path.join(ROOT, "game")
    return any(n.endswith(".csproj") for n in os.listdir(g))


def template_dir(version="4.7.2"):
    return os.path.expanduser(f"~/.local/share/godot/export_templates/{version}.stable" + (".mono" if is_mono() else ""))


def _value(src):
    src = src.strip()
    if src.startswith('"'):
        m = re.match(r'"((?:[^"\\]|\\.)*)"', src)
        return m.group(1).replace('\\n', '\n').replace('\\"', '"')
    if src.startswith("["):
        return re.findall(r'"((?:[^"\\]|\\.)*)"', src[:src.index("]")])
    m = re.match(r"Color\(([^)]*)\)", src)
    if m:
        v = [float(x) for x in m.group(1).split(",")]
        return tuple(v + [1.0] * (4 - len(v)))
    tok = re.split(r"\s+#", src)[0].strip()
    if tok in ("true", "false"): return tok == "true"
    try: return int(tok)
    except ValueError: return float(tok)


def load(path=PATH):
    out = {}
    for line in open(path, encoding="utf-8"):
        m = re.match(r"const (\w+) := (.+)$", line.rstrip("\n"))
        if not m or m.group(2).strip().startswith("{"): continue     # TEXT(何行もある表)は道具では使わない
        try: out[m.group(1)] = _value(m.group(2))
        except Exception as e: sys.exit(f"opening_config.gd の {m.group(1)} を読めない({e})。「const 名前 := 値」の形にする")
    return out


def res(path):
    """res://… → 手もとのファイルの場所"""
    return os.path.join(ROOT, "game", path.removeprefix("res://"))


def color_hex(c):
    return "#%02X%02X%02X" % tuple(round(max(0.0, min(1.0, x)) * 255) for x in c[:3])


if __name__ == "__main__":
    for k, v in load().items(): print(f"{k} = {v!r}")
