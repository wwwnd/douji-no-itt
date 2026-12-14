shader_type canvas_item;
// Loading 画面の背景(2026-12-03 作者「ダークで、AI でできる範囲のいびつで禍々しい空気」・案 A = AI の絵+計算のゆらぎ)。
// 絵(tex_a / tex_b)を、ゆっくり流れるゆがみ・息づかい・脈・下で何かが動くふくらみ・霧で動かす。つなぎ目がない。
// 絵がまだ無いとき(has_tex = 0)は、計算だけの暗い血管のような模様を出す。
// 色:ほぼ黒・乾いた血の赤・骨の白を少し。紫や青の光は使わない(AI 感として避けるもの)。
uniform sampler2D tex_a : filter_linear, repeat_disable;
uniform sampler2D tex_b : filter_linear, repeat_disable;
uniform float mix_ab = 0.0;        // 絵 a → b の入れかわり(0〜1)
uniform float has_tex = 0.0;
uniform vec2 cover = vec2(1.0);    // 画面いっぱいに切りぬくための倍率(script が窓の形から計算)
uniform float aspect = 1.7778;
uniform float strength = 1.0;      // ゆがみの強さ
uniform float beat_len = 1.7;      // 脈 1 回の秒数
uniform float dark = 0.8;          // 全体の明るさ
uniform float fade = 1.0;          // 出る・消える(0〜1。ambience.gd が動かす)
uniform float big_age = -1.0;     // タイトルが浮かぶときの大きな波紋(秒。0 より下ならなし)
uniform vec2 big_c = vec2(0.5, 0.4);   // その中心(画面の 0〜1)
// 色(boot/opening_config.gd の BG_… から ambience.gd が入れる。はじめの値は RELIQUIAE 版と同じ)
uniform vec3 c_pulse = vec3(0.30, 0.02, 0.012);       // 脈のたびに、赤みの強い所に足す光
uniform vec3 c_fog = vec3(0.05, 0.04, 0.042);         // 霧
uniform vec3 c_shine = vec3(0.20, 0.17, 0.15);        // 表面のつや
uniform vec3 c_notex_base = vec3(0.022, 0.013, 0.015);   // 絵が無いときの模様:下地
uniform vec3 c_notex_vein = vec3(0.42, 0.035, 0.03);     // すじ
uniform vec3 c_notex_haze = vec3(0.07, 0.008, 0.008);    // もや
uniform float beat_t = -1.0;       // 環境音の再生位置(秒)。脈と息づかいを音に合わせる。0 より下なら TIME を使う

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5; float s = 0.0;
	for (int i = 0; i < 5; i++) { s += a * noise(p); p = p * 2.03 + vec2(17.1, 9.3); a *= 0.5; }
	return s;
}
// ゆがみ用:粗い 3 段だけ(細かい段を入れると、線がちりちりして「境目」に見える・2026-12-03 作者)
float fbm3(vec2 p) {
	float a = 0.5; float s = 0.0;
	for (int i = 0; i < 3; i++) { s += a * noise(p); p = p * 1.97 + vec2(17.1, 9.3); a *= 0.5; }
	return s / 0.875;
}

