#!/usr/bin/env python3
"""「Loading 画面で、閉じずに更新」の通しの試し(Linux の書き出しで本当に起動して確かめる。クラウド用)。
合格の線を先に決めて OK / NG を出す(docs/work_method.md の 6)。約 3 分。
  python3 tools/fetch_templates.py --linux   # はじめの 1 回
  python3 tools/test_hot_update.py           # 終わりに「NG 0」なら合格。記録は /tmp/hot/result.txt
A 入口の zip から閉じずにタイトルまで/B 本体の字を変えた差分/B2 新しい class_name/C つながらない/D こわれた版/E 入口(設定)が変わると起動し直し。
C# を使うゲーム(game/*.csproj がある)だけ:F C# を直した版は起動し直し/G そのあとの GDScript だけの直しは、また閉じずに(このときは OK 20)。
試しのあいだ game/ のファイルを少し書きかえる(終わりに git checkout で元にもどす)。commit していない変更があるときは動かさない。
"""
import json, os, shutil, signal, subprocess, sys, time, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT + "/tools"); import opening_config
_CFG = opening_config.load()
LOGO_EXTRA = max(0.0, float(_CFG["LOGO_SAFETY"]) - 7.5)     # 待ち時間はロゴ 6 秒(LOGO_SAFETY 7.5)のときの数字。ロゴが長いぶんだけ、起動 1 回ごとに足す
NAME = _CFG["APP_NAME"]; BIN = NAME + ".x86_64"; PCK = NAME + ".pck"     # 名前は game/boot/opening_config.gd から
W = "/tmp/hot"; SITE = W + "/site"; PLAY = W + "/play"; PORT = 8765
URL = f"--update-url=http://127.0.0.1:{PORT}/dl/"
res = []

def check(name, ok, detail=""):
    res.append(ok); line = f"{'[OK]' if ok else '[NG]'} {name}:{detail}"
    print(line, flush=True); open(W + "/result.txt", "a", encoding="utf-8").write(line + "\n")

def git(*a): return subprocess.run(["git", "-C", ROOT, *a], capture_output=True, text=True)

def release(*notes, extra=()):
    r = subprocess.run([sys.executable, ROOT + "/tools/release.py", "--local", "--platform", "linux", "--site", SITE, "--notes", *notes, *extra],
                       capture_output=True, text=True)
    out = r.stdout + r.stderr
    print("  " + "\n  ".join(l for l in out.splitlines() if l.startswith("[")), flush=True)
    return out

def manifest(): return json.load(open(SITE + "/dl/linux/manifest.json", encoding="utf-8"))

def log(play=PLAY):
    p = play + "/_update/log.txt"
    return open(p, encoding="utf-8").read() if os.path.exists(p) else ""

def run(secs, *args, play=PLAY, logos=1):
    """起動して secs 秒待ち、ゲームを全部止める。その間に増えた記録を返す"""
    before = len(log(play))
    # sh に起動させてすぐ手を放す(python の子のままだと、終わったゲームが「まだいる」ように見えて、入れかえのスクリプトが待ち続ける)
    cmd = " ".join(["./" + BIN, "--rendering-driver", "opengl3", "--", URL, *args])
    subprocess.run(["sh", "-c", f"DISPLAY=:97 setsid {cmd} >>{W}/game_out.txt 2>&1 &"], cwd=play)
    time.sleep(secs + LOGO_EXTRA * logos)
    subprocess.run(["pkill", "-f", BIN]); time.sleep(1.0)
    return log(play)[before:]

def pids(t): return sorted(set(w for l in t.splitlines() for w in l.split() if w.startswith("pid=")))

def edit(rel, old, new):
    p = os.path.join(ROOT, rel); s = open(p, encoding="utf-8").read()
    assert old in s, (rel, old)
    open(p, "w", encoding="utf-8").write(s.replace(old, new, 1))

def report(play=PLAY):
    out = W + "/report.json"
    if os.path.exists(out): os.remove(out)
    subprocess.run([play + "/" + BIN, "--headless", "--", URL, "--report-build=" + out], cwd=play,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60)
    return json.load(open(out, encoding="utf-8")) if os.path.exists(out) else {}

def want():
    sys.path.insert(0, ROOT + "/tools"); import release as R
    return {k: v for k, v in R.pck_files(ROOT + "/build/rel/linux/full/" + PCK).items() if k.startswith("scripts/") and k.endswith(".gdc")}

def same_code(): 
    g = report().get("files", {}); w = want()
    bad = [k for k in w if g.get(k) != w[k]]
    return not bad, f"{len(w) - len(bad)}/{len(w)} 個が今のコード"

