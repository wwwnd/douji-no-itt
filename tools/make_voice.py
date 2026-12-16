#!/usr/bin/env python3
"""しゃべる音(会話の字が流れるときの「ごにょごにょ」)を合成で作る。素材・AI の音は使わない(ライセンスはこのリポジトリと同じ)。

    python3 tools/make_voice.py                 # game/assets/voice/<声>_<母音>.ogg を作り直す(ゲームで使う声 USED × 母音 5)
    python3 tools/make_voice.py --sample DIR    # 試聴用:声ごと・人ごとに 1 行しゃべらせた mp3 を DIR に書く

ことばに聞こえない短い声を、字の母音(あいうえお)ごとに 1 つ。高さは ゲームが人ごとに変える(scripts/voice.gd の PITCH)。
声の種類(STYLES):a = ぽにょ(口の形だけの声)・b = オルゴール(母音ごとに音の高さ)・c = フェルトのぽこ(低くまるい)。
決まりは効果音と同じ(docs/設計図/効果音.md):高い所は 4.8 kHz から上を丸める・頭をやわらかく・最大 -16 dBFS。
"""
import os, subprocess, sys, tempfile
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_sfx as S   # 部品(music_box・spectral・finish など)を同じ物で

SR = S.SR
OUT = os.path.join(S.ROOT, "game", "assets", "voice")
VOWELS = "aiueo"
USED = "c"     # ゲームに置く声(scripts/voice.gd の STYLE と同じ。ほかの声は試聴 --sample だけ)
# 子どもの声くらいの口の形(第 1・第 2 の響き Hz)
FORMANT = {"a": (850, 1500), "i": (380, 2500), "u": (420, 1250), "e": (600, 2100), "o": (520, 950)}
F0 = 290.0   # 声のもとの高さ(ゲームで ランタ ×0.8・ツムギ ×1.2 くらいにする)


def _reson(x, f, bw):
    """2 次の響き(帯を通す)。"""
    r = np.exp(-np.pi * bw / SR)
    c1 = 2 * r * np.cos(2 * np.pi * f / SR); c2 = -r * r
    y = np.zeros_like(x); y1 = y2 = 0.0
    g = 1 - r
    for i in range(len(x)):
        v = g * x[i] + c1 * y1 + c2 * y2
        y[i] = v; y2 = y1; y1 = v
    return y


def style_a(v):
    """ぽにょ:のどの音を 口の形の響き 2 つに通す。高さは少し上がって下がる。"""
    d = 0.085
    t = S.t_(d)
    f = F0 * (1.0 + 0.06 * np.sin(np.pi * t / d))
    ph = np.cumsum(f) / SR
    src = 2 * (ph % 1.0) - 1.0                    # のこぎりの波(のど)
    src = S.spectral(src, hi=3500)
    f1, f2 = FORMANT[v]
    x = _reson(src, f1, 120) + 0.55 * _reson(src, f2, 180)
    x *= np.sin(np.pi * np.minimum(t / d, 1.0)) ** 0.7   # ふわっと出て ふわっと消える
    return x


def style_b(v):
    """オルゴール:母音ごとに ヘ長調の音。短く、少し声の響きをまぜる。"""
    note = {"a": "C5", "i": "F5", "u": "A4", "e": "D5", "o": "F4"}[v]
    x = S.music_box(S.N[note], d=0.16, dec=0.35)
    f1, _ = FORMANT[v]
    x = x + 0.3 * _reson(x, f1, 200)
    return x


def style_c(v):
    """フェルトのぽこ:まるい正弦の「も・ぽ」。母音で響きの明るさが変わる。"""
    d = 0.09
    t = S.t_(d)
    f = F0 * 0.75 * (1.0 + 0.12 * np.exp(-t * 40))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph)
    f1, f2 = FORMANT[v]
    x = x + 0.4 * _reson(x, f2 * 0.8, 300)
    x *= np.exp(-t * 22) * S.soft_env(len(t), 0.006)
    return S.spectral(x, hi=f1 * 2.2)


STYLES = {"a": style_a, "b": style_b, "c": style_c}
PEAK_DB = -16


def ogg(path, x):
    with tempfile.TemporaryDirectory() as td:
        w = os.path.join(td, "x.wav"); S.write_wav(w, x)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", w, "-c:a", "libvorbis", "-q:a", "4", path], check=True)


def make_all():
    os.makedirs(OUT, exist_ok=True)
    out = {}
    for s, fn in STYLES.items():
        for v in VOWELS:
            x = S.finish(fn(v), PEAK_DB, 0.0)   # 残響なし(続けて鳴るので 尾が重なって にごらない)
            out[(s, v)] = x
            if s == USED: ogg(os.path.join(OUT, f"{s}_{v}.ogg"), x)
    print(f"声 {USED}:{len(VOWELS)} 個")
    return out


# ---- 試聴:ゲームと同じ流れ(1 秒 CPS 字・EVERY 字ごとに鳴らす・、。で止まる)----
KANA = {
    "a": "あかさたなはまやらわがざだばぱぁゃアカサタナハマヤラワガザダバパァャ",
    "i": "いきしちにひみりぎじぢびぴぃイキシチニヒミリギジヂビピィ",
    "u": "うくすつぬふむゆるぐずづぶぷぅゅんウクスツヌフムユルグズヅブプゥュン",
    "e": "えけせてねへめれげぜでべぺぇエケセテネヘメレゲゼデベペェ",
    "o": "おこそとのほもよろをごぞどぼぽぉょオコソトノホモヨロヲゴゾドボポォョ",
}
CPS, EVERY, STOP = 22.0, 2, {"、": 0.12, "。": 0.28, "!": 0.28, "?": 0.28, "！": 0.28, "？": 0.28, "…": 0.2}
PITCH = {"lanta": 0.8, "tsumugi": 1.22}


def vowel(ch):
    for v, ks in KANA.items():
        if ch in ks: return v
    return VOWELS[ord(ch) % 5]


def pitched(x, k):
    n = int(len(x) / k)
    return np.interp(np.arange(n) * k, np.arange(len(x)), x)


def sample(snd, style, who, line):
    buf = np.zeros(int(SR * (len(line) / CPS + 2.0)))
    t = 0.2; n = 0; rng = np.random.default_rng(3)
    for ch in line:
        if ch in STOP: t += STOP[ch]; n = 0; continue
        if ch in " 「」…ー":
            t += 1 / CPS; continue
        if n % EVERY == 0:
            k = PITCH[who] * (1 + rng.uniform(-0.05, 0.05))
            if line.rstrip().endswith(("?", "？")): k *= 1.04
            S.put(buf, pitched(snd[(style, vowel(ch))], k), t)
        n += 1; t += 1 / CPS
    return buf[: int((t + 0.5) * SR)]


def main():
    snd = make_all()
    if "--sample" in sys.argv:
        d = sys.argv[sys.argv.index("--sample") + 1]; os.makedirs(d, exist_ok=True)
        lines = {"lanta": "あいつらは、なにもかもを奪っていく。それだけしか、いまはわからない。",
                 "tsumugi": "わたしたちの大切な記憶や気持ちまで、取られちゃったのかな?"}
        for s in STYLES:
            for who, line in lines.items():
                x = sample(snd, s, who, line)
                with tempfile.TemporaryDirectory() as td:
                    w = os.path.join(td, "x.wav"); S.write_wav(w, x)
                    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", w, "-c:a", "libmp3lame", "-q:a", "4",
                                    os.path.join(d, f"{s}_{who}.mp3")], check=True)
        print("試聴:", d)


if __name__ == "__main__":
    main()
