shader_type canvas_item;
// 戦いの盤(scripts/battle/board_view.gd の SubViewport)をドット絵として画面に出す仕上げ。
// 空の色のグラデーション・色あせ・四すみを暗く・色の段を減らして 4×4 のディザ(タイトルの世界と同じ考え)。
// 数字は scripts/battle/board_config.gd と scripts/ui/battle_theme.gd(board_view.gd が入れる)。
uniform vec3 sky_top; uniform vec3 sky_mid; uniform vec3 sky_low;
uniform float levels = 7.0;
uniform float dither = 0.6;
uniform float saturation = 0.88;
uniform float vignette = 0.45;
uniform float aspect = 2.16;
uniform float flash = 0.0;        // 敵の攻撃のときに一瞬明るく

const int BAYER[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0)); int y = int(mod(p.y, 4.0));
	return (float(BAYER[x + y * 4]) + 0.5) / 16.0 - 0.5;
}

void fragment() {
	vec2 res = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV * res);
	vec2 uv = (px + 0.5) * TEXTURE_PIXEL_SIZE;
	vec4 w = texture(TEXTURE, uv);
	vec3 sky = mix(sky_top, sky_mid, smoothstep(0.0, 0.25, uv.y));
	sky = mix(sky, sky_low, smoothstep(0.2, 0.45, uv.y));
	vec3 c = mix(sky, w.rgb, w.a);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	vec2 vd = (uv - 0.5) * vec2(aspect / 1.7778, 1.0);
	c *= 1.0 - vignette * smoothstep(0.45, 1.05, length(vd));
	c += vec3(0.25, 0.10, 0.08) * flash;
	float q = max(levels - 1.0, 1.0);
	vec3 s = sqrt(max(c, vec3(0.0)));
	s = floor(s * q + 0.5 + bayer4(px) * dither) / q;
	c = s * s;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
