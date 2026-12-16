#!/usr/bin/env python3
"""戦いの盤の後ろの地面の絵(章ごと)を作る。地図の章の絵(assets/ui/run_art)と同じ 夕ぐれの絵本・青の時代ふうの油絵の筆あと。
  python3 tools/make_battle_ground.py  → game/assets/battle/ground_ch1.webp(夕ぐれの野原)・ground_ch2.webp(ブリキの町)
絵の 1 枚 = 盤のまわりの地面ぜんぶ(board_config.gd の GROUND の x0..x1・z0..z1 に 0.5 ずつ足した広さ)。盤は まん中の 5 × 5。
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

X0, X1, Z0, Z1 = -9.5, 9.5, -9.5, 5.5     # GROUND と同じ広さ(+ 0.5)
W = 1024
H = int(round(W * (Z1 - Z0) / (X1 - X0)))
SS = 2                                     # 筆あとを 2 倍で描いて縮める(なめらかに)
OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "battle")


def px(x, z):
    return ((x - X0) / (X1 - X0) * W * SS, (z - Z0) / (Z1 - Z0) * H * SS)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def jitter(c, r, rnd):
    """明るさを主に ずらす(油絵の筆ごとの 濃い・うすい)。色あいは少しだけ"""
    v = rnd.randint(-r, r)
    return tuple(max(0, min(255, c[i] + v + rnd.randint(-r // 4, r // 4))) for i in range(3))


def smooth_noise(rnd, cells=6):
    """ゆるい むら(0..1)。小さな乱数の絵を大きくのばす"""
    small = Image.new("L", (cells + 2, cells + 2))
    small.putdata([rnd.randint(0, 255) for _ in range((cells + 2) ** 2)])
    return small.resize((W * SS, H * SS), Image.BICUBIC).filter(ImageFilter.GaussianBlur(20 * SS))


def strokes(img, color_at, rnd, n, length=(10, 22), width=(3, 6), angle_at=None, jit=10):
    """油絵の筆あと:短い線を 流れ(angle_at)にそって たくさん重ねる"""
    d = ImageDraw.Draw(img)
    w, h = img.size
    for _ in range(n):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        c = color_at(x, y)
        if c is None:
            continue
        a = angle_at(x, y) if angle_at else rnd.uniform(0, math.pi)
        a += rnd.uniform(-0.25, 0.25)
        L = rnd.uniform(*length) * SS
        dx, dy = math.cos(a) * L / 2, math.sin(a) * L / 2
        wd = int(rnd.uniform(*width) * SS)
        # 少し曲げる(3 点の折れ線)
        bend = rnd.uniform(-0.3, 0.3) * L
        mx, my = x - math.sin(a) * bend * 0.3, y + math.cos(a) * bend * 0.3
        d.line([(x - dx, y - dy), (mx, my), (x + dx, y + dy)], fill=jitter(c, jit, rnd), width=wd, joint="curve")


def path_points(ctrl, steps=200):
    """Catmull-Rom で ctrl(世界の点)を通る なめらかな線"""
    pts = []
    p = [ctrl[0]] + ctrl + [ctrl[-1]]
    for i in range(1, len(p) - 2):
        for s in range(steps // (len(p) - 3)):
            t = s / (steps // (len(p) - 3))
            t2, t3 = t * t, t * t * t
            pt = []
            for k in range(2):
                a0, a1, a2, a3 = p[i - 1][k], p[i][k], p[i + 1][k], p[i + 2][k]
                pt.append(0.5 * ((2 * a1) + (-a0 + a2) * t + (2 * a0 - 5 * a1 + 4 * a2 - a3) * t2 + (-a0 + 3 * a1 - 3 * a2 + a3) * t3))
            pts.append(tuple(pt))
    pts.append(ctrl[-1])
    return pts


# ---- 1 章 夕ぐれの野原 ----
def ch1():
    rnd = random.Random(11)
    img = Image.new("RGB", (W * SS, H * SS), (40, 48, 86))
    d = ImageDraw.Draw(img)
    ppu = W * SS / (X1 - X0)
    nz = smooth_noise(rnd, 5)
    near, far = (32, 40, 76), (60, 62, 106)       # 手前は深い藍・奥は夕ぐれの すみれ色
    glow = (116, 96, 112)                         # 奥のふち:沈んだ夕日のなごり

    def base(x, y):
        t = 1.0 - y / (H * SS)                    # 0 = 手前・1 = 奥
        c = mix(near, far, min(1.0, t * 1.1))
        if t > 0.8:
            c = mix(c, glow, (t - 0.8) / 0.2 * 0.5)
        # なだらかな丘の しま(地図の 1 章の絵の 重なる丘)
        hill = 0.5 + 0.5 * math.sin(y / (2.6 * ppu) + 1.3 * math.sin(x / (5.0 * ppu)))
        n = nz.getpixel((int(x) % (W * SS), int(y) % (H * SS))) / 255.0
        return mix(c, (c[0] + 20, c[1] + 24, c[2] + 30), 0.55 * hill * 0.7 + n * 0.35)

    # 草:横に流れる大きな筆 → 細かい草の筆
    strokes(img, base, rnd, 9000, (26, 50), (7, 12), lambda x, y: 0.12 * math.cos(y / (2.6 * 54 * SS)) + rnd.uniform(-0.1, 0.1), 16)
    strokes(img, base, rnd, 9000, (7, 14), (2, 4), lambda x, y: -math.pi / 2 + rnd.uniform(-0.5, 0.5), 12)

    # 道:奥の左から 盤の下を通り、手前の右へ(地図の 1 章の絵の 黄色い道)。ふちは草と ぼかす
    ctrl = [(-8.5, -9.6), (-6.5, -6.8), (-2.5, -3.6), (0.0, 0.0), (2.6, 3.0), (6.0, 4.6), (9.6, 5.6)]
    pts = [px(*q) for q in path_points(ctrl, 240)]
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).line(pts, fill=255, width=int(0.85 * ppu), joint="curve")
    soft = mask.filter(ImageFilter.GaussianBlur(0.12 * ppu))
    road_c = Image.new("RGB", img.size, (142, 120, 84))
    img = Image.composite(road_c, img, soft)
    road = img.copy()

    def on_road(x, y):
        if soft.getpixel((int(x) % (W * SS), int(y) % (H * SS))) < 90:
            return None
        return road.getpixel((int(x) % (W * SS), int(y) % (H * SS)))
    strokes(img, on_road, rnd, 5000, (12, 24), (3, 6), lambda x, y: 0.6 + rnd.uniform(-0.4, 0.4), 18)
    d = ImageDraw.Draw(img)

    # まるい木(上から見た形):影 → 藍の かたまり → 左上に夕日の明かり
    for (tx, tz, tr) in [(-4.7, -0.3, 0.6), (5.3, 2.7, 0.6), (-4.9, -4.2, 0.55), (4.7, -4.6, 0.5), (-6.0, 3.0, 0.6), (-4.6, -8.0, 0.7), (7.6, -7.6, 0.8)]:
        cx, cy = px(tx, tz)
        R = tr * ppu
        d.ellipse([cx - R * 0.7, cy - R * 0.1, cx + R * 1.5, cy + R * 0.9], fill=(22, 26, 52))
        d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=(26, 32, 64))
        def tree_c(x, y, cx=cx, cy=cy, R=R):
            dd = math.hypot(x - cx, y - cy)
            if dd > R * 0.95:
                return None
            lit = max(0.0, 1.0 - math.hypot(x - (cx - R * 0.35), y - (cy - R * 0.45)) / R)
            return mix((30, 38, 74), (130, 118, 146), lit)
        for _ in range(int(R * R / (SS * SS) * 1.2)):
            a = rnd.uniform(0, math.tau); r = R * math.sqrt(rnd.random())
            x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
            c = tree_c(x, y)
            if c:
                rr = rnd.uniform(2, 4) * SS
                d.arc([x - rr, y - rr, x + rr, y + rr], 180, 360, fill=jitter(c, 12, rnd), width=SS * 2)

    # 小さな花(野原の あちこちに 少しずつ かたまって)
    for _ in range(26):
        gx, gy = rnd.uniform(0, W * SS), rnd.uniform(0, H * SS)
        c = rnd.choice([(196, 182, 150), (170, 150, 112), (150, 136, 186)])
        for _ in range(rnd.randint(3, 8)):
            x, y = gx + rnd.gauss(0, 14 * SS), gy + rnd.gauss(0, 10 * SS)
            if soft.getpixel((int(x) % (W * SS), int(y) % (H * SS))) > 0:
                continue
            r = rnd.uniform(1.4, 2.2) * SS
            d.ellipse([x - r, y - r, x + r, y + r], fill=jitter(c, 10, rnd))
    return img


# ---- 2 章 ブリキの町 ----
def roof(d, rnd, x0, y0, x1, y1, ppu):
    """上から見た ブリキの屋根:2 枚の波板(むね で分かれる)・片側は影・ふちは暗い"""
    c = rnd.choice([(64, 74, 108), (72, 80, 110), (58, 66, 98), (80, 86, 116), (68, 72, 104)])
    shadow = mix(c, (24, 28, 48), 0.45)
    d.rectangle([x0 + 0.12 * ppu, y0 + 0.16 * ppu, x1 + 0.12 * ppu, y1 + 0.16 * ppu], fill=(20, 22, 40))   # 家の影
    along_x = (x1 - x0) > (y1 - y0)
    if along_x:      # むね が横:上半分は夕日側(明るい)・下半分は影
        my = (y0 + y1) / 2
        d.rectangle([x0, y0, x1, my], fill=mix(c, (150, 130, 130), 0.18))
        d.rectangle([x0, my, x1, y1], fill=shadow)
        step = 0.16 * ppu; x = x0 + step
        while x < x1:
            d.line([(x, y0), (x, y1)], fill=mix(c, (26, 30, 50), 0.4), width=max(1, int(0.03 * ppu)))
            x += step
        d.line([(x0, my), (x1, my)], fill=(110, 112, 136), width=int(0.06 * ppu))
    else:
        mx = (x0 + x1) / 2
        d.rectangle([x0, y0, mx, y1], fill=mix(c, (150, 130, 130), 0.18))
        d.rectangle([mx, y0, x1, y1], fill=shadow)
        step = 0.16 * ppu; y = y0 + step
        while y < y1:
            d.line([(x0, y), (x1, y)], fill=mix(c, (26, 30, 50), 0.4), width=max(1, int(0.03 * ppu)))
            y += step
        d.line([(mx, y0), (mx, y1)], fill=(110, 112, 136), width=int(0.06 * ppu))
    d.rectangle([x0, y0, x1, y1], outline=(28, 30, 50), width=int(0.04 * ppu))
    if rnd.random() < 0.45:     # えんとつ
        cx, cy = rnd.uniform(x0 + 0.2 * ppu, x1 - 0.4 * ppu), rnd.uniform(y0 + 0.2 * ppu, y1 - 0.4 * ppu)
        s = 0.22 * ppu
        d.rectangle([cx, cy, cx + s, cy + s], fill=(92, 60, 44), outline=(30, 24, 30), width=SS)
    if rnd.random() < 0.3:      # 窓の明かり(天窓)
        cx, cy = rnd.uniform(x0 + 0.2 * ppu, x1 - 0.4 * ppu), rnd.uniform(y0 + 0.2 * ppu, y1 - 0.4 * ppu)
        s = 0.16 * ppu
        d.rectangle([cx, cy, cx + s, cy + s * 0.8], fill=(196, 140, 70))


def ch2():
    rnd = random.Random(23)
    img = Image.new("RGB", (W * SS, H * SS), (30, 32, 52))       # 路地(暗い)
    d = ImageDraw.Draw(img)
    ppu = W * SS / (X1 - X0)
    nz = smooth_noise(rnd, 6)
    sx0, sx1 = -3.7, 3.7                                        # レンガの道のはば(盤 5 マス + 両わき)

    # 道の両わきに 家の屋根をすきまなく(大きさは ばらばら)
    for side in (-1, 1):
        xa, xb = (X0 - 0.5, sx0 - 0.55) if side < 0 else (sx1 + 0.55, X1 + 0.5)
        z = Z0 - rnd.uniform(0, 1.0)
        while z < Z1:
            h = rnd.uniform(1.2, 2.2)
            x = xa
            while x < xb:
                w = rnd.uniform(1.3, 2.6)
                gx = rnd.uniform(0.12, 0.3)
                x0, y0 = px(x + gx, z + 0.15)
                x1, y1 = px(min(x + w, xb), z + h - 0.15)
                if x1 - x0 > 0.5 * ppu:
                    roof(d, rnd, x0, y0, x1, y1, ppu)
                x += w
            z += h

    # 歯車の しるし(屋根の あいだ に 少し)
    for (gx, gz, gr) in [(-6.6, -5.0, 0.8), (6.8, 2.6, 0.7)]:
        cx, cy = px(gx, gz)
        R = gr * ppu
        teeth = 10
        poly = []
        for i in range(teeth * 4):
            a = i / (teeth * 4) * math.tau
            rr = R * (1.0 if (i % 4) in (1, 2) else 0.82)
            poly.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
        d.polygon(poly, fill=(126, 80, 48), outline=(40, 26, 24))
        d.ellipse([cx - R * 0.6, cy - R * 0.6, cx + R * 0.6, cy + R * 0.6], fill=(46, 50, 80))
        d.ellipse([cx - R * 0.2, cy - R * 0.2, cx + R * 0.2, cy + R * 0.2], fill=(126, 80, 48))

    # レンガの道:奥から手前へ まっすぐ、盤の下を通る(地図の 2 章の絵の 黄色いレンガ)
    a0, _ = px(sx0, 0)
    a1, _ = px(sx1, 0)
    d.rectangle([a0, 0, a1, H * SS], fill=(62, 46, 36))
    bw, bh = 0.62, 0.30
    z = Z0
    row = 0
    while z < Z1:
        x = sx0 - (bw / 2 if row % 2 else 0)
        while x < sx1:
            xa, ya = px(max(x, sx0), z)
            xb, yb = px(min(x + bw, sx1), z + bh)
            t = (z - Z0) / (Z1 - Z0)
            c = jitter(mix((146, 118, 78), (118, 94, 64), t), 10, rnd)    # 奥ほど 夕日で明るい
            d.rectangle([xa + 0.025 * ppu, ya + 0.025 * ppu, xb - 0.025 * ppu, yb - 0.025 * ppu], fill=c)
            x += bw
        z += bh
        row += 1
    # 道のふちの手すり(茶の線とくい)
    for sx in (sx0 - 0.22, sx1 + 0.22):
        xa, _ = px(sx, 0)
        d.line([(xa, 0), (xa, H * SS)], fill=(104, 66, 40), width=int(0.08 * ppu))
        zz = Z0
        while zz < Z1:
            _, y = px(0, zz)
            r = 0.1 * ppu
            d.ellipse([xa - r, y - r, xa + r, y + r], fill=(84, 54, 32))
            zz += 1.4

    # 全体に油絵の筆あと(下の色を少しずらして重ねる)
    src = img.copy()

    def under(x, y):
        c = src.getpixel((int(x) % (W * SS), int(y) % (H * SS)))
        n = nz.getpixel((int(x) % (W * SS), int(y) % (H * SS))) / 255.0
        return mix(c, (c[0] + 16, c[1] + 18, c[2] + 24), n * 0.5)
    strokes(img, under, rnd, 12000, (8, 16), (2, 4), lambda x, y: rnd.uniform(-0.3, 0.3), 12)

    # 奥のふちを 夕ぐれの色に
    fade = Image.new("RGB", img.size, (110, 92, 110))
    m = Image.linear_gradient("L").resize(img.size).point(lambda v: int(max(0, 255 - v * 4) * 0.5))
    return Image.composite(fade, img, m)


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    img = img.filter(ImageFilter.GaussianBlur(0.6 * SS)).resize((W, H), Image.LANCZOS)
    p = os.path.join(OUT, name)
    img.save(p, "WEBP", quality=86, method=6)
    print("書いた", os.path.normpath(p), img.size, os.path.getsize(p) // 1024, "KB")


if __name__ == "__main__":
    save(ch1(), "ground_ch1.webp")
    save(ch2(), "ground_ch2.webp")
