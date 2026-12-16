shader_type spatial;
// タイトルの小さな世界の物(HAKO の GLB)の色と陰。色は GLB の点の色(COLOR)だけ。陰は HAKO と同じ段(bands)にする。
// 光る所(ランタンの火 = 明るい暖色・影ねずみの目 = 明るい青)は glow_gain > 0 の物だけ光る。boot/title_world.gd が使う。
render_mode cull_disabled, specular_disabled;
uniform float bands = 4.0;
uniform float glow_gain = 0.0;
uniform float sat = 1.0;          // 題字:0 = 灰色・1 = 色がもどった(ほかの物は 1 のまま)
uniform float grey_k = 0.62;      // 灰色のときの明るさ
uniform float emit = 0.0;         // 題字の & の灯(0〜)
uniform float sat_boost = 1.0;    // 題字:先に あざやかにしておく倍(仕上げの色あせ SATURATION を打ち消す。題名のまわりの光 TITLE_GLOW を消しても 字は色のまま)
uniform float self_light = 0.0;   // 題字:日が うしろでも 字の色が 読めるように、自分の色で 少し 光る

varying float v_glow;

void vertex() {
	vec3 c = COLOR.rgb;
	float fire = step(0.9, c.r) * step(0.6, c.g);             // ランタンの火
	float eye = step(0.65, c.b) * step(c.r + 0.2, c.b);        // 影ねずみの目
	v_glow = max(fire, eye * 0.6);
}

void fragment() {
	float lum = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
	vec3 cc = max(mix(vec3(lum), COLOR.rgb, sat_boost), vec3(0.0));
	ALBEDO = mix(vec3(lum * grey_k) * vec3(0.92, 0.94, 1.0), cc, sat);
	EMISSION = COLOR.rgb * (v_glow * glow_gain + emit) + ALBEDO * self_light;
	if (glow_gain <= 0.0) ALBEDO *= 1.0 - 0.6 * v_glow;          // 光らせない物の火は消えている(街灯)
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	if (bands > 0.0) d = floor(d * bands + 0.5) / bands;   // bands = 0:段にしない(なめらかな陰。作者 2026-12-15「色の段差が出過ぎ」)
	DIFFUSE_LIGHT += d * LIGHT_COLOR / PI;
}
