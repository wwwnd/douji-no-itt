shader_type spatial;
// 戦いの盤の物(HAKO の GLB)の色と陰。boot/title_world_obj.gdshader と同じ考え(色 = 点の色・陰は段)に、
// 盤の外のマスを暗くする tint を足した物(入口 boot/ の物は変えないので、こちらに写した)。
render_mode cull_disabled, specular_disabled;
uniform float bands = 4.0;
uniform float glow_gain = 0.0;
uniform vec3 tint = vec3(1.0);

varying float v_glow;

void vertex() {
	vec3 c = COLOR.rgb;
	float fire = step(0.9, c.r) * step(0.6, c.g);
	float eye = step(0.65, c.b) * step(c.r + 0.2, c.b);
	v_glow = max(fire, eye * 0.6);
}

void fragment() {
	ALBEDO = COLOR.rgb * tint;
	EMISSION = COLOR.rgb * v_glow * glow_gain;
	if (glow_gain <= 0.0) ALBEDO *= 1.0 - 0.6 * v_glow;
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	d = floor(d * bands + 0.5) / bands;
	DIFFUSE_LIGHT += d * LIGHT_COLOR / PI;
}
