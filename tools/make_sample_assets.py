#!/usr/bin/env python3
"""サンプルの絵・音を計算で作る(テンプレートを「何も入っていない状態」で動かすための仮の物)。
自分のゲームでは、ここで作った物を本物に差しかえる(場所と名前は game/boot/opening_config.gd)。
  python3 tools/make_sample_assets.py            # 背景・環境音を作る
  python3 tools/make_sample_assets.py bg         # えらんで作る(bg / amb)
ロゴとアイコンはコアラマテリアルの本物(assets/logo/・assets/icon/)を使うので、ここでは作らない。
  (`logo`・`icon` を名ざしすると、設定の場所に仮の物を書く。**本物を上書きする**ので、ふつうは使わない)
作る物:
  bg    boot/bg/sample_bg_1〜3.jpg(1664×928。左下は字を置くので暗い)
  amb   boot/sample_amb.ogg(BEAT × 40 拍のつなぎ目のない輪。BEAT は設定の BEAT_LEN。拍ごとにやわらかい低い音)
要る物:Pillow・numpy・ffmpeg(libtheora・libvorbis)。
"""
import math, os, subprocess, sys, tempfile, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from opening_config import load, res

C = load()
FONT = res(C["FONT_DISPLAY"])
SR = 48000


def font(size):
    return ImageFont.truetype(FONT, size)


def rgb(c, k=1.0):
    return tuple(round(max(0.0, min(1.0, x * k)) * 255) for x in c[:3])


def ffmpeg(*a):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *a], check=True)


