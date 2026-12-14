#!/usr/bin/env python3
"""効果音を合成で作る(素材を使わない・ライセンスはこのリポジトリと同じ)。

    python3 tools/make_sfx.py            # game/assets/sfx/*.ogg を作り直す
    python3 tools/make_sfx.py --wav DIR  # 試聴用に wav も DIR に書く

音色の芯(docs/設計図/音.md):オルゴール・古いピアノ(フェルト)・弦をはじく音・布と紙の音。電子音は使わない。
作者の希望(2026-12-14):優しい・耳障りのよい・小さめ・低め・可愛さがあってもよい。
→ 高い音を削る(上は 4〜5 kHz で丸める)・音の頭をやわらかく・ヘ長調の音だけ・最大の音は -12 dBFS 以下。
使う物:Python 3 と numpy・ffmpeg(libvorbis)。乱数は種を固定(同じ物が何度でも出る)。
"""
import os, subprocess, sys, tempfile, wave
import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "sfx")
rng = np.random.default_rng(7)

# 音の高さ(ヘ長調)。低めに使う
N = {"D2": 73.42, "A2": 110.0, "D3": 146.83, "E3": 164.81, "F3": 174.61, "G3": 196.0, "A3": 220.0,
     "Bb3": 233.08, "C4": 261.63, "D4": 293.66, "E4": 329.63, "F4": 349.23, "G4": 392.0, "A4": 440.0,
     "Bb4": 466.16, "C5": 523.25, "D5": 587.33, "F5": 698.46}


# ---------- 部品 ----------
def t_(d):
    return np.arange(int(d * SR)) / SR

def put(buf, x, at):
    i = int(at * SR)
    x = x.copy(); fo = max(1, len(x) // 4)
    x[-fo:] *= np.cos(np.linspace(0, np.pi / 2, fo)) ** 2   # 1 つずつの音も 終わりを消す(ぷつっと切らない)
    n = min(len(x), len(buf) - i)
    if n > 0: buf[i:i + n] += x[:n]
    return buf

def soft_env(n, att=0.004):
    e = np.ones(n)
    a = max(1, int(att * SR))
    a = min(a, n)
    e[:a] = np.sin(np.linspace(0, np.pi / 2, a)) ** 2   # 頭をやわらかく(カチッとさせない)
    return e

def spectral(x, lo=None, hi=None, slope=2.0):
    """FFT で帯をしぼる(位相ずれなし)。lo/hi は Hz。"""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR) + 1e-6
    g = np.ones_like(f)
    if hi: g *= 1 / (1 + (f / hi) ** (2 * slope))
    if lo: g *= 1 / (1 + (lo / f) ** (2 * slope))
    return np.fft.irfft(X * g, len(x))

def music_box(f, d=1.2, dec=1.0, amp=1.0):
    """オルゴールの櫛。芯の音 + 少しの上の音(早く消える)。"""
    t = t_(d)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t * 3.0 / dec)
    x += 0.18 * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t * 7 / dec)
    x += 0.05 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 22 / dec)   # 金属の櫛らしさ(ごく小さく)
    return amp * x * soft_env(len(t), 0.003)

def felt_piano(f, d=1.4, dec=1.0, amp=1.0):
    """フェルトを貼った古いピアノ。倍音が早く消え、2 本の弦が少しずれる。"""
    t = t_(d)
    x = np.zeros_like(t)
    for k in range(1, 7):
        for det in (0.9996, 1.0004):
            x += (1 / k ** 1.8) * np.sin(2 * np.pi * f * k * det * t) * np.exp(-t * (2.2 + 2.5 * k) / dec)
    x = spectral(x, hi=2200)
    return amp * x * soft_env(len(t), 0.008) / 2

