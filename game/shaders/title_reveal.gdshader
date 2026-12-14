shader_type canvas_item;
// タイトルの名前が、波紋といっしょに浮かび上がる(作者 2026-12-03「ゆっくりタイトルが波紋とともに浮かび上がって」)。
// 名前を SubViewport に描き、その絵をここでゆがませる。prog = 0 → 1 で、まん中から輪が広がり、輪の内側から字が出てくる。
// なじませる(作者 2026-12-03「タイトルにオーバーレイをかけて背景や波紋がなじむように。少しざらついたテクスチャーも」):
//   うしろの画面(背景と波紋)をオーバーレイで重ね、明るさも映りこませる → 波紋が通ると字の明るさもゆれる。
//   ざらつき:動かない細かい粒(紙や石の目)で、字の色をまだらにし、ふちを少しだけ欠けさせる。線や境目は作らない。
uniform float prog = 0.0;
uniform float aspect = 5.0;      // 絵の横 / たて
uniform float blend = 0.55;      // オーバーレイの強さ
uniform float grain = 1.0;       // ざらつきの強さ
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 overlay(vec3 b, vec3 s) {
	return mix(2.0 * b * s, 1.0 - 2.0 * (1.0 - b) * (1.0 - s), step(0.5, b));
}

void fragment() {
	vec2 uv = UV;
	vec2 d = (uv - 0.5) * vec2(aspect, 1.0);
	float r = sqrt(dot(d, d) + 0.0004);
	float front = prog * (aspect * 0.5 + 0.35);
	float x = r - front;
	float ring = exp(-x * x / 0.035) * (1.0 - smoothstep(0.7, 1.0, prog));
	float wob = sin(r * 9.0 - TIME * 1.3) * 0.0025 * (1.0 - 0.6 * prog);
	vec2 off = (d / r) * (ring * 0.05 + wob) / vec2(aspect, 1.0);
	vec4 c = texture(TEXTURE, uv - off);
	float inside = 1.0 - smoothstep(front - 0.35, front + 0.05, r);
	c.a *= inside * smoothstep(0.0, 0.25, prog);

	// うしろの画面(背景・波紋)。すこしぼかして拾う
	vec3 bg = textureLod(screen_tex, SCREEN_UV, 1.5).rgb;
	float lum = dot(bg, vec3(0.299, 0.587, 0.114));
	vec3 lit = c.rgb * (0.72 + 1.6 * lum);                       // 背景が明るい所・波紋の光が通る所で字も明るく
	vec3 ov = overlay(clamp(bg * 2.2, 0.0, 1.0), c.rgb);          // 背景の色と模様が字にしみこむ
	vec3 col = mix(lit, ov, blend);

	// ざらつき(動かない粒:大きいまだら+細かい目)
	vec2 g = uv * vec2(aspect, 1.0);
	float mott = noise(g * 9.0) * 0.6 + noise(g * 23.0) * 0.4;
	float fine = hash(floor(g * 220.0));
	float gr = mott * 0.7 + fine * 0.3;
	col *= mix(1.0, 0.72 + 0.5 * gr, grain);
	c.a *= mix(1.0, smoothstep(0.08, 0.42, gr + c.a * 0.55 - 0.2), grain);   // 字のふちの薄い所ほど少し欠ける

	col += vec3(0.25, 0.22, 0.18) * ring * c.a * 0.6;
	COLOR = vec4(col, c.a);
}