// 透明なかたまりの表面の高さ(0 あたり〜1 ほど)。p = 画面(縦 1)・t = 時間・tb = 音に合わせた時間
float surf(vec2 p, float t, float tb) {
	float h = 0.0;
	// タイトルが浮かぶときの大きな波紋(ねっとり・ゆっくり広がって止まる。輪は 2 本)
	if (big_age > 0.0) {
		vec2 bd = p - (big_c - 0.5) * vec2(aspect, 1.0);
		float br = sqrt(dot(bd, bd) + 0.002);
		for (int j = 0; j < 2; j++) {
			float ag = big_age - float(j) * 0.9;
			if (ag <= 0.0) continue;
			float front = 0.95 * (1.0 - exp(-ag * 0.45));
			float wd = 0.07 + 0.05 * front;
			float x = br - front;
			float amp = (j == 0 ? 0.075 : 0.045) * exp(-ag * 0.32) * smoothstep(0.0, 0.6, ag);
			h += amp * (exp(-x * x / (wd * wd)) - 0.45 * exp(-pow((x + 1.7 * wd) / (1.4 * wd), 2.0)));
		}
		h -= 0.05 * exp(-br * br / 0.03) * exp(-big_age * 0.5) * smoothstep(0.0, 0.5, big_age);
	}
	// ゆっくりただよう、やわらかいかたまり 4 つ(形は楕円がゆっくり回る)
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		vec2 c = vec2(sin(t * (0.045 + 0.013 * fi) + fi * 2.1) * 0.62, cos(t * (0.037 + 0.011 * fi) + fi * 1.7) * 0.32);
		float an = t * 0.05 * (fi - 1.5) + fi;
		vec2 d = p - c;
		d = vec2(cos(an) * d.x - sin(an) * d.y, sin(an) * d.x + cos(an) * d.y) * vec2(1.0, 1.6 + 0.4 * sin(t * 0.07 + fi));
		h += (0.6 + 0.25 * sin(t * 0.13 + fi * 3.0)) * exp(-dot(d, d) * (1.8 + 0.35 * fi));
	}
	// 表面のゆるい波(長い波長だけ)
	h += 0.10 * sin(p.x * 3.1 + t * 0.12 + sin(p.y * 2.3 + t * 0.08))
	   + 0.08 * sin(p.y * 3.7 - t * 0.10 + sin(p.x * 1.9 - t * 0.07));
	// 心臓の音ごとに広がる波紋(2026-12-03 作者「ちょっと太くて早い。もっとねっとりした液体の波紋」)
	//   → 細い 1 本のふち(山)+うしろの小さなくぼみ。はじめだけ少し速く、粘りで急にゆっくりになり、止まりかけながら消える(3 回分が重なる)。
	float n = floor(tb / beat_len);
	for (int k = 0; k < 3; k++) {
		float nk = n - float(k);
		float ago = tb - nk * beat_len - 0.08 * beat_len;
		if (ago <= 0.0) continue;
		vec2 rc = vec2(sin(nk * 12.9898) * 0.5, cos(nk * 78.233) * 0.25);
		vec2 dr = p - rc;
		float r = sqrt(dot(dr, dr) + 0.0016);   // まん中でとがらない(点が出ない)
		float front = 0.34 * (1.0 - exp(-ago * 0.85));          // 粘りで止まっていく
		float wd = 0.055 + 0.03 * front;                        // ふちの太さ(細め)
		float x = r - front;
		float amp = 0.05 * exp(-ago * 0.5) * smoothstep(0.0, 0.5, ago);
		h += amp * (exp(-x * x / (wd * wd)) - 0.45 * exp(-pow((x + 1.7 * wd) / (1.4 * wd), 2.0)));
		h -= 0.035 * exp(-r * r / 0.012) * exp(-ago * 0.9) * smoothstep(0.0, 0.3, ago);   // 落ちた所のくぼみがゆっくり埋まる
	}
	return h;
}

