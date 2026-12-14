// Skill VFX Forge: magic circle pieces (shaders/fire/magic_circle.frag of the tool).
// One MultiMesh instance = one quad: its transform's x and y columns are the quad's half axes.
// Whole disc (window = 0): COLOR = (intensity, heat, build, pulse), INSTANCE_CUSTOM = (cos, sin, core, 0)
// of the picture's turn. One piece (window = 1): COLOR = (intensity, heat, window centre x, y),
// INSTANCE_CUSTOM = the 2x2 window matrix (which part of the picture the quad shows).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx_forge/shaders/vfx_common.gdshaderinc"

uniform sampler2D circle_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float circle_mix = 1.0;
uniform float spin = 0.8;
uniform float halo = 0.0;
uniform float sharp = 1.0;
uniform float blur = 0.0;
uniform int chan = 0;
uniform float window = 0.0;
uniform float time = 0.0;

varying vec2 v_local;
varying vec4 v_p;      // intensity, heat, build, pulse
varying vec4 v_win;    // window matrix
varying vec3 v_extra;  // window centre, core

void vertex() {
	v_local = VERTEX.xy;
	if (window > 0.5) {
		v_p = vec4(COLOR.xy, -1.0, -1.0);
		v_win = INSTANCE_CUSTOM;
		v_extra = vec3(COLOR.zw, 0.0);
	} else {
		v_p = COLOR;
		v_win = vec4(INSTANCE_CUSTOM.x, -INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.x);
		v_extra = vec3(0.0, 0.0, INSTANCE_CUSTOM.z);
	}
	vec3 wp = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * VERTEX.x + MODEL_MATRIX[1].xyz * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
}

float piece_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 build_mask(vec2 q, float build) {
	if (build < 0.0) return vec2(1.0, 0.0);
	float r = length(q);
	float band = floor(r / 0.045);
	float segs = max(6.0, floor(6.2831853 * (band + 0.5) * 0.045 / 0.07));
	float ang = fract(atan(q.y, q.x) / 6.2831853 + piece_hash(vec2(band, 7.0)));
	float piece = floor(ang * segs);
	float start = 0.6 * clamp(band * 0.045, 0.0, 1.0) + 0.2 * piece_hash(vec2(band, piece));
	float show = smoothstep(start, start + 0.25, build);
	float fresh = show * (1.0 - smoothstep(start + 0.25, start + 0.5, build));
	return vec2(show, fresh);
}
float ring(float r, float at, float w) { return exp(-pow((r - at) / w, 2.0)); }

void fragment() {
	vec2 L = v_local;
	float r = length(L);
	if (window < 0.5 && r > 1.0) discard;
	float intensity = v_p.x, heat = v_p.y, build = v_p.z, pulse = v_p.w, core = v_extra.z;
	float heat_boost = 0.0;
	float a = atan(L.y, L.x);
	float g = 0.0;
	if (circle_mix < 1.0) {   // drawn rings and star (no picture)
		g += ring(r, 0.95, 0.012) + ring(r, 0.88, 0.008) + ring(r, 0.55, 0.01) * 0.8 + ring(r, 0.3, 0.008) * 0.6;
		float aa = a + time * spin;
		float tick = step(0.55, fract(aa * 24.0 / 6.2831853)) * step(fract(aa * 3.0 / 6.2831853 + 0.1), 0.85);
		g += tick * smoothstep(0.86, 0.87, r) * smoothstep(0.94, 0.93, r) * 0.6;
		for (int i = 0; i < 6; ++i) {
			float t0 = float(i) * 1.0471976 + time * -spin * 0.6;
			vec2 p0 = vec2(cos(t0), sin(t0)) * 0.55, p1 = vec2(cos(t0 + 2.0943951), sin(t0 + 2.0943951)) * 0.55;
			vec2 pa = L - p0, ba = p1 - p0;
			float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
			g += exp(-pow(length(pa - ba * h) / 0.008, 2.0)) * 0.7;
		}
		g += exp(-r * r * 6.0) * core;
	}
	if (circle_mix > 0.0) {
		vec2 q = v_extra.xy + mat2(v_win.xy, v_win.zw) * L;
		if (dot(q, q) > 1.0) discard;
		vec2 uv = q * 0.5 + 0.5;   // as in the tool (its pictures are not flipped either)
		vec4 tx = texture(circle_tex, uv);
		float lines = chan > 0 ? tx[chan - 1] : dot(tx.rgb, vec3(0.3, 0.55, 0.15)) * tx.a;
		if (window > 0.5) lines *= smoothstep(1.0, 0.8, max(abs(L.x), abs(L.y)));
		if (pulse >= 0.0) {
			float front = pulse * 1.3 - 0.15;
			float wave = exp(-pow((length(q) - front) / 0.1, 2.0)) * (1.0 - smoothstep(0.9, 1.6, pulse));
			lines *= 1.0 + 3.0 * wave;
			heat_boost += 0.3 * wave;
		}
		vec2 bm = build_mask(q, build);
		lines *= bm.x * (1.0 + 0.8 * bm.y);
		heat_boost += bm.y * 0.25;
		if (halo > 0.0) {
			float glow = dot(textureLod(circle_tex, uv, blur + 1.5).rgb, vec3(0.3, 0.55, 0.15)) * 1.6
					+ dot(textureLod(circle_tex, uv, blur + 3.0).rgb, vec3(0.3, 0.55, 0.15)) * 1.2;
			lines = lines * sharp + glow * halo;
		}
		g = mix(g, lines * 2.2 + exp(-r * r * 6.0) * core, circle_mix);
	}
	float flick = 0.9 + 0.1 * sin(time * 23.0 + r * 30.0);
	ALBEDO = vfx_out(fire_ramp(heat + heat_boost) * g * intensity * flick);
}
