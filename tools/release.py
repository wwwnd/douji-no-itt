#!/usr/bin/env python3
"""自動アップデートで配る版を作って、配る先のリポジトリの site ブランチ(GitHub Pages)に置く。
名前(exe・pck・zip)と配る先は game/boot/opening_config.gd(APP_NAME・RELEASE_REPO・UPDATE_URL)から読む。<名前> = APP_NAME。
はじめに tools/apply_config.py --check で、Godot の設定ファイルが設定と合っているかを見る(合っていなければ止まる)。

置き場所(site ブランチ = Pages の中身。毎回まっさらな 1 コミットで上書きする):
  index.html                     … ダウンロードだけのページ(tools/release_site.html から作る)
  dl/<platform>/manifest.json    … 版・更新の内容・ファイルの一覧(ゲームの updater.gd が起動のたびに見る)
  dl/<platform>/<名前>.zip       … 入口の zip(exe + 小さな入口の pck。中にフォルダは作らない)。ページのボタンの行き先
  dl/f/<sha の頭 24 文字>.<番号> … ファイルの中身(45MB ごとに分けて置く。同じ中身は 1 回だけ。Pages は 1 ファイル 100MB まで)

配るファイル(ゲームを閉じずに Loading 画面の中で更新する形):
  ・入口:<名前>.exe(Linux は <名前>.x86_64)+ <名前>.pck(ロゴ・Loading・更新の係・字だけの小さな pck。書き出しの「… Entrance」)
  ・C# を使うゲームだけ:data_<名前>_…/(.NET の部品。exe のとなり)。起動のときに読まれるので入口と同じあつかい = **C# を直した版は起動し直し**。
    GDScript だけの直しは、今までどおり閉じずに入れかわる(2026-12-05・C# 版で通しの試し OK)。
  ・本体:_update/base.pck(土台。全部入りの書き出し)+ _update/patch.pck(土台からの差分。Godot の --export-patch)
  ゲームのフォルダで見えるのは exe と pck だけ。本体・版の記録・ひとつ前の版は隠しフォルダ _update の中。
  本体だけが変わった版は、Loading 画面の中で閉じずに入れかわる。入口(game/boot/・project.godot・入口に入れた字や絵・Godot の版)が
  変わった版だけ、起動し直しになる(入口の pck の中身が前と同じなら、前の物をそのまま使う)。
  ふだんは土台をそのままにして patch.pck だけ変わる。次のときは、その版を新しい土台にする(本体を全部とり直し。それでも閉じない):
  ・差分が --rebase-mb より大きい/--rebase
  ・配る前の点検(下)で、入口+土台+差分を起動した中身が今のコードと合わなかった
配る前の点検:Linux の書き出しテンプレートで、土台+差分を本当に起動して(--report-build)、動いている .gdc の指紋が
  今の書き出しと同じか確かめる。Windows の pck も Linux で読める。テンプレートが無いときは python3 tools/fetch_templates.py --linux。
  ・差分が --rebase-mb より大きい/--rebase

使い方(クラウドで。作業の終わりに):
  python3 tools/release.py --site ../releases-site --notes "変わったこと 1" "変わったこと 2" --push
  --push を付けないと手もとに作るだけ。--platform linux は通しの試し用。
  --site-only:ページだけ置き直す。--local:置き場所に push せず、手もとの試し(python3 -m http.server)用に作る。
"""
import argparse, datetime, hashlib, html, json, os, shutil, subprocess, sys, zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_config

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
CFG = opening_config.load()
NAME = CFG["APP_NAME"]          # exe・pck・zip の名前
PCK = NAME + ".pck"             # 入口の pck(exe と同じ名前。Godot が起動のときに読む)
PART = 45 * 1000 * 1000
EXE = {"windows": NAME + ".exe", "linux": NAME + ".x86_64"}
PRESET = {"windows": "Windows", "linux": "Linux"}
BOOT_PRESET = {"windows": "Windows Entrance", "linux": "Linux Entrance"}
BASE_REL, PATCH_REL = "_update/base.pck", "_update/patch.pck"
REPO = CFG["RELEASE_REPO"]


