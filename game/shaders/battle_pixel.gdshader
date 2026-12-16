shader_type canvas_item;
// 戦いの盤(scripts/battle/board_view.gd の SubViewport)を画面に出す仕上げ(ドット絵の加工はしない)。
// 空の色のグラデーション・色あせ・四すみを暗く(タイトルの世界と同じ考え)。
// 演出:色がもどる(勝ち。restore_*)・灯が消える(負け。fade_out)・敵の攻撃で一瞬明るく(flash)・画面のゆれ(shake)。
// 数字は scripts/battle/board_config.gd と scripts/ui/battle_theme.gd(battle_screen.gd・board_view.gd が入れる)。
uniform vec3 sky_top; uniform vec3 sky_mid; uniform vec3 sky_low;
uniform vec3 horizon_glow = vec3(0.0);   // 地平の夕日のにじみ(盤のうしろ)
uniform float saturation = 0.88;
uniform float vignette = 0.45;
uniform float aspect = 2.16;
uniform float flash = 0.0;        // 敵の攻撃のときに一瞬明るく
uniform vec2 shake = vec2(0.0);   // ゆれ(画面の 0〜1)
// 色がもどる:restore_center(画面の 0〜1)から、半径 restore_r(画面の高さ = 1)の中が あざやかに・暖かく
uniform vec2 restore_center = vec2(0.5);
uniform float restore_r = 0.0;
uniform float restore_sat = 1.22;
uniform vec3 restore_warm = vec3(1.06, 1.0, 0.9);
uniform float restore_steps = 6.0;
uniform float fade_out = 0.0;
// 色のトーン(作者 2026-12-14「あせても 色は 深く 濁って 濃く・全体は 少し 明るく/もどると 原色のように 明るく」)
uniform float exposure = 1.0;       // 全体の明るさ
uniform float gamma = 1.0;          // < 1 で 暗い所を 持ち上げる
uniform vec3 mud = vec3(1.0);       // あせた所に かける 濁りの色(1 = なし)
uniform float restore_gain = 1.0;   // もどった所の 明るさ     // 負け:色が ぬけて 暗くなる(0〜1)
// 印象派の筆(作者 2026-12-16「世界の全体は印象派みたいな感じ」)。0 = なし。数字は board_config.gd の PAINT_*
uniform float paint = 0.0;            // 筆のかかり方(0〜1)
uniform float brush_px = 10.0;        // 大きい筆の太さ(盤の絵の点)
uniform float brush_len = 2.4;        // 筆の長さ ÷ 太さ
uniform float brush_fine = 0.45;      // 細かい所(顔・縁)で使う小さい筆の大きさ(大きい筆の何倍)
uniform float brush_jitter = 0.07;    // 筆ごとの色のゆらぎ(となりに ちがう色を置く「筆触分割」)
uniform float brush_keep = 0.55;      // 形の境目で もとの絵を残す強さ(人形・敵・字が読めるように)
uniform vec3 paint_shadow = vec3(0.92, 0.95, 1.10);   // 暗い所は青むらさきへ
uniform vec3 paint_light = vec3(1.06, 1.02, 0.94);    // 明るい所は暖かく

vec3 scene(sampler2D tex, vec2 uv) {
	vec4 w = texture(tex, uv);
	vec3 sky = mix(sky_top, sky_mid, smoothstep(0.0, 0.25, uv.y));
	sky = mix(sky, sky_low, smoothstep(0.2, 0.45, uv.y));
	sky += horizon_glow * exp(-pow((uv.y - 0.36) * 9.0, 2.0)) * (1.0 - 0.6 * abs(uv.x - 0.5));
	return mix(sky, w.rgb, w.a);
}