def main():
    if git("status", "--porcelain", "--", "game").stdout.strip(): sys.exit("game/ に commit していない変更がある。先に commit する")
    subprocess.run(["pkill", "-f", BIN]); subprocess.run(["pkill", "-f", f"http.server {PORT}"])
    shutil.rmtree(W, ignore_errors=True); os.makedirs(PLAY)
    srv = subprocess.Popen([sys.executable, "-m", "http.server", str(PORT)], cwd=W, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    os.makedirs(SITE, exist_ok=True)
    srv.kill(); srv = subprocess.Popen([sys.executable, "-m", "http.server", str(PORT)], cwd=SITE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.run(["pkill", "-f", "Xvfb :97"]); time.sleep(0.3)
    for q in ("/tmp/.X97-lock", "/tmp/.X11-unix/X97"):
        if os.path.exists(q): os.remove(q)
    xv = subprocess.Popen(["Xvfb", ":97", "-screen", "0", "1280x720x24"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1.0)
    try:
        # A. 入口の zip だけの状態から:Loading の中で本体をとって、閉じずにタイトルまで
        release("試し A")
        zipfile.ZipFile(SITE + f"/dl/linux/{NAME}_linux.zip").extractall(PLAY); os.chmod(PLAY + "/" + BIN, 0o755)
        check("A 入口の zip は小さい(本体が入っていない)", os.path.getsize(PLAY + "/" + PCK) < 20e6, f"{os.path.getsize(PLAY + '/' + PCK) / 1e6:.1f}MB")
        t = run(20); v1 = manifest()["version"]
        check("A 閉じずに本体をとって入れた", f"閉じずに入れかえた → Ver {v1}" in t and "起動し直す" not in t, t.strip().splitlines()[-1] if t.strip() else "記録なし")
        check("A 起動は 1 回だけ(プロセス 1 つ)", len(pids(t)) == 1, " ".join(pids(t)))
        check("A タイトルまで来た", "タイトルまで来た" in t and "本体を読んだ" in t)
        # B. 本体の字を 1 つ変える:差分だけとって、閉じずに入れかわる
        edit("game/scripts/i18n.gd", '"The game starts here"', '"The game starts here B"')
        out = release("試し B"); m = manifest(); v2 = m["version"]
        patch = next((f for f in m["files"] if f["path"] == "_update/patch.pck"), None)
        check("B 配る道具が「閉じずに更新」と言う(入口と土台はそのまま)", "閉じずに更新" in out and "土台 そのまま" in out and patch is not None, f"差分 {patch['size'] / 1e3:.0f}KB" if patch else out[-200:])
        t = run(19)   # ロゴ 7 秒(飛ばせない)+ Loading(ゆっくり出る・4.6 秒は見せる)+ タイトル
        check("B 差分だけとって閉じずに入れかえた", f"閉じずに入れかえた → Ver {v2}(_update/patch.pck)" in t and len(pids(t)) == 1, " / ".join(l.split(" ", 2)[-1] for l in t.strip().splitlines()))
        check("B タイトルまで来た", "タイトルまで来た" in t)
        ok, d = same_code(); check("B 動いているコードが今の版", ok, d)
        # B2. 新しい class_name を足す(差分で登録されるか)
        open(ROOT + "/game/scripts/zz_probe.gd", "w").write('class_name ZzProbe\nstatic func v() -> String: return "probe"\n')
        edit("game/scripts/title.gd", "\tKeys.ensure()\n", "\tKeys.ensure()\n\tprint(ZzProbe.v())\n")
        subprocess.run(["godot", "--headless", "--path", ROOT + "/game", "--import"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        out = release("試し B2"); v3 = manifest()["version"]
        t = run(19)
        check("B2 新しい class_name を足した版も、閉じずに入ってタイトルまで", f"閉じずに入れかえた → Ver {v3}" in t and "タイトルまで来た" in t and len(pids(t)) == 1,
              ("土台 新しく" if "土台 新しく" in out else "差分") + " / " + (t.strip().splitlines()[-1].split(" ", 2)[-1] if t.strip() else "記録なし"))
        ok, d = same_code(); check("B2 動いているコードが今の版", ok, d)
        # C. つながらない:今の版で始まる
        srv.kill(); time.sleep(0.5)
        t = run(12)
        check("C つながらないときは今の版でタイトルまで", "更新できなかった" in t and "本体を読んだ" in t and "入れかえた" not in t, "")
        srv = subprocess.Popen([sys.executable, "-m", "http.server", str(PORT)], cwd=SITE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(0.5)
        # D. こわれた本体:ひとつ前の版にもどり、同じ版を取り直さない
        edit("game/scripts/title.gd", "\tKeys.ensure()\n", "\tKeys.ensure()\n\tthis is broken(\n")
        release("試し D こわれた版"); vbad = manifest()["version"]
        t = run(19)   # ロゴ 7 秒(飛ばせない)+ Loading(ゆっくり出る・4.6 秒は見せる)+ タイトル
        check("D こわれた版は、Loading で気づいて止まる(まっ黒にならない)", f"閉じずに入れかえた → Ver {vbad}" in t and "本体を始められなかった" in t, "")
        t = run(12)
        check("D 次の起動で、ひとつ前の版にもどる", f"ひとつ前の版にもどす(始められなかった版 {vbad})" in t and "本体を読んだ" in t, " / ".join(l.split(" ", 2)[-1] for l in t.strip().splitlines()[-4:]))
        t = run(12)
        check("D もどしたあとは、こわれた版を取り直さずに始まる", "入れかえた" not in t and "本体を読んだ" in t and
              json.load(open(PLAY + "/_update/version.json"))["version"] == v3, t.strip().splitlines()[-1].split(" ", 2)[-1] if t.strip() else "記録なし")
        git("checkout", "--", "game/scripts/title.gd")
        edit("game/scripts/title.gd", "\tKeys.ensure()\n", "\tKeys.ensure()\n\tprint(ZzProbe.v())\n")
        release("試し D 直した版"); vfix = manifest()["version"]
        t = run(19)   # ロゴ 7 秒(飛ばせない)+ Loading(ゆっくり出る・4.6 秒は見せる)+ タイトル
        check("D 直した次の版は、また閉じずに入る", f"閉じずに入れかえた → Ver {vfix}" in t and "タイトルまで来た" in t, "")
        # E. 入口が変わる(オープニングの設定の字を 1 つ変える):このときだけ起動し直す
        edit("game/boot/opening_config.gd", '"Checking for updates"', '"Checking for updates."')
        out = release("試し E 入口"); ve = manifest()["version"]
        t = run(34, logos=2)   # 起動し直すのでロゴと Loading が 2 回
        check("E 入口が変わった版は、起動し直して入る", "起動し直しの更新" in out and f"入口が変わったので起動し直す → Ver {ve}" in t and len(pids(t)) == 2 and "タイトルまで来た" in t,
              " / ".join(l.split(" ", 2)[-1] for l in t.strip().splitlines()[-3:]))
        ok, d = same_code(); check("E 動いているコードが今の版", ok, d)
        if opening_config.is_mono():
            # F. C# を 1 つ足す(.NET の部品が変わる):起動のときに読まれる物なので、起動し直しで入る
            open(ROOT + "/game/zz_cs_probe.cs", "w").write('public static class ZzCsProbe { public static string V() => "probe"; }\n')
            out = release("試し F C#"); vf = manifest()["version"]
            t = run(34, logos=2)
            check("F C# を直した版は、起動し直して入る", "起動し直しの更新" in out and f"入口が変わったので起動し直す → Ver {vf}" in t and ".dll" in t and len(pids(t)) == 2 and "タイトルまで来た" in t,
                  " / ".join(l.split(" ", 2)[-1][:90] for l in t.strip().splitlines()[-3:]))
            # G. そのあと GDScript だけを直す:C# の部品は前と同じなので、また閉じずに入る
            edit("game/scripts/i18n.gd", '"The game starts here B"', '"The game starts here G"')
            out = release("試し G"); vg = manifest()["version"]
            t = run(19)
            check("G C# の版のあと、GDScript だけの直しは閉じずに入る", "閉じずに更新" in out and f"閉じずに入れかえた → Ver {vg}(_update/patch.pck)" in t and len(pids(t)) == 1 and "タイトルまで来た" in t,
                  " / ".join(l.split(" ", 2)[-1][:90] for l in t.strip().splitlines()[-2:]))
            ok, d = same_code(); check("G 動いているコードが今の版", ok, d)
    finally:
        srv.kill(); subprocess.run(["pkill", "-f", BIN]); xv.kill()
        git("checkout", "--", "game"); p = ROOT + "/game/scripts/zz_probe.gd"; p2 = ROOT + "/game/zz_cs_probe.cs"
        for q in (p, p + ".uid", p2, p2 + ".uid"):
            if os.path.exists(q): os.remove(q)
    print(f"OK {sum(res)}・NG {len(res) - sum(res)}")
    open(W + "/result.txt", "a").write(f"OK {sum(res)}・NG {len(res) - sum(res)}\n")

if __name__ == "__main__":
    main()
