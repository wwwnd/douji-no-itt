shader_type spatial;
// UI の素材を撮る(tools/bake_ui.gd):HAKO の点の色 + 4 段の陰。縫い目(紙の色の点)だけ 状態の色に かえる
// 撮った絵は 色の空間を 変えずに 保存されるので、ここで 作者の 色(sRGB)に もどしてから 陰を つける
render_mode unshaded, cull_disabled;
uniform vec3 tint = vec3(1.0);
uniform float gain = 1.0;
uniform float sat = 1.0;
uniform vec3 stitch = vec3(-1.0);     // < 0 なら そのまま
uniform float bands = 4.0;
uniform vec3 light_dir = vec3(-0.45, 0.55, 0.7);   // 左上の 前から(ランタン)
uniform vec3 light_col = vec3(1.0, 0.93, 0.82);
uniform float ambient = 0.78;
uniform float diffuse = 0.32;

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	bool paper = lum > 0.62 && c.r > c.b + 0.06;
	if (paper && stitch.x >= 0.0) c = stitch;
	c = mix(vec3(lum), c, sat) * tint * gain;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = clamp(dot(n, normalize(light_dir)), 0.0, 1.0);
	d = floor(d * bands + 0.5) / bands;
	ALBEDO = c * (ambient + diffuse * d * light_col);
}
