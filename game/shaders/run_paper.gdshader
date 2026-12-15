shader_type canvas_item;
// 地図・ごほうび・店などの下地(作者 2026-12-15「ごほうびの背景が真っ暗。紙っぽいテクスチャだけでも」)。
// 暗い古紙:大きなむら+横に流れる繊維+細かい粒+四隅を少し沈める。動かない(1 回だけ描けば足りる重さ)。
// 色は battle_theme.gd の C_RUN_PAPER_*(字の差は明るい方の色ではかる)。
uniform vec4 dark : source_color = vec4(0.07, 0.06, 0.07, 1.0);
uniform vec4 light : source_color = vec4(0.17, 0.14, 0.11, 1.0);
uniform float aspect = 1.7778;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * vnoise(p); p *= 2.03; a *= 0.5; }
	return v;
}
void fragment() {
	vec2 p = UV * vec2(aspect, 1.0);
	float blot = fbm(p * 3.0);                                  // 大きなむら
	float fiber = vnoise(vec2(p.x * 9.0, p.y * 140.0));         // 横に流れる繊維
	float grain = hash(floor(FRAGCOORD.xy * 0.5));              // 細かい粒
	float t = 0.55 * blot + 0.25 * fiber + 0.20 * grain;
	vec2 d = (UV - 0.5) * vec2(aspect / 1.7778, 1.0);
	float vig = smoothstep(0.85, 0.25, length(d));              // 四隅を少し沈める
	vec3 c = mix(dark.rgb, light.rgb, clamp(t * (0.55 + 0.45 * vig), 0.0, 1.0));
	COLOR = vec4(c, 1.0);
}