def sh(cmd, **kw):
    print("$", " ".join(cmd), flush=True)
    return subprocess.run(cmd, check=True, **kw)


def git(*a):
    return subprocess.run(["git", "-C", ROOT, *a], capture_output=True, text=True)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def ensure_site(site, local):
    if local:
        os.makedirs(site, exist_ok=True); return
    if os.path.isdir(os.path.join(site, ".git")):
        if subprocess.run(["git", "-C", site, "fetch", "--depth", "1", "origin", "+site:refs/remotes/origin/site"]).returncode == 0:
            sh(["git", "-C", site, "checkout", "-q", "-B", "site", "origin/site"])
            sh(["git", "-C", site, "reset", "-q", "--hard", "origin/site"])
        elif subprocess.run(["git", "-C", site, "rev-parse", "--abbrev-ref", "HEAD"], capture_output=True, text=True).stdout.strip() != "site":
            sh(["git", "-C", site, "checkout", "-q", "--orphan", "site"])   # まだ site ブランチが無い(空のリポジトリを clone した直後)
        return
    if subprocess.run(["git", "clone", "--depth", "1", "-b", "site", REPO, site]).returncode != 0:   # いちばん最初(site ブランチが無い)
        if os.path.isdir(site): shutil.rmtree(site)
        sh(["git", "clone", "--depth", "1", REPO, site])
        sh(["git", "-C", site, "checkout", "-q", "--orphan", "site"])
        subprocess.run(["git", "-C", site, "rm", "-rq", "--cached", "."])
        for n in os.listdir(site):
            if n != ".git":
                p = os.path.join(site, n)
                shutil.rmtree(p) if os.path.isdir(p) else os.remove(p)


def load_manifest(site, plat):
    p = os.path.join(site, "dl", plat, "manifest.json")
    return json.load(open(p, encoding="utf-8")) if os.path.exists(p) else None


