shader_type spatial;
// タイトルの小さな世界の物(HAKO の GLB)の色と陰。色は GLB の点の色(COLOR)だけ。陰は HAKO と同じ段(bands)にする。
// 光る所(ランタンの火 = 明るい暖色・影ねずみの目 = 明るい青)は glow_gain > 0 の物だけ光る。boot/title_world.gd が使う。
render_mode cull_disabled, specular_disabled;
uniform float bands = 4.0;
uniform float glow_gain = 0.0;

varying float v_glow;

void vertex() {
	vec3 c = COLOR.rgb;
	float fire = step(0.9, c.r) * step(0.6, c.g);             // ランタンの火
	float eye = step(0.65, c.b) * step(c.r + 0.2, c.b);        // 影ねずみの目
	v_glow = max(fire, eye * 0.6);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * v_glow * glow_gain;
	if (glow_gain <= 0.0) ALBEDO *= 1.0 - 0.6 * v_glow;          // 光らせない物の火は消えている(街灯)
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	d = floor(d * bands + 0.5) / bands;
	DIFFUSE_LIGHT += d * LIGHT_COLOR / PI;
}
