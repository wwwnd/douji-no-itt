#!/usr/bin/env python3
"""game/boot/opening_config.gd(オープニングの設定)を、Godot の設定ファイルに写す。設定を書きかえたら動かす。
  python3 tools/apply_config.py           # 写す
  python3 tools/apply_config.py --check   # 写さずに、合っているか・ファイルがあるかだけ見る(OK / NG)
写す所:
  game/project.godot      … アプリの名前・説明・アイコン・起動の画面の色(ロゴの動画の最初の色と同じにする)
  game/export_presets.cfg … 書き出しの名前(exe)と、入口に入れるファイルの一覧(「… Entrance」の export_files)
入口に入れる物 = logo.tscn・loading.tscn・boot/ の全部の .gd と .gdshader・背景の絵(BG_MODE = "world" なら 3D の世界の GLB も)・環境音・ロゴの動画と音・アイコン・
  入口が使うフォント(大きな英字・英語・日本語)。boot/ にファイルを足したら、この道具を動かせば一覧に入る。
"""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from opening_config import ROOT, load, res

GAME = os.path.join(ROOT, "game")
PROJECT = os.path.join(GAME, "project.godot")
PRESETS = os.path.join(GAME, "export_presets.cfg")


def world_models():
    """BG_MODE = "world" のとき:3D の世界(boot/title_world*.gd)が名前で使う HAKO の GLB(assets/3d/<キー>.glb)"""
    src = "".join(open(os.path.join(GAME, "boot", n), encoding="utf-8").read()
                  for n in ("title_world_config.gd", "title_world.gd") if os.path.exists(os.path.join(GAME, "boot", n)))
    d = os.path.join(GAME, "assets", "3d")
    keys = sorted(n[:-4] for n in os.listdir(d) if n.endswith(".glb")) if os.path.isdir(d) else []
    return ["res://assets/3d/" + k + ".glb" for k in keys if f'"{k}"' in src]


def entrance_files(c):
    f = ["res://logo.tscn", "res://loading.tscn"]
    f += ["res://boot/" + n for n in sorted(os.listdir(os.path.join(GAME, "boot"))) if n.endswith((".gd", ".gdshader"))]
    f += [c["AMBIENCE"]] + [c["BG_DIR"] + n for n in c["BG_FILES"]]
    f += [c["FONT_DISPLAY"], c["FONT_EN"], c["FONT_JA"], c["LOGO_VIDEO"], c["LOGO_SOUND"], c["ICON"]]
    if c.get("BG_MODE") == "world": f += world_models()
    out = []
    for x in f:
        if x not in out: out.append(x)
    return out


def project_text(c, old):
    r, g, b = c["LOGO_BG"][:3]
    want = {"config/name": f'"{c["APP_NAME"]}"', "config/description": f'"{c["APP_DESCRIPTION"]}"',
            "config/icon": f'"{c["ICON"]}"', "config/windows_native_icon": f'"{c["ICON_ICO"]}"',
            "boot_splash/bg_color": f"Color({r:g}, {g:g}, {b:g}, 1)"}
    s = old
    for k, v in want.items():
        s, n = re.subn(rf"^{re.escape(k)}=.*$", lambda m: f"{k}={v}", s, flags=re.M)
        if n != 1: sys.exit(f"project.godot に {k} の行がない")
    return s


def presets_text(c):
    name = c["APP_NAME"]
    files = ", ".join(f'"{x}"' for x in entrance_files(c))
    win_opts = f'''custom_template/debug=""
custom_template/release=""
binary_format/embed_pck=false
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
application/modify_resources=true
application/icon="{c["ICON_ICO"]}"
application/product_name="{name}"
application/file_description="{name}"
'''
    lin_opts = '''binary_format/embed_pck=false
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
'''
    def preset(i, pname, platform, path, entrance, opts):
        filt = f'export_filter="resources"\nexport_files=PackedStringArray({files})\n' if entrance else 'export_filter="all_resources"\n'
        return (f'[preset.{i}]\n\nname="{pname}"\nplatform="{platform}"\nrunnable={"true" if i == 0 else "false"}\ndedicated_server=false\n'
                f'custom_features=""\n{filt}include_filter=""\nexclude_filter=""\nexport_path="{path}"\n\n[preset.{i}.options]\n\n{opts}')
    out = "\n".join([
        preset(0, "Windows", "Windows Desktop", f"../build/windows/{name}.exe", False, win_opts),
        preset(1, "Linux", "Linux", f"../build/linux/{name}.x86_64", False, lin_opts),
        preset(2, "Windows Entrance", "Windows Desktop", "", True, lin_opts),
        preset(3, "Linux Entrance", "Linux", "", True, lin_opts)])
    # ゲームごとの足し(あれば):tools/apply_extra.py の extra_presets(c) → 終わりに足すプリセット(ブラウザ版など)
    if os.path.exists(os.path.join(ROOT, "tools", "apply_extra.py")):
        import apply_extra
        if hasattr(apply_extra, "extra_presets"): out += apply_extra.extra_presets(c)
    return out


def main():
    check = "--check" in sys.argv
    c = load(); bad = []
    if not re.fullmatch(r"[A-Za-z0-9_]+", c["APP_NAME"]): bad.append("APP_NAME は英字・数字・_ だけ(exe の名前になる)")
    if not c["UPDATE_URL"].endswith("/dl/"): bad.append("UPDATE_URL の終わりは /dl/")
    for x in entrance_files(c) + [c["FONT_JA_HEAD"], c["ICON_ICO"]]:
        if not os.path.exists(res(x)): bad.append("ファイルがない: " + x)
    proj = project_text(c, open(PROJECT, encoding="utf-8").read()); pres = presets_text(c)
    if check:
        if open(PROJECT, encoding="utf-8").read() != proj: bad.append("project.godot が設定と合っていない(python3 tools/apply_config.py を動かす)")
        if not os.path.exists(PRESETS) or open(PRESETS, encoding="utf-8").read() != pres: bad.append("export_presets.cfg が設定と合っていない(python3 tools/apply_config.py を動かす)")
    for b in bad: print("[NG]", b)
    if bad: sys.exit(1)
    if not check:
        open(PROJECT, "w", encoding="utf-8").write(proj); open(PRESETS, "w", encoding="utf-8").write(pres)
    # ゲームごとの足し(あれば):tools/apply_extra.py の apply(c, check) → だめな所の一覧。設定をほかのファイル(サーバーの設定など)にも写すときに使う
    if os.path.exists(os.path.join(ROOT, "tools", "apply_extra.py")):
        import apply_extra
        bad = apply_extra.apply(c, check)
        for b in bad: print("[NG]", b)
        if bad: sys.exit(1)
    print(f"[OK] {c['APP_NAME']}:設定{'は合っている' if check else 'を写した'}(入口のファイル {len(entrance_files(c))} 個)")


if __name__ == "__main__":
    main()
