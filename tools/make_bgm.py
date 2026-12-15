#!/usr/bin/env python3
"""Suno の WAV(48 kHz)を、ゲーム用の BGM にする。  python3 tools/make_bgm.py <WAV のフォルダ> [名前 ...]
くり返す曲:前後の無音を切る → 終わりのほうで「頭のほうと音の中身がいちばん似た所」を探す → そこで切って、もどり先の手前と重ねる。
  もどり先(秒)を出すので、game/scripts/bgm.gd の LOOP_FROM に書く。
勝ち・負け:無音を切るだけ。どれも -20 LUFS にそろえて Ogg(44.1 kHz・約 96 kbps)。元の WAV はリポジトリに入れない。要る物:numpy・ffmpeg。
"""
import os, re, subprocess, sys, tempfile, wave
import numpy as np

# 名前 → 元の WAV(作者の Suno のワークスペース「スマホゲーム用」。同じ名前が 2 曲ずつあるので、どちらかは docs/設計図/BGM.md の id で見分ける)
SONGS = {"title": "01 タイトル.wav", "explore": "02 探索.wav", "battle": "03 通常戦闘 (1).wav", "boss": "04 ボス.wav",
         "win": "05 勝利.wav", "lose": "06 負け.wav"}
JINGLE = {"win", "lose"}
LUFS = -20.0
CROSS = 0.6     # 重ねる秒
WIN = 4.0       # 似ているかを見る秒
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "assets", "bgm")


def read(p):
    with wave.open(p) as w:
        assert w.getsampwidth() == 2, "16 bit の WAV だけ"
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()).astype(np.float64) / 32768, w.getframerate()


def trim(x, sr):
    m = np.abs(x).max(axis=1); on = np.nonzero(m > 10 ** (-50 / 20))[0]
    return x[max(0, on[0] - int(0.01 * sr)):on[-1] + 1]


def features(x, sr, hop=0.05):
    """音の高さ(半音ごと)の強さ。時間のマス = hop 秒"""
    n = 8192; h = int(hop * sr); mono = np.pad(x.mean(axis=1), (n // 2, n))
    f = np.fft.rfftfreq(n, 1 / sr); ok = (f > 80) & (f < 4500)
    note = np.round(12 * np.log2(f[ok] / 440)).astype(int); note -= note.min()
    rows = []
    for i in range(0, len(x) - 1, h):
        s = np.abs(np.fft.rfft(mono[i:i + n] * np.hanning(n)))[ok]
        rows.append(np.bincount(note, s * s))
    F = np.log10(np.array(rows) + 1e-3)
    return F - F.mean(axis=0), np.sqrt(np.array([np.mean(x[i:i + h] ** 2) for i in range(0, len(x) - 1, h)]))


def find_loop(x, sr, hop=0.05):
    F, rms = features(x, sr, hop); w = int(WIN / hop); N = len(F)
    body = np.median(rms); last = N - 1
    while last > 0 and rms[max(0, last - int(1 / hop)):last + 1].mean() < body * 0.6: last -= 1     # 終わりの消えていく所は使わない
    best = (-9, 0, 0); step = 2
    for s in range(w // 2, int(N * 0.35), step):
        a = F[s - w // 2:s + w // 2].ravel(); na = np.linalg.norm(a)
        for e in range(max(int(N * 0.6), s + int(40 / hop)), last - w // 2, step):
            b = F[e - w // 2:e + w // 2].ravel()
            c = a @ b / (na * np.linalg.norm(b)) + 0.05 * e / N
            if c > best[0]: best = (c, s, e)
    c, s, e = best
    s0, e0 = int(s * hop * sr), int(e * hop * sr)
    L = int(0.5 * sr); m = x.mean(axis=1); r = int(0.12 * sr)             # 波の形まで細かく合わせる
    ref = m[s0 - L // 2:s0 + L // 2]; seg = m[e0 - L // 2 - r:e0 + L // 2 + r]
    k = int(np.argmax(np.correlate(seg, ref, "valid"))) - r
    return c, s0, e0 + k


def build(name, src, dst):
    x, sr = read(src); x = trim(x, sr); info = ""
    if name not in JINGLE:
        c, s, e = find_loop(x, sr); n = min(int(CROSS * sr), s)
        t = np.linspace(0, np.pi / 2, n)[:, None]
        y = x[:e].copy(); y[e - n:] = y[e - n:] * np.cos(t) + x[s - n:s] * np.sin(t)
        info = f"似ている度合い {c:.2f}・もどり先 {s / sr:.3f} 秒"; x = y
    else:
        n = int(0.05 * sr); x[-n:] *= np.linspace(1, 0, n)[:, None]
    with tempfile.TemporaryDirectory() as d:
        t = os.path.join(d, "t.wav")
        with wave.open(t, "wb") as w:
            w.setnchannels(x.shape[1]); w.setsampwidth(2); w.setframerate(sr); w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
        r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", t, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True, encoding="utf-8").stderr
        i = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", r)[-1]); pk = float(re.findall(r"Peak:\s+(-?[\d.]+) dBFS", r)[-1])
        g = min(LUFS - i, -1.0 - pk)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", t, "-map_metadata", "-1", "-af", f"volume={g:.2f}dB", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "2", dst], check=True)
    print(f"{name}: {len(x) / sr:.1f} 秒 {os.path.getsize(dst) / 1e6:.2f} MB(元 {i:.1f} LUFS){info}", flush=True)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[2:] or SONGS:
        p = os.path.join(sys.argv[1], SONGS[name])
        if not os.path.exists(p): print(f"{name}: まだ無い({SONGS[name]})"); continue
        build(name, p, os.path.join(OUT, name + ".ogg"))
        # Godot には「そのまま」持たせる(importer="keep")。ブラウザ版はこの OGG を Web Audio に直接わたす(scripts/bgm.gd)
        with open(os.path.join(OUT, name + ".ogg.import"), "w", encoding="utf-8", newline="\n") as f:
            f.write('[remap]\n\nimporter="keep"\n')
