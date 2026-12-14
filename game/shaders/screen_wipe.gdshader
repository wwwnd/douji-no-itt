shader_type canvas_item;
// 画面の切り替わりの幕:絵本のページに墨がしみるように、ディザ(4×4)の点で画面がうまる/あく。
// prog = 0(なにもない)→ 1(全部うまる)。しみ方は 左下から右上へ + 紙の目のむら。ふちに 1 段だけランタンの色。
// 数字は scripts/fx/screen_wipe.gd。
uniform float prog = 0.0;
uniform vec4 ink : source_color = vec4(0.035, 0.03, 0.06, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.70, 0.38, 1.0);
uniform float dot_px = 4.0;          // ディザの点の大きさ(画面の px)。ドット絵の 1 ドットにそろえる
uniform float aspect = 2.16;
uniform float softness = 0.28;       // しみの はばの広さ

const int BAYER[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy / dot_px);
	int bx = int(mod(px.x, 4.0)); int by = int(mod(px.y, 4.0));
	float b = (float(BAYER[bx + by * 4]) + 0.5) / 16.0;
	vec2 uv = UV * vec2(aspect, 1.0);
	float n = noise(uv * 3.0) * 0.6 + noise(uv * 9.0) * 0.4;
	// 0〜1 の「うまる順」:左下から右上へ + むら
	float order = clamp((UV.x * 0.55 + (1.0 - UV.y) * 0.45) * 0.7 + n * 0.3, 0.0, 1.0);
	float t = prog * (1.0 + softness);                     // しみの前のふち
	float k = clamp((t - order) / softness, 0.0, 1.0);     // 0 = まだ、1 = うまった
	float on = step(b, k) * step(0.001, k);
	float ahead = order - t;                                 // ふちの少し先(まだの所)だけ、まばらな火の点
	float rim = step(0.0, ahead) * step(ahead, 0.035) * step(0.75, b) * (1.0 - on);
	vec4 c = ink * on + vec4(edge.rgb, 0.9) * rim * step(0.02, prog) * step(prog, 0.98);
	COLOR = c;
}