def pluck(f, d=0.8, damp=0.996, bright=0.5, amp=1.0):
    """弦をはじく(Karplus-Strong)。bright が小さいほど丸い。"""
    n = int(d * SR)
    p = max(2, int(SR / f))
    buf = spectral(rng.uniform(-1, 1, p * 4), hi=f * (2 + 10 * bright))[:p]
    out = np.zeros(n)
    b = list(buf)
    for i in range(n):
        v = b[i % p]
        nxt = b[(i + 1) % p]
        b[i % p] = damp * 0.5 * (v + nxt)
        out[i] = v
    out = spectral(out, hi=3000)
    return amp * out / (np.max(np.abs(out)) + 1e-9) * soft_env(n, 0.002)

def noise(d, lo=None, hi=None, amp=1.0):
    return amp * spectral(rng.uniform(-1, 1, int(d * SR)), lo, hi)

def env_ad(n, att, dec_s):
    t = np.arange(n) / SR
    e = np.where(t < att, (t / max(att, 1e-4)), np.exp(-(t - att) / dec_s))
    return e

def paper(d=0.12, lo=900, hi=4200, amp=0.5, att=0.03):
    """紙がこすれる音。"""
    x = noise(d, lo, hi)
    n = len(x)
    x *= env_ad(n, att, d / 4)
    x *= 1 + 0.5 * np.sin(2 * np.pi * 35 * np.arange(n) / SR + rng.uniform(0, 6))   # ざらつき
    return amp * x / (np.max(np.abs(x)) + 1e-9)

def cloth(d=0.09, amp=0.6):
    """布のやわらかい当たり。"""
    x = noise(d, 250, 1200)
    x *= env_ad(len(x), 0.006, d / 5)
    return amp * x / (np.max(np.abs(x)) + 1e-9)

def thump(f0=120, f1=60, d=0.25, amp=0.8):
    """フェルトのやわらかい「ぽふ」。高さが少し下がる。"""
    t = t_(d)
    f = f1 + (f0 - f1) * np.exp(-t * 25)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return amp * np.sin(ph) * np.exp(-t * 14) * soft_env(len(t), 0.004)

def wood(f=520, d=0.15, amp=0.6):
    """木の小さな「こん」。"""
    t = t_(d)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t * 40) + 0.3 * np.sin(2 * np.pi * f * 2.7 * t) * np.exp(-t * 70)
    x += 0.15 * noise(d, 600, 2500) * np.exp(-t * 120)
    return amp * x * soft_env(len(t), 0.002)

def reverb(x, mix=0.15, length=0.9, damp_hz=2500):
    """絵本の小部屋くらいの残響(減っていく雑音とたたみこむ)。"""
    n = int(length * SR)
    ir = rng.normal(0, 1, n) * np.exp(-np.arange(n) / SR * 6.5 / length)
    ir = spectral(ir, 150, damp_hz)
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    y = np.concatenate([x, np.zeros(n)])
    L = 1 << int(np.ceil(np.log2(len(y) + n)))
    wet = np.fft.irfft(np.fft.rfft(y, L) * np.fft.rfft(ir, L), L)[:len(y)]
    wet *= np.max(np.abs(x)) / (np.max(np.abs(wet)) + 1e-9)
    return (1 - mix) * y + mix * wet

def finish(x, peak_db, verb=0.15, hi=4800):
    """仕上げ:残響 → 高い所を丸める → 終わりを消す → 大きさをそろえる。"""
    if verb > 0: x = reverb(x, verb)
    x = spectral(x, lo=45, hi=hi)
    # 聞こえない尾を切る(いちばん大きい所より 48 dB 下)
    a = np.abs(x); thr = np.max(a) * 10 ** (-48 / 20)
    idx = np.where(a > thr)[0]
    x = x[: (idx[-1] + 1 if len(idx) else len(x))]
    fo = min(len(x), int(0.05 * SR))
    x[-fo:] *= np.linspace(1, 0, fo) ** 2
    fi = int(0.003 * SR); x[:fi] *= np.linspace(0, 1, fi)   # 頭のプチッを消す
    x = x / (np.max(np.abs(x)) + 1e-9) * 10 ** (peak_db / 20)
    return x


# ---------- 音 ----------
# name: (作る関数, 最大の大きさ dBFS, 残響の量, 使う所)
def S(d): return np.zeros(int(d * SR))

def ui_tap():
    return put(S(0.4), music_box(N["C5"], 0.4, 0.25, 0.8), 0)