vec2 hash22(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = hash22(i).x; float b = hash22(i + vec2(1.0, 0.0)).x;
	float c = hash22(i + vec2(0.0, 1.0)).x; float d = hash22(i + vec2(1.0, 1.0)).x;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 1 本の筆:画面を 細長い筆の形の区画に分け(向きは ゆるく流れる)、区画のまん中の色で ぬる。
// out_id = 筆の番号(色のゆらぎ用)、out_t = 筆の中の位置(毛のすじ用)
vec3 stroke(sampler2D tex, vec2 uv, vec2 px, float size, float layer, out vec2 out_id, out vec2 out_t) {
	vec2 p = uv / px;
	float a = 0.35 + 1.1 * (vnoise(p / 260.0 + layer * 5.3) - 0.5) + 0.25 * sin(p.y / 90.0);
	vec2 ax = vec2(cos(a), sin(a)); vec2 ay = vec2(-ax.y, ax.x);
	vec2 q = vec2(dot(p, ax) / brush_len, dot(p, ay)) / size;
	vec2 cell = floor(q);
	float best = 1e9; vec2 seed = q; vec2 id = cell;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 s = c + 0.15 + 0.7 * hash22(c + layer * 17.0);
			vec2 d = q - s;
			float dd = dot(d, d) * (0.8 + 0.4 * hash22(c * 1.7).x);
			if (dd < best) { best = dd; seed = s; id = c; }
		}
	}
	out_id = id; out_t = q - seed;
	vec2 sp = seed * size; sp.x *= brush_len;
	vec2 spx = ax * sp.x + ay * sp.y;
	return scene(tex, spx * px);
}

vec3 painted(sampler2D tex, vec2 uv, vec2 px, vec3 orig) {
	vec2 id; vec2 t;
	vec3 big = stroke(tex, uv, px, brush_px, 0.0, id, t);
	vec2 id2; vec2 t2;
	vec3 fine = stroke(tex, uv, px, brush_px * brush_fine, 1.0, id2, t2);
	// 細かい所(大きい筆では形が消える所)は 小さい筆、さらに境目は もとの絵を残す
	float dbig = length(big - orig);
	float use_fine = smoothstep(0.04, 0.12, dbig);
	vec3 c = mix(big, fine, use_fine);
	vec2 rid = mix(id, id2 + 91.0, use_fine);
	vec2 rt = mix(t, t2, use_fine);
	c = mix(c, orig, smoothstep(0.10, 0.30, length(fine - orig)) * brush_keep);
	// 筆触分割:筆ごとに 色を少し ずらす(明るさ と 暖かい/冷たい色み)
	vec2 h = hash22(rid * 3.1) - 0.5;
	c *= 1.0 + brush_jitter * vec3(h.x + h.y, h.x, h.x - h.y);
	// 筆の形が見えるように:筆のまん中を少し明るく・ふちを少し暗く。毛のすじは うすく
	float e = length(rt * vec2(1.0, 1.6));
	c *= 1.03 - 0.09 * smoothstep(0.15, 0.6, e);
	float bristle = vnoise(vec2(rt.x * 1.5, rt.y * 9.0) + rid * 7.0);
	c *= 0.98 + 0.04 * bristle;
	// 画布の目
	vec2 p = uv / px;
	c *= 0.975 + 0.05 * vnoise(p * 0.9) * vnoise(p.yx * 0.6 + 3.0);
	// 暗い所は青むらさき・明るい所は暖かく(影に色がある印象派の光)
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c *= mix(paint_shadow, paint_light, smoothstep(0.15, 0.75, l));
	return c;
}

void fragment() {
	vec2 uv = UV + shake;
	vec3 c = scene(TEXTURE, uv);
	if (paint > 0.0) { c = mix(c, painted(TEXTURE, uv, TEXTURE_PIXEL_SIZE, c), paint); }
	// 色がもどる輪:段々に(restore_steps 段)。輪のふちに 1 段明るい線
	vec2 d = (uv - restore_center) * vec2(aspect, 1.0);
	float rr = length(d);
	float inside = 0.0;
	float edge = 0.0;
	if (restore_r > 0.0) {
		float k = clamp(1.0 - rr / restore_r, 0.0, 1.0);
		inside = ceil(k * restore_steps) / restore_steps;
		inside = clamp(inside * 1.6, 0.0, 1.0);
		edge = step(abs(rr - restore_r), 0.012) * (1.0 - smoothstep(0.6, 1.4, restore_r));
	}
	c = pow(max(c * exposure, vec3(0.0)), vec3(gamma));
	float sat = mix(saturation, restore_sat, inside) * (1.0 - fade_out);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	c *= mix(mud, restore_warm * restore_gain, inside);
	c += vec3(0.30, 0.20, 0.10) * edge;
	vec2 vd = (uv - 0.5) * vec2(aspect / 1.7778, 1.0);
	float vig = vignette + 0.5 * fade_out;
	c *= 1.0 - vig * smoothstep(0.45 - 0.3 * fade_out, 1.05, length(vd));
	c *= 1.0 - 0.35 * fade_out;
	c += vec3(0.25, 0.10, 0.08) * flash;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
