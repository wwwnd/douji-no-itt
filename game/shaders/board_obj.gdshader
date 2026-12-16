shader_type spatial;
// 戦いの盤の物(HAKO の GLB)の色と陰。boot/title_world_obj.gdshader と同じ考え(色 = 点の色・陰は段)に、
// 盤の外のマスを暗くする tint・ふちの光(逆光の夕日が輪郭に当たる)・当たったときの一瞬の明るさ を足した物
// (入口 boot/ の物は変えないので、こちらに写した)。数字は scripts/battle/board_config.gd。
render_mode cull_disabled, specular_disabled;
uniform float bands = 4.0;
uniform float glow_gain = 0.0;
uniform vec3 tint = vec3(1.0);
uniform float sat = 1.0;
uniform vec3 lift = vec3(0.0);        // いちばん暗い色を持ち上げる(人形・敵。黒くつぶさない)              // あざやかさ(盤のマスは うすく)
uniform vec3 rim_color = vec3(0.0);   // 0 なら ふちの光なし(マス・景色)
uniform float rim_power = 2.6;
uniform float hit = 0.0;              // 当たった瞬間 1 → 0(紙の色へ明るく)
uniform vec3 hit_color = vec3(0.98, 0.92, 0.80);
uniform float flat_shade = 0.0;       // マス:1 で点の色の むらを消して 面ごとに 1 色(上の面 flat_top・ふち flat_side。作者 2026-12-15「両方とも平らに」)
uniform vec3 flat_top = vec3(0.5);
uniform vec3 flat_side = vec3(0.5);

varying float v_glow;

void vertex() {
	vec3 c = COLOR.rgb;
	float fire = step(0.9, c.r) * step(0.6, c.g);
	float eye = step(0.65, c.b) * step(c.r + 0.2, c.b);
	v_glow = max(fire, eye * 0.6);
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (flat_shade > 0.0) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		base = mix(base, wn.y > 0.7 ? flat_top : flat_side, flat_shade);
	}
	base = mix(vec3(dot(base, vec3(0.299, 0.587, 0.114))), base, sat);
	base = base + (vec3(1.0) - base) * lift;
	ALBEDO = base * tint;
	EMISSION = COLOR.rgb * v_glow * glow_gain;
	if (glow_gain <= 0.0) ALBEDO *= 1.0 - 0.6 * v_glow;
	// ふちの光:面がカメラから横を向くほど強い。段にして(2 段)ドット絵の陰にそろえる
	float f = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), rim_power);
	f = floor(f * 2.0 + 0.35) / 2.0;
	EMISSION += rim_color * f;
	ALBEDO = mix(ALBEDO, hit_color, hit);
	EMISSION += hit_color * hit * 0.6;
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	if (bands > 0.0) d = floor(d * bands + 0.5) / bands;   // bands = 0:段にしない(なめらかな陰。作者 2026-12-15「色の段差が出過ぎ」)
	DIFFUSE_LIGHT += d * LIGHT_COLOR / PI;
}