def ui_back():
    b = S(0.6); put(b, felt_piano(N["A4"], 0.4, 0.4), 0); put(b, felt_piano(N["F4"], 0.5, 0.5), 0.08); return b

def card_select():
    b = S(0.6); put(b, paper(0.09, amp=0.35), 0); put(b, music_box(N["A4"], 0.5, 0.45, 0.6), 0.03); return b

def card_unselect():
    b = S(0.5); put(b, paper(0.08, 700, 3000, 0.3, att=0.05), 0); put(b, music_box(N["F4"], 0.45, 0.35, 0.5), 0.02); return b

def card_decide():
    b = S(1.1); put(b, pluck(N["F3"], 0.9, 0.995, 0.3, 0.5), 0)
    put(b, music_box(N["C5"], 1.0, 0.9), 0.0); put(b, music_box(N["F4"], 1.0, 0.9, 0.7), 0.0); return b

def partner_decide():
    b = S(0.9); put(b, pluck(N["D4"], 0.4, 0.993, 0.35, 0.8), 0); put(b, pluck(N["A4"], 0.6, 0.994, 0.35, 0.8), 0.11); return b

def cards_flip():
    b = S(1.4); put(b, paper(0.1, 1000, 4500, 0.5, 0.015), 0); put(b, paper(0.1, 900, 4000, 0.45, 0.015), 0.13)
    for i, n in enumerate(["F4", "A4", "C5"]): put(b, music_box(N[n], 0.9, 0.8, 0.7), 0.22 + i * 0.09)
    return b

def step():
    b = S(0.25); put(b, cloth(0.08, 0.8), 0); put(b, thump(380, 260, 0.08, 0.3), 0); return b

def bump():
    b = S(0.5); put(b, thump(440, 280, 0.2, 0.8), 0); put(b, thump(150, 90, 0.25, 0.4), 0)
    put(b, wood(N["F4"], 0.2, 0.25), 0); put(b, cloth(0.1, 0.4), 0); return b

def sew():
    d = 0.55; t = t_(d)
    sweep = noise(d, 1200, 3600) * (0.5 + 0.5 * np.sin(2 * np.pi * (18 + 22 * t / d) * t)) ** 3   # 針目が走る
    sweep *= np.minimum(1, t / 0.05) * np.exp(-np.maximum(0, t - 0.4) * 30)
    b = S(1.2); put(b, 0.45 * sweep / np.max(np.abs(sweep)), 0)
    put(b, pluck(N["C5"], 0.7, 0.994, 0.4, 0.6), 0.45); put(b, pluck(N["F4"], 0.7, 0.994, 0.4, 0.4), 0.45); return b

def kindle():
    b = S(1.5)
    for i in range(6):   # マッチのぱちぱち(ごく小さく)
        put(b, noise(0.012, 1500, 4000, 0.25) * np.hanning(int(0.012 * SR)), 0.01 + i * 0.03 + rng.uniform(0, 0.015))
    t = t_(1.3)
    pad = (0.4 * np.sin(2 * np.pi * N["F3"] * t) + 0.8 * np.sin(2 * np.pi * N["C4"] * t) + 0.6 * np.sin(2 * np.pi * N["F4"] * t)
           + 0.35 * np.sin(2 * np.pi * N["A4"] * t))
    pad *= np.minimum(1, t / 0.25) ** 2 * np.exp(-t * 2.4)
    put(b, 0.35 * pad, 0.08); put(b, music_box(N["F5"], 0.9, 0.6, 0.25), 0.3); return b

def shine():
    t = t_(1.4)
    sw = noise(1.4, 200, 1400) * np.minimum(1, t / 0.3) * np.exp(-t * 3)
    b = 0.3 * sw / np.max(np.abs(sw))
    for i, n in enumerate(["F4", "A4", "C5"]):
        tt = t_(1.4 - i * 0.05)
        s = np.sin(2 * np.pi * N[n] * tt) * np.minimum(1, tt / 0.18) ** 2 * np.exp(-tt * 2.2)
        put(b, 0.3 * s, i * 0.05)
    return b