def write_wav(path, data):
    """data: (2, N) の -1〜1"""
    pcm = (np.clip(data.T, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())


def ease(x):
    x = max(0.0, min(1.0, x)); return x * x * (3 - 2 * x)


# ---- ロゴ ----
def make_logo():
    W, H, FPS, SECS = 1280, 720, 30, 6.0
    bg = rgb(C["LOGO_BG"])
    out = res(C["LOGO_VIDEO"]); os.makedirs(os.path.dirname(out), exist_ok=True)
    f_big, f_small = font(64), font(22)
    with tempfile.TemporaryDirectory() as d:
        for i in range(int(FPS * SECS)):
            t = i / FPS
            im = Image.new("RGB", (W, H), bg)
            if i > 0:                                   # 最初のコマは下地の色だけ(起動の画面とつなぐ)
                lay = Image.new("RGBA", (W, H), (0, 0, 0, 0)); dr = ImageDraw.Draw(lay)
                a = ease((t - 0.4) / 1.2)               # 印:ゆっくり出て、少し大きくなる
                s = 78 + 10 * ease((t - 0.4) / 2.4)
                cx, cy = W / 2, H / 2 - 50
                dr.rounded_rectangle([cx - s, cy - s, cx + s, cy + s], radius=18, outline=(235, 236, 240, round(255 * a)), width=5)
                dr.line([cx - s * 0.45, cy + s * 0.45, cx + s * 0.45, cy - s * 0.45], fill=(235, 236, 240, round(255 * a)), width=5)
                b = ease((t - 1.5) / 1.0)               # 字:少し遅れて
                txt = "YOUR LOGO"; w = dr.textlength(txt, font=f_big)
                dr.text((cx - w / 2, cy + 120), txt, font=f_big, fill=(235, 236, 240, round(255 * b)))
                c2 = ease((t - 2.2) / 1.0)
                txt2 = "sample logo movie"; w2 = dr.textlength(txt2, font=f_small)
                dr.text((cx - w2 / 2, cy + 210), txt2, font=f_small, fill=(170, 172, 180, round(255 * c2)))
                im.paste(lay, (0, 0), lay)
            im.save(os.path.join(d, f"f{i:04d}.png"))
        ffmpeg("-framerate", str(FPS), "-i", os.path.join(d, "f%04d.png"), "-c:v", "libtheora", "-q:v", "8", "-pix_fmt", "yuv420p", out)
    # 音:やわらかい 2 つの音(出るとき・字が出るとき)
    n = int(SR * SECS); t = np.arange(n) / SR
    snd = np.zeros(n)
    for start, freq, amp in ((0.4, 392.0, 0.22), (1.5, 587.33, 0.18)):
        tt = np.clip(t - start, 0, None)
        env = (1 - np.exp(-tt / 0.02)) * np.exp(-tt / 0.9) * (t >= start)
        snd += amp * env * (np.sin(2 * np.pi * freq * tt) + 0.3 * np.sin(2 * np.pi * freq * 2 * tt))
    snd *= np.clip((SECS - t) / 0.3, 0, 1)
    write_wav(res(C["LOGO_SOUND"]), np.stack([snd, snd]))
    print("[logo]", out)


# ---- アイコン ----
def make_icon():
    out = res(C["ICON"]); os.makedirs(os.path.dirname(out), exist_ok=True)
    S = 256
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); dr = ImageDraw.Draw(im)
    dr.rounded_rectangle([8, 8, S - 8, S - 8], radius=44, fill=rgb(C["LOGO_BG"]) + (255,))
    dr.rounded_rectangle([56, 56, S - 56, S - 56], radius=18, outline=(235, 236, 240, 255), width=12)
    dr.line([96, 160, 160, 96], fill=(235, 236, 240, 255), width=12)
    im.save(out)
    im.save(res(C["ICON_ICO"]), sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("[icon]", out)


# ---- 背景 ----
def make_bg():
    W, H = 1664, 928
    looks = [   # (下地の色, かたまりの色 2 つ) 暗い・少しだけ色みを変えて、入れかわりが分かるように
        ((0.05, 0.055, 0.07), (0.30, 0.34, 0.44), (0.42, 0.20, 0.18)),
        ((0.06, 0.055, 0.05), (0.44, 0.36, 0.24), (0.40, 0.18, 0.16)),
        ((0.045, 0.06, 0.058), (0.22, 0.38, 0.36), (0.44, 0.22, 0.20)),
    ]
    os.makedirs(res(C["BG_DIR"]), exist_ok=True)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    u, v = xx / W, yy / H
    for i, name in enumerate(C["BG_FILES"]):
        base, c1, c2 = looks[i % len(looks)]
        rng = np.random.default_rng(100 + i)
        img = np.ones((H, W, 3), np.float32) * np.array(base, np.float32)
        for k in range(7):                              # やわらかい光のかたまり
            cx, cy = rng.uniform(0.25, 0.9), rng.uniform(0.1, 0.7)
            r = rng.uniform(0.10, 0.28); col = np.array(c1 if k % 3 else c2, np.float32)
            g = np.exp(-(((u - cx) * W / H) ** 2 + (v - cy) ** 2) / (r * r))
            img += g[..., None] * col * rng.uniform(0.25, 0.6)
        for k in range(5):                              # 細い輪(ゆらぎが見えやすい)
            cx, cy, r = rng.uniform(0.3, 0.85), rng.uniform(0.15, 0.65), rng.uniform(0.08, 0.3)
            dist = np.sqrt(((u - cx) * W / H) ** 2 + (v - cy) ** 2)
            img += (np.exp(-((dist - r) / 0.004) ** 2) * 0.10)[..., None]
        vig = np.clip(1.25 - np.sqrt(((u - 0.55) * 1.25) ** 2 + ((v - 0.42) * 1.35) ** 2) * 1.25, 0.0, 1.0)   # まわりを暗く
        dark_lb = 1.0 - 0.85 * np.exp(-((u / 0.42) ** 2 + ((1 - v) / 0.40) ** 2))                             # 左下は字のために暗く
        img *= (vig * dark_lb)[..., None]
        im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
        dr = ImageDraw.Draw(im, "RGBA")
        txt = f"SAMPLE BACKGROUND {i + 1}"; f = font(40); w = dr.textlength(txt, font=f)
        dr.text((W - w - 70, 60), txt, font=f, fill=(255, 255, 255, 70))
        im.save(os.path.join(res(C["BG_DIR"]), name), quality=90)
        print("[bg]", name)


# ---- 環境音 ----
def make_amb():
    BEAT = float(C["BEAT_LEN"]); BEATS = 40; LOOP = BEAT * BEATS      # 息づかい(8 拍)× 5 回
    N = int(round(SR * LOOP)); t = np.arange(N) / SR
    rng = np.random.default_rng(7)
    q = lambda f: round(f * LOOP) / LOOP                             # 輪の長さでちょうど整数回になる高さ(つなぎ目なし)
    lfo = lambda cyc, ph=0.0: 0.5 + 0.5 * np.sin(2 * np.pi * cyc * t / LOOP + ph)
    L = np.zeros(N); R = np.zeros(N)
    for f, a, cyc, ph in ((55.0, 0.20, 5, 0.0), (82.5, 0.10, 3, 1.3), (110.3, 0.06, 7, 2.1), (165.2, 0.03, 4, 0.7)):   # 低いやわらかい和音
        w = a * (0.6 + 0.4 * lfo(cyc, ph))
        L += w * np.sin(2 * np.pi * q(f) * t); R += w * np.sin(2 * np.pi * q(f * 1.003) * t + 0.4)
    F = np.fft.rfftfreq(N, 1 / SR)                                    # 空気の音(輪になった雑音・左右で別)
    shape = 1.0 / (1.0 + (F / 400.0) ** 2) * (F > 60)
    for ch, ph in ((L, 0.0), (R, 2.0)):
        X = (rng.normal(size=F.size) + 1j * rng.normal(size=F.size)) * shape
        n = np.fft.irfft(X, N); n /= np.abs(n).max()
        ch += 0.05 * n * (0.5 + 0.5 * lfo(5, ph))
    for b in range(BEATS):                                            # 拍ごとのやわらかい低い音(画面の脈と合う)
        tt = t - b * BEAT; m = (tt >= 0) & (tt < 0.6)
        th = 0.16 * np.exp(-tt[m] / 0.12) * np.sin(2 * np.pi * 48.0 * tt[m]) * (1 - np.exp(-tt[m] / 0.01))
        L[m] += th; R[m] += th
    mix = np.stack([L, R]); mix = np.tanh(mix * 1.4) / np.tanh(1.4) * 0.7
    out = res(C["AMBIENCE"])
    with tempfile.TemporaryDirectory() as d:
        wav = os.path.join(d, "a.wav"); write_wav(wav, mix)
        ffmpeg("-i", wav, "-c:a", "libvorbis", "-q:a", "5", out)
    print(f"[amb] {out}({LOOP:.1f} 秒・{os.path.getsize(out) / 1e6:.1f}MB)")


if __name__ == "__main__":
    todo = sys.argv[1:] or ["bg", "amb"]
    for k in todo:
        {"logo": make_logo, "icon": make_icon, "bg": make_bg, "amb": make_amb}[k]()