void fragment() {
	vec2 uv = UV;
	vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
	float t = TIME;
	// 脈(どくん・どく)と息づかい
	float tb = beat_t >= 0.0 ? beat_t : t;
	float ph = fract(tb / beat_len);
	float beat = exp(-pow((ph - 0.08) / 0.045, 2.0)) + 0.6 * exp(-pow((ph - 0.30) / 0.06, 2.0));
	float breath = sin(tb * 6.2831853 / (beat_len * 8.0)) * 0.5 + 0.5;   // 息づかい 1 回 = 脈 8 回(音の輪 68 秒 = 5 回)
	// 2026-12-03 作者 2 回目「線を境に絵がずれて見える。線ではなく、3D の透明の立体が動くことで、波・波紋のようにもやもやを表現して」
	//   → ノイズで絵をずらすのをやめ、絵の手前にある「透明なかたまりの表面」(なめらかな高さの場 H)を作り、その傾きで屈折させる。
	//     H はガウスの山と正弦の和だけ(どこまでもなめらか)なので、線や境目ができない。心臓の音ごとに波紋が 1 つ広がる。
	float zoom = 1.0 - 0.014 * breath - 0.004 * beat;
	float e = 0.004;
	float h0 = surf(p, t, tb);
	vec2 grad = vec2(surf(p + vec2(e, 0.0), t, tb) - h0, surf(p + vec2(0.0, e), t, tb) - h0) / e;
	// ずれの大きさは、なめらかに頭打ちにする(絵のはしが見えない 2.6% まで)。
	// ふちだけ弱める形にすると、弱める所で絵がつぶれて横線に見えた(2026-12-03 作者「線を境に絵がずれる」の正体)ので使わない。
	// ざらつき(2026-12-03 作者「ドロッとざらつきのある表面」):細かい粒の凹凸。光の当たり方にだけ強く効かせ、絵のずれはほんの少し(ちりちりさせない)
	vec2 gp = p * 26.0 + vec2(t * 0.06, -t * 0.04) + grad * 0.6;   // 液といっしょにゆっくり流れる
	float g0 = fbm3(gp);
	vec2 gg = vec2(fbm3(gp + vec2(0.35, 0.0)) - g0, fbm3(gp + vec2(0.0, 0.35)) - g0) / 0.35;
	vec2 w = -(grad * 0.016 + gg * 0.00012) * strength / vec2(aspect, 1.0);
	w = 0.026 * tanh(w / 0.026);
	vec2 suv = (uv - 0.5) * cover * zoom + 0.5 + w;
	vec2 q = vec2(fbm3(p * 1.1 + vec2(0.0, t * 0.03)), fbm3(p * 1.1 + vec2(5.2, -t * 0.026)));   // 霧の形だけに使う(絵はずらさない)
	vec3 col;
	if (has_tex > 0.5) {
		col = mix(texture(tex_a, suv).rgb, texture(tex_b, suv).rgb, mix_ab);
		// 脈のたびに、赤だけが少しずれてにじむ
		vec2 suv2 = suv + w * (0.03 + 0.08 * beat);   // 屈折の色わかれ(赤だけ少し多く曲がる・傾きに比例するので線にならない)
		col.r = mix(col.r, mix(texture(tex_a, suv2).r, texture(tex_b, suv2).r, mix_ab), 0.7);
	} else {
		float veins = pow(1.0 - abs(fbm3(p * 2.2 + 2.0 * q) - 0.5) * 2.0, 7.0);
		col = c_notex_base + c_notex_vein * veins * (0.45 + 0.4 * q.x) + c_notex_haze * q.y;
	}
	// 透明なかたまりの表面:傾いた所にうすい反射(骨の白をごく少し)、厚い所は少しだけ暗い(濁った液)
	vec3 nrm = normalize(vec3(-grad * 0.5 - gg * 0.05, 1.0));
	vec3 ldir = normalize(vec3(-0.45, 0.6, 0.65));
	float rl = max(dot(reflect(vec3(0.0, 0.0, -1.0), nrm), ldir), 0.0);
	float spec = pow(rl, 14.0) * 0.7 + pow(rl, 60.0) * 0.6;          // にぶいつや+粒のきらめき(ざらついた濃い液)
	col += c_shine * spec * 0.22 * has_tex;
	col *= 1.0 - (g0 - 0.5) * 0.10 * has_tex;                         // 粒ごとの濃い・うすい
	col *= 1.0 - clamp(h0, 0.0, 1.0) * 0.12;
	// 赤い所が脈に合わせて少し明るくなる
	float redness = clamp(col.r - max(col.g, col.b), 0.0, 1.0);
	col += c_pulse * redness * beat * 0.8;
	// 霧(下から上へゆっくり)
	float f = fbm(p * 1.3 + vec2(t * 0.02, t * 0.05) + q);
	col = mix(col, c_fog, smoothstep(0.38, 0.9, f) * 0.5);
	// まわりを暗く・全体の明るさ
	float v = smoothstep(1.2, 0.2, length(p * vec2(0.82, 1.1)));
	// 絵はもともと暗く、まわりも落ちているので、絵のときは暗くしすぎない
	col *= mix(mix(0.22, 0.5, has_tex), 1.0, v) * dark * mix(1.0, 1.45, has_tex);
	// 粒
	col += (hash(uv * vec2(1280.0, 720.0) + fract(t) * 91.7) - 0.5) * 0.028;
	COLOR = vec4(max(col, vec3(0.0)) * fade, 1.0);
}