def combo():
    b = S(1.4); put(b, pluck(N["A3"], 1.0, 0.996, 0.35, 0.7), 0); put(b, music_box(N["C5"], 1.0, 0.9, 0.8), 0.06)
    put(b, music_box(N["F4"], 1.1, 1.0, 0.7), 0.2); put(b, pluck(N["F4"], 1.0, 0.996, 0.35, 0.5), 0.2); return b

def chord():
    b = S(2.0)
    put(b, felt_piano(N["F3"], 1.8, 1.4, 0.4), 0)
    for i, n in enumerate(["A3", "C4", "F4", "A4"]): put(b, felt_piano(N[n], 1.8, 1.4, 0.9), 0.045 + i * 0.045)
    put(b, music_box(N["A4"], 1.4, 1.2, 0.35), 0.22); put(b, music_box(N["C5"], 1.4, 1.2, 0.3), 0.3); return b

def enemy_warn():
    b = S(1.3); put(b, pluck(N["D3"], 1.2, 0.997, 0.25, 0.9), 0); put(b, pluck(N["A2"], 1.2, 0.997, 0.2, 0.6), 0.0)
    put(b, pluck(N["Bb3"], 0.9, 0.995, 0.2, 0.25), 0.16); return b   # 少しだけ不安な音を足す

def enemy_attack():
    b = S(0.8); put(b, thump(240, 120, 0.4, 0.9), 0); put(b, thump(110, 55, 0.4, 0.5), 0)
    put(b, pluck(N["D3"], 0.6, 0.994, 0.35, 0.6), 0.01); put(b, pluck(N["A3"], 0.5, 0.993, 0.35, 0.35), 0.01)
    put(b, cloth(0.12, 0.45), 0); return b

def enemy_restore():
    b = S(2.2)
    for i, n in enumerate(["D4", "F4", "A4", "C5", "F5"]): put(b, music_box(N[n], 1.3, 1.1, 0.8 - i * 0.08), i * 0.11)
    put(b, 0.6 * kindle()[: int(1.0 * SR)], 0.45); return b

def hurt():
    b = S(0.7); put(b, thump(330, 190, 0.22, 0.6), 0); put(b, cloth(0.08, 0.35), 0)
    put(b, music_box(N["D5"], 0.3, 0.22, 0.35), 0.02); put(b, music_box(N["A4"], 0.45, 0.3, 0.4), 0.12); return b

def block():
    b = S(0.6); put(b, wood(N["C4"] * 2, 0.2, 0.7), 0); put(b, cloth(0.06, 0.3), 0); put(b, music_box(N["F4"], 0.5, 0.4, 0.35), 0.01); return b

def down():
    b = S(2.4); at = 0.0
    for i, n in enumerate(["C5", "A4", "F4", "D4"]):   # ねじが切れるように だんだん ゆっくり
        put(b, music_box(N[n] * (1 - 0.006 * i), 1.0, 0.9, 0.8), at); at += 0.16 + i * 0.09
    return b

def revive():
    b = S(1.8)
    for i, n in enumerate(["C4", "F4", "A4", "C5"]):
        put(b, felt_piano(N[n], 1.2, 1.0, 0.8), i * 0.1); put(b, music_box(N[n] * 2 if i < 2 else N[n], 0.8, 0.6, 0.25), i * 0.1 + 0.01)
    return b

def map_step():
    b = S(0.5); put(b, paper(0.06, 600, 2500, 0.25, 0.01), 0); put(b, pluck(N["C4"], 0.45, 0.993, 0.3, 0.6), 0.01); return b

def reward():
    b = S(1.5)
    for i, n in enumerate(["F4", "A4", "C5", "F5"]): put(b, music_box(N[n], 1.1, 0.9, 0.7), i * 0.07)
    return b

def relic():
    b = S(2.2); put(b, felt_piano(N["F3"], 2.0, 1.6, 0.6), 0)
    put(b, music_box(N["A4"], 2.0, 1.8, 0.7), 0.0); put(b, music_box(N["E4"] * 2, 1.8, 1.6, 0.25), 0.15)   # E5 で少し不思議に
    put(b, music_box(N["C5"], 1.6, 1.5, 0.35), 0.3); return b