def store(site, path):
    """中身を dl/f/ に分けて置き、{sha256, size, parts} を返す(同じ中身がもうあれば置かない)"""
    s = sha256(path); size = os.path.getsize(path)
    parts = [f"f/{s[:24]}.{i}" for i in range(max(1, (size + PART - 1) // PART))]
    if not all(os.path.exists(os.path.join(site, "dl", p)) for p in parts):
        os.makedirs(os.path.join(site, "dl", "f"), exist_ok=True)
        with open(path, "rb") as f:
            for p in parts:
                with open(os.path.join(site, "dl", p), "wb") as o:
                    o.write(f.read(PART))
    return {"sha256": s, "size": size, "parts": parts}


def assemble(site, entry, dst):
    with open(dst, "wb") as o:
        for part in entry["parts"]:
            with open(os.path.join(site, "dl", part), "rb") as f:
                shutil.copyfileobj(f, o)
    if sha256(dst) != entry["sha256"]:
        sys.exit("土台の pck を組み立てたら sha256 が合わない: " + dst)


def need_rebase(base_code):
    """差分を作れない理由があるか(なければ "")。
    2026-12-03 夜:project.godot・class_name の一覧が変わっても、土台を新しくしなくてよくなった
    (設定は入口の pck が持つ/動いている途中で読んだ差分の新しい class_name は登録される。tools/test_hot_update.py の B2 で確かめた)。
    合っているかは、配る前の点検(verify)で本当に起動して確かめる。"""
    return "" if base_code else "土台の記録がない"


def pck_files(path):
    """pck の中のファイル → 中身の sha256(Godot 4 の pck 形式 2〜4)"""
    import struct
    d = open(path, "rb").read()
    if d[:4] != b"GDPC": sys.exit("pck ではない: " + path)
    fmt = struct.unpack_from("<I", d, 4)[0]
    off = 24
    base = struct.unpack_from("<Q", d, off)[0]; off += 8
    if fmt >= 3: off = struct.unpack_from("<Q", d, off)[0]
    else: off += 64
    n = struct.unpack_from("<I", d, off)[0]; off += 4
    out = {}
    for _ in range(n):
        l = struct.unpack_from("<I", d, off)[0]; off += 4
        name = d[off:off + l].rstrip(b"\0").decode(); off += l
        fo, sz = struct.unpack_from("<QQ", d, off); off += 16 + 16 + 4
        out[name.removeprefix("res://")] = hashlib.sha256(d[base + fo:base + fo + sz]).hexdigest()
    return out


TEMPLATE = os.path.join(opening_config.template_dir(), "linux_release.x86_64")   # C# 版は 4.7.2.stable.mono


def verify(work, entrance, base, patch, full_pck):
    """入口+土台(+差分)を本当に起動して、動いているコードが今の書き出しと同じか。(合っているか, 説明)"""
    if not os.path.exists(TEMPLATE):
        sys.exit("点検に Linux のテンプレートが要る:python3 tools/fetch_templates.py --linux")
    want = {k: v for k, v in pck_files(full_pck).items() if k.startswith("scripts/") and k.endswith(".gdc")}
    t = os.path.join(work, "verify")
    if os.path.isdir(t): shutil.rmtree(t)
    os.makedirs(os.path.join(t, "_update"))
    shutil.copy(TEMPLATE, os.path.join(t, EXE["linux"])); os.chmod(os.path.join(t, EXE["linux"]), 0o755)
    shutil.copy(entrance, os.path.join(t, PCK))
    shutil.copy(base, os.path.join(t, BASE_REL))
    listed = {BASE_REL: sha256(base)}
    if patch and os.path.exists(patch):
        shutil.copy(patch, os.path.join(t, PATCH_REL)); listed[PATCH_REL] = sha256(patch)
    json.dump({"version": "verify", "files": listed}, open(os.path.join(t, "_update", "installed.json"), "w"))
    out = os.path.join(t, "report.json")
    try:
        subprocess.run([os.path.join(t, EXE["linux"]), "--headless", "--",
                        "--update-url=http://127.0.0.1:9/dl/", "--report-build=" + out],
                       cwd=t, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60)
    except subprocess.TimeoutExpired:
        pass
    if not os.path.exists(out): return False, "起動しても指紋が出ない(入口の係が動いていない)"
    got = json.load(open(out, encoding="utf-8")).get("files", {})
    bad = sorted(k for k in want if got.get(k) != want[k])
    if bad: return False, "今のコードと違う: " + ", ".join(bad[:6])
    return True, f"{len(want)} 個のスクリプトが今のコードと同じ"


def next_version(prev):
    if not prev: return "0.1.1"
    a = prev["version"].split("."); a[-1] = str(int(a[-1]) + 1)
    return ".".join(a)


def cleanup(site):
    used = set()
    for p in ("windows", "linux"):
        m = load_manifest(site, p)
        if m:
            for f in m["files"]: used.update(f["parts"])
    fdir = os.path.join(site, "dl", "f")
    if os.path.isdir(fdir):
        for n in os.listdir(fdir):
            if f"f/{n}" not in used: os.remove(os.path.join(fdir, n))


def build_page(site):
    """ダウンロードだけのページ(版・日付・更新の内容・ボタン)"""
    m = load_manifest(site, "windows")
    t = open(os.path.join(ROOT, "tools", "release_site.html"), encoding="utf-8").read()
    if m:
        notes = "".join(f"<li>{html.escape(n)}</li>" for n in m.get("notes", []))
        size = m.get("setup", {}).get("size", 0)
        t = (t.replace("{{VERSION}}", html.escape(m["version"])).replace("{{DATE}}", html.escape(m["date"]))
             .replace("{{NOTES}}", notes).replace("{{ZIP}}", html.escape(m.get("setup", {}).get("file", "")))
             .replace("{{ZIPMB}}", f"{size / 1e6:.0f}"))
    else:
        t = t.replace("{{VERSION}}", "-").replace("{{DATE}}", "-").replace("{{NOTES}}", "").replace("{{ZIP}}", "#").replace("{{ZIPMB}}", "-")
    t = (t.replace("{{NAME}}", html.escape(NAME)).replace("{{SITE_TITLE}}", html.escape(CFG["SITE_TITLE"]))
         .replace("{{SITE_NOTE}}", html.escape(CFG["SITE_NOTE"])))
    open(os.path.join(site, "index.html"), "w", encoding="utf-8").write(t)
    open(os.path.join(site, ".nojekyll"), "w").close()


def push(site, msg):
    sh(["git", "-C", site, "add", "-A"])
    cfg = ["-c", f"user.name={NAME} release", "-c", "user.email=release@localhost"]
    sh(["git", "-C", site, *cfg, "commit", "-q", "-m", msg])
    # 置き場所の今の版の上に 1 コミット足して、ふつうに push する(上書きの push -f はクラウドで止められる。2026-12-03)
    # 中身(tree)は今の版だけ。古い中身は履歴に残るが、差分はふつう数 MB なので置き場所はゆっくりしか増えない
    tree = subprocess.run(["git", "-C", site, "rev-parse", "HEAD^{tree}"], capture_output=True, text=True).stdout.strip()
    sh(["git", "-C", site, "fetch", "-q", "--depth=1", "origin", "site"])
    parent = subprocess.run(["git", "-C", site, "rev-parse", "-q", "--verify", "origin/site"], capture_output=True, text=True).stdout.strip()
    commit = subprocess.run(["git", "-C", site, *cfg, "commit-tree", tree, *(["-p", parent] if parent else []), "-m", msg],
                            capture_output=True, text=True).stdout.strip()
    sh(["git", "-C", site, "reset", "-q", "--soft", commit])
    sh(["git", "-C", site, "-c", "push.negotiate=true", "push", "origin", "HEAD:site"])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--site", required=True)
    ap.add_argument("--platform", default="windows", choices=["windows", "linux"])
    ap.add_argument("--notes", nargs="*", default=None)
    ap.add_argument("--rebase", action="store_true")
    ap.add_argument("--rebase-mb", type=float, default=40)
    ap.add_argument("--setup", action="store_true", help="入口の zip を作り直す(無いとき・exe が変わったときは自動)")
    ap.add_argument("--force", action="store_true", help="中身が同じでも新しい版にする")
    ap.add_argument("--push", action="store_true")
    ap.add_argument("--local", action="store_true", help="git を使わない手もとの置き場所(試し用)")
    ap.add_argument("--site-only", action="store_true")
    a = ap.parse_args()
    site = os.path.abspath(a.site); plat = a.platform
    if subprocess.run([sys.executable, os.path.join(ROOT, "tools", "apply_config.py"), "--check"]).returncode != 0:
        sys.exit("設定(game/boot/opening_config.gd)と Godot の設定ファイルが合っていない。python3 tools/apply_config.py を動かしてから")
    ensure_site(site, a.local)
    if a.site_only:
        build_page(site)
        if a.push and not a.local: push(site, "ページだけ")
        return
    prev = load_manifest(site, plat)
    code = git("rev-parse", "--short", "HEAD").stdout.strip()

    # 1. 書き出し
    work = os.path.join(ROOT, "build", "rel", plat)
    full = os.path.join(work, "full")
    if os.path.isdir(full): shutil.rmtree(full)
    os.makedirs(full)
    sh(["godot", "--headless", "--path", GAME, "--export-release", PRESET[plat], os.path.join(full, EXE[plat])], stdout=subprocess.DEVNULL)
    exe, pck = os.path.join(full, EXE[plat]), os.path.join(full, PCK)
    if not (os.path.exists(exe) and os.path.exists(pck)): sys.exit("書き出しが足りない: " + full)
    # C#(.NET)の部品:exe のとなりの data_… フォルダ(C# を使わないゲームには無い)。入口と同じあつかい(変わったら起動し直し)
    dotnet = []
    for d in sorted(n for n in os.listdir(full) if n.startswith("data_") and os.path.isdir(os.path.join(full, n))):
        for r, _, fs in os.walk(os.path.join(full, d)):
            for n in sorted(fs):
                if n.endswith(".pdb"): continue      # 調べる用の印(配らない)
                q = os.path.join(r, n); dotnet.append((os.path.relpath(q, full).replace(os.sep, "/"), q))
    if opening_config.is_mono() and not dotnet: sys.exit("C# の部品(data_… フォルダ)が書き出されていない。game/ に .sln があるか・dotnet build が通るかを見る")

    # 2. 土台と差分
    # 入口(小さな pck)。中身が前の版と同じなら、前の物をそのまま使う(入口が変わると起動し直しになるので、むだに変えない)
    entrance = os.path.join(work, "entrance.pck")
    sh(["godot", "--headless", "--path", GAME, "--export-pack", BOOT_PRESET[plat], entrance], stdout=subprocess.DEVNULL)
    # 入口に game/boot/ のスクリプトが全部入っているか(preload で読む物も自動では入らない。入れ忘れると書き出した版だけ Loading が動かない)
    inside = pck_files(entrance)
    missing = [n for n in sorted(os.listdir(os.path.join(GAME, "boot"))) if n.endswith(".gd") and f"boot/{n}c" not in inside]
    if missing: sys.exit("入口の pck に入っていない: " + ", ".join(missing) + "(export_presets.cfg の「… Entrance」の export_files に足す)")
    old_ent = next((f for f in (prev or {}).get("files", []) if f["path"] == PCK and f["size"] < 40e6), None)
    if old_ent and old_ent["sha256"] != sha256(entrance):
        old = os.path.join(work, "entrance_prev.pck"); assemble(site, old_ent, old)
        if pck_files(old) == pck_files(entrance): shutil.copy(old, entrance); print("[entrance] 中身は前と同じ(前の物を使う)")
        else: print("[entrance] 入口が変わった → この版は起動し直しになる")
    base_entry = next((f for f in (prev or {}).get("files", []) if f["path"] == BASE_REL), None)
    patch = os.path.join(work, "patch.pck")
    if os.path.exists(patch): os.remove(patch)
    base, base_code = pck, code
    why = "--rebase" if a.rebase else ("土台がまだない(はじめての版・新しい置き方)" if not base_entry else need_rebase(prev.get("base_code")))
    if not why:
        base = os.path.join(work, "base.pck")
        if not (os.path.exists(base) and sha256(base) == base_entry["sha256"]):
            assemble(site, base_entry, base)
        r = subprocess.run(["godot", "--headless", "--path", GAME, "--export-patch", PRESET[plat], patch, "--patches", base],
                           capture_output=True, text=True)
        if "No files or changes to export" in r.stdout + r.stderr or (os.path.exists(patch) and os.path.getsize(patch) == 0):
            print("[patch] 土台から変わったファイルはない")
            if os.path.exists(patch): os.remove(patch)
        elif r.returncode != 0 or not os.path.exists(patch):
            print((r.stdout + r.stderr)[-2000:]); sys.exit("差分の書き出しに失敗")
        if os.path.exists(patch) and os.path.getsize(patch) > a.rebase_mb * 1e6:
            why = f"差分が {os.path.getsize(patch) / 1e6:.0f}MB"
            os.remove(patch)
        base_code = prev.get("base_code")
    if not why:
        ok, msg = verify(work, entrance, base, patch, pck)
        print(f"[verify] 土台+差分:{msg}")
        if not ok: why = "点検で合わなかった"
    if why:
        print(f"[rebase] この版を新しい土台にする({why})")
        base, base_code = pck, code
        if os.path.exists(patch): os.remove(patch)
        ok, msg = verify(work, entrance, base, None, pck)
        print(f"[verify] 新しい土台:{msg}")
        if not ok: sys.exit("新しい土台でも中身が合わない。配らない")

    # 3. ファイルの一覧
    files = []
    for rel, path in ((EXE[plat], exe), (PCK, entrance), (BASE_REL, base), (PATCH_REL, patch)):   # 見えるのは exe と入口の pck だけ(本体は隠しフォルダ)
        if os.path.exists(path):
            e = store(site, path); e["path"] = rel; files.append(e)
    for rel, path in dotnet:
        e = store(site, path); e["path"] = rel; files.append(e)
    dn_sha = hashlib.sha256("".join(f["path"] + f["sha256"] for f in files if f["path"].startswith("data_")).encode()).hexdigest() if dotnet else ""
    same = prev and sorted((f["path"], f["sha256"]) for f in prev["files"]) == sorted((f["path"], f["sha256"]) for f in files)
    if same and not a.force and not a.setup:
        print(f"[skip] 中身が前の版({prev['version']})と同じ。新しい版は作らない")
        return
    version = prev["version"] if same and not a.force else next_version(prev)
    man = {"version": version, "date": datetime.date.today().isoformat(),
           "time": datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0).isoformat(),
           "code": code, "base_code": base_code, "platform": plat,
           "notes": a.notes if a.notes is not None else ((prev or {}).get("notes") if same else None) or ["細かな修正"],
           "files": [{k: f[k] for k in ("path", "size", "sha256", "parts")} for f in files]}
    os.makedirs(os.path.join(site, "dl", plat), exist_ok=True)

    # 4. 入口の zip(exe + 小さな入口の pck)。起動すると updater がゲームの中身をとってくる
    zname = NAME + ".zip" if plat == "windows" else NAME + "_linux.zip"   # 「すべて展開」で <名前> フォルダ 1 つになる
    zpath = os.path.join(site, "dl", plat, zname)
    exe_sha, ent_sha = files[0]["sha256"], files[1]["sha256"]
    ps = (prev or {}).get("setup", {})
    if ps.get("exe") == exe_sha and ps.get("pck") == ent_sha and ps.get("dotnet", "") == dn_sha and os.path.exists(zpath) and not a.setup:
        man["setup"] = ps
    else:
        with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
            zi = zipfile.ZipInfo(EXE[plat], datetime.datetime.now().timetuple()[:6])   # 中にフォルダを作らない(二重のフォルダにしない)
            zi.external_attr = 0o755 << 16; zi.compress_type = zipfile.ZIP_DEFLATED
            with open(exe, "rb") as f: z.writestr(zi, f.read(), compresslevel=9)
            z.write(entrance, PCK)
            for rel, path in dotnet: z.write(path, rel)
        sz = os.path.getsize(zpath)
        if sz > 95e6: sys.exit(f"入口の zip が大きすぎる({sz / 1e6:.0f}MB。Pages は 100MB まで)")
        man["setup"] = {"file": f"dl/{plat}/{zname}", "size": sz, "exe": exe_sha, "pck": ent_sha, **({"dotnet": dn_sha} if dotnet else {})}
        print(f"[setup] 入口の zip {sz / 1e6:.0f}MB")
    json.dump(man, open(os.path.join(site, "dl", plat, "manifest.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    for n in os.listdir(os.path.join(site, "dl", plat)):   # 前の名前の zip など、いまの一覧にない物を消す
        if n not in ("manifest.json", zname): os.remove(os.path.join(site, "dl", plat, n))
    cleanup(site)
    build_page(site)
    total = sum(os.path.getsize(os.path.join(site, "dl", "f", n)) for n in os.listdir(os.path.join(site, "dl", "f")))
    hot = bool(prev) and all(f["sha256"] == next((x["sha256"] for x in prev["files"] if x["path"] == f["path"]), None) for f in files if not f["path"].startswith("_update/"))
    print(f"[ok] {plat} Ver {version}({'閉じずに更新' if hot else '起動し直しの更新'}・土台 {'新しく' if base == pck else 'そのまま'}・差分 "
          f"{os.path.getsize(patch) / 1e6 if os.path.exists(patch) else 0:.1f}MB)置き場所の大きさ {total / 1e6:.0f}MB")
    if a.push and not a.local:
        push(site, f"Ver {version}({plat}・{code})")


if __name__ == "__main__":
    main()
