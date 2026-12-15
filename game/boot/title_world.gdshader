shader_type canvas_item;
// タイトルの小さな世界(boot/title_world.gd の SubViewport)を、ドット絵として画面に出す仕上げ。
// 空の色のグラデーション(画像なし)・色あせ・まん中を暗く空ける・ランタンのにじみ・大きな波紋・出る消える、
// 最後に「色の段を減らす + 4×4 の決まった模様のディザ」で 256 色に寄せる。数字は boot/title_world_config.gd(ambience.gd が入れる)。
uniform float fade = 0.0;
uniform float aspect = 1.7778;
uniform vec3 sky_top; uniform vec3 sky_mid; uniform vec3 sky_low;
uniform float horizon_y = 0.40;
uniform float levels = 6.0;
uniform float dither = 1.0;
uniform float saturation = 0.82;
uniform float vignette = 0.55;
uniform float center_dark = 0.35;
uniform vec2 halo_uv = vec2(-1.0);
uniform vec3 halo_color = vec3(1.0, 0.6, 0.25);
uniform float halo_size = 0.05;
uniform float halo_strength = 0.55;
uniform float pulse = 0.0;
uniform float big_age = -1.0;
uniform vec2 big_c = vec2(0.5, 0.4);
// 案 A(作者 2026-12-14):世界は色あせ、ランタンのまわりだけ色。ランタンから ゆっくり 色の波が 広がっては 消える(点滅なし)。題名のまわりも色
uniform float sat_near = 1.15;        // ランタンのまわりの あざやかさ(saturation = まわりの外)
uniform float color_r = 0.22;         // 色のある円の半径(画面の高さに対して)
uniform float color_soft = 0.12;      // 円のふちの ぼかし
uniform float wave_sec = 10.0;        // 色の波が 出る間(秒)
uniform float wave_speed = 0.11;      // 波の 広がる速さ(画面の高さ / 秒)
uniform float wave_w = 0.22;          // 波の はば
uniform float wave_k = 0.7;           // 波の所の 色の もどり(0〜1)
uniform vec2 title_c = vec2(0.5, 0.35);
uniform vec2 title_box = vec2(0.45, 0.11); // 題名のまわりの 色の 楕円(横・縦の半分)
uniform float title_on = 0.0;
// 色のトーン(作者 2026-12-14「あせても 色は 深く 濁って 濃く・全体は 少し 明るく/もどると 原色のように 明るく」)
uniform float exposure = 1.0;
uniform float gamma = 1.0;
uniform vec3 mud = vec3(1.0);
// 上にかぶせる うす暗さ(前は画面の大きさの ColorRect を重ねていた。ここ = ドットの大きさで 1 回に まとめた。boot/ambience.gd の set_dim・set_veil)
uniform float dim = 0.0;              // まん中が濃く 外へうすい暗さ(タイトルの字のうしろ。shaders/quit_veil.gdshader と同じ形)のまん中の濃さ
uniform float dim_size = 0.62;
uniform vec4 veil = vec4(0.0);        // 全体に 1 色の うす暗さ(部屋の画面。色と濃さ)
uniform float near_gain = 1.0;      // 色のある所(ランタンのまわり・題名)の 明るさ

const int BAYER[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};   // 4×4 の決まった模様(0〜15)

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0)); int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	return (float(BAYER[i]) + 0.5) / 16.0 - 0.5;
}

float ring(float d, float r, float w) { return exp(-pow((d - r) / w, 2.0)); }

void fragment() {
	vec2 px_size = TEXTURE_PIXEL_SIZE;
	vec2 res = 1.0 / px_size;
	vec2 px = floor(UV * res);                 // ドットの番地
	vec2 uv = (px + 0.5) * px_size;            // ドットのまん中(最近点)
	// 大きな波紋(タイトルが浮かぶとき):輪のところだけドットを少しずらす
	float rg = 0.0;
	if (big_age >= 0.0) {
		vec2 d = (uv - big_c) * vec2(aspect, 1.0);
		float dl = length(d);
		for (int k = 0; k < 2; k++) {
			float a = big_age - float(k) * 0.7;
			if (a > 0.0) {
				float r = ring(dl, a * 0.32, 0.035 + a * 0.01) * exp(-a * 0.55);
				rg += r;
				uv -= normalize(d + 1e-5) / vec2(aspect, 1.0) * r * 0.012;
			}
		}
		uv = (floor(uv * res) + 0.5) * px_size;
	}
	vec4 w = texture(TEXTURE, uv);
	// 空:上 → まん中 → 地平の色だけのグラデーション
	float y = uv.y;
	vec3 sky = mix(sky_top, sky_mid, smoothstep(0.0, horizon_y * 0.7, y));
	sky = mix(sky, sky_low, smoothstep(horizon_y * 0.55, horizon_y, y));
	vec3 c = mix(sky, w.rgb, w.a);
	// 色あせ
	c = pow(max(c * exposure, vec3(0.0)), vec3(gamma));
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float col = 0.0;
	if (halo_uv.x >= 0.0) {
		float hd = length((uv - halo_uv) * vec2(aspect, 1.0));
		col = 1.0 - smoothstep(color_r, color_r + color_soft, hd);
		float a = mod(TIME, wave_sec) * wave_speed;           // 波の いまの 半径
		float fadew = 1.0 - smoothstep(0.0, wave_sec * wave_speed, a);   // 遠くへ 行くほど うすく
		col = max(col, wave_k * fadew * exp(-pow((hd - a) / wave_w, 2.0)));
	}
	vec2 td = (uv - title_c) * vec2(aspect, 1.0) / (title_box * vec2(aspect, 1.0));
	col = max(col, title_on * (1.0 - smoothstep(0.7, 1.0, length(td))));
	c = mix(vec3(l), c, mix(saturation, sat_near, col));
	c *= mix(mud, vec3(near_gain), col);
	// ランタンのにじみ(拍で少し強く)
	if (halo_uv.x >= 0.0) {
		vec2 hd = (uv - halo_uv) * vec2(aspect, 1.0);
		float h = exp(-dot(hd, hd) / (halo_size * halo_size));
		c += halo_color * h * halo_strength * (1.0 + 0.25 * pulse);
	}
	// 題名とメニューの所(まん中の縦の帯・上寄り)を暗く空ける・四すみを暗く
	vec2 cd = (uv - vec2(0.5, 0.52)) * vec2(aspect * 1.1, 0.75);
	c *= 1.0 - center_dark * exp(-dot(cd, cd) / 0.10);
	vec2 vd = (uv - 0.5) * vec2(aspect / 1.7778, 1.0);
	c *= 1.0 - vignette * smoothstep(0.35, 0.95, length(vd));
	c += vec3(0.06, 0.07, 0.10) * rg;            // 波紋の輪をうすく光らせる
	c *= fade;
	// 256 色に寄せる:色の段を減らす + 4×4 のディザ(ドット 1 つずつ)
	// (暗い所の段を細かくするため、平方根の上で段を切ってから戻す)
	float q = max(levels - 1.0, 1.0);
	vec3 s = sqrt(max(c, vec3(0.0)));
	s = floor(s * q + 0.5 + bayer4(px) * dither) / q;
	c = s * s;
	vec2 dd = ((px + 0.5) * px_size - 0.5) * vec2(aspect, 1.0) * vec2(0.72, 1.0);   // ドットのまん中で(1 ドットの中は同じ色)
	c *= 1.0 - dim * exp(-dot(dd, dd) / (dim_size * dim_size));
	c = mix(c, veil.rgb, veil.a);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