def page_turn():
    d = 0.32; t = t_(d)
    x = noise(d, 500, 3800) * np.sin(np.pi * t / d) ** 1.5 * (1 + 0.6 * np.sin(2 * np.pi * 26 * t))
    b = S(0.5); put(b, 0.6 * x / np.max(np.abs(x)), 0); put(b, cloth(0.05, 0.25), d - 0.04); return b

def tick():
    b = S(0.35); put(b, wood(N["G4"] * 2, 0.12, 0.5), 0); put(b, pluck(N["G3"], 0.25, 0.98, 0.2, 0.45), 0); return b

# 名前・関数・最大の大きさ(dBFS)・残響・説明(使う所)
SOUNDS = [
    ("ui_tap", ui_tap, -20, 0.10, "画面", "ボタンを押す"),
    ("ui_back", ui_back, -20, 0.10, "画面", "もどる・とじる"),
    ("card_select", card_select, -18, 0.10, "札", "札を選ぶ"),
    ("card_unselect", card_unselect, -20, 0.10, "札", "札を外す"),
    ("card_decide", card_decide, -15, 0.15, "札", "決定"),
    ("partner_decide", partner_decide, -18, 0.12, "札", "相棒が決定した"),
    ("cards_flip", cards_flip, -15, 0.15, "札", "2 人の札がめくれる"),
    ("step", step, -22, 0.05, "動き", "歩く(布の足音)"),
    ("bump", bump, -17, 0.08, "動き", "ぶつかって止まる"),
    ("sew", sew, -16, 0.15, "技", "縫う(糸が走る)"),
    ("kindle", kindle, -15, 0.18, "技", "灯す(火がともる)"),
    ("shine", shine, -15, 0.20, "技", "照らす(光が押す)"),
    ("combo", combo, -14, 0.18, "技", "連携(2 つの音が重なる)"),
    ("chord", chord, -13, 0.20, "技", "合わせ札(和音)"),
    ("enemy_warn", enemy_warn, -16, 0.15, "敵", "予告が出る(低い弦)"),
    ("enemy_attack", enemy_attack, -14, 0.10, "敵", "敵の一撃"),
    ("enemy_restore", enemy_restore, -14, 0.25, "敵", "敵が色をとりもどして消える"),
    ("hurt", hurt, -15, 0.10, "自分", "当たった"),
    ("block", block, -16, 0.10, "自分", "守りで止めた"),
    ("down", down, -16, 0.22, "自分", "倒れた"),
    ("revive", revive, -14, 0.20, "自分", "起こした"),
    ("map_step", map_step, -19, 0.10, "画面", "地図で進む"),
    ("reward", reward, -14, 0.20, "画面", "報酬をとる"),
    ("relic", relic, -14, 0.25, "画面", "遺物"),
    ("page_turn", page_turn, -17, 0.10, "画面", "ページをめくる(できごと)"),
    ("tick", tick, -19, 0.05, "画面", "残り 5 秒(1 秒ごと)"),
]

def write_wav(path, x):
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())

def main():
    wav_dir = sys.argv[sys.argv.index("--wav") + 1] if "--wav" in sys.argv else None
    os.makedirs(OUT, exist_ok=True)
    if wav_dir: os.makedirs(wav_dir, exist_ok=True)
    for name, fn, peak, verb, _g, _d in SOUNDS:
        x = finish(fn(), peak, verb)
        with tempfile.TemporaryDirectory() as td:
            w = os.path.join(td, name + ".wav"); write_wav(w, x)
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", w, "-c:a", "libvorbis", "-q:a", "5",
                            os.path.join(OUT, name + ".ogg")], check=True)
        if wav_dir: write_wav(os.path.join(wav_dir, name + ".wav"), x)
        print(f"{name:15s} {len(x) / SR:4.2f} 秒  最大 {peak} dBFS")

if __name__ == "__main__":
    main()
