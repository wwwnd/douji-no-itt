shader_type canvas_item;
// 戦いの盤(scripts/battle/board_view.gd の SubViewport)をドット絵として画面に出す仕上げ。
// 空の色のグラデーション・色あせ・四すみを暗く・色の段を減らして 4×4 のディザ(タイトルの世界と同じ考え)。
// 演出:色がもどる(勝ち。restore_*)・灯が消える(負け。fade_out)・敵の攻撃で一瞬明るく(flash)・画面のゆれ(shake_px)。
// 数字は scripts/battle/board_config.gd と scripts/ui/battle_theme.gd(battle_screen.gd・board_view.gd が入れる)。
uniform vec3 sky_top; uniform vec3 sky_mid; uniform vec3 sky_low;
uniform vec3 horizon_glow = vec3(0.0);   // 地平の夕日のにじみ(盤のうしろ)
uniform float levels = 7.0;
uniform float dither = 0.6;
uniform float saturation = 0.88;
uniform float vignette = 0.45;
uniform float aspect = 2.16;
uniform float flash = 0.0;        // 敵の攻撃のときに一瞬明るく
uniform vec2 shake_px = vec2(0.0);   // ゆれ(ドットの数)
// 色がもどる:restore_center(画面の 0〜1)から、半径 restore_r(画面の高さ = 1)の中が あざやかに・暖かく
uniform vec2 restore_center = vec2(0.5);
uniform float restore_r = 0.0;
uniform float restore_sat = 1.22;
uniform vec3 restore_warm = vec3(1.06, 1.0, 0.9);
uniform float restore_steps = 6.0;
uniform float restore_levels_add = 2.0;   // もどった所は色の段を足す
uniform float fade_out = 0.0;
// 色のトーン(作者 2026-12-14「あせても 色は 深く 濁って 濃く・全体は 少し 明るく/もどると 原色のように 明るく」)
uniform float exposure = 1.0;       // 全体の明るさ
uniform float gamma = 1.0;          // < 1 で 暗い所を 持ち上げる
uniform vec3 mud = vec3(1.0);       // あせた所に かける 濁りの色(1 = なし)
uniform float restore_gain = 1.0;   // もどった所の 明るさ     // 負け:色が ぬけて 暗くなる(0〜1)

const int BAYER[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0)); int y = int(mod(p.y, 4.0));
	return (float(BAYER[x + y * 4]) + 0.5) / 16.0 - 0.5;
}

void fragment() {
	vec2 res = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * res);
	vec2 uv = (px + 0.5 + floor(shake_px)) * TEXTURE_PIXEL_SIZE;
	vec4 w = texture(TEXTURE, uv);
	vec3 sky = mix(sky_top, sky_mid, smoothstep(0.0, 0.25, uv.y));
	sky = mix(sky, sky_low, smoothstep(0.2, 0.45, uv.y));
	sky += horizon_glow * exp(-pow((uv.y - 0.36) * 9.0, 2.0)) * (1.0 - 0.6 * abs(uv.x - 0.5));
	vec3 c = mix(sky, w.rgb, w.a);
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
	if (levels > 0.0) {   // levels = 0:色の段を切らない(作者 2026-12-15「色数は縛らなくていい」)
		float q = max(levels + restore_levels_add * inside - 1.0, 1.0);
		vec3 s = sqrt(max(c, vec3(0.0)));
		s = floor(s * q + 0.5 + bayer4(px) * dither) / q;
		c = s * s;
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
