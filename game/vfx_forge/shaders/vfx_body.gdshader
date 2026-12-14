// Skill VFX Forge: fireball (mode 0), fire pillar (1) and light curtain (2) (shaders/fire/fire_body.frag).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx_forge/shaders/vfx_common.gdshaderinc"
#include "res://vfx_forge/shaders/vfx_quad.gdshaderinc"
uniform int mode;
uniform float time;
uniform float intensity;
uniform float tail;
uniform float seed;

void fragment() {
	vec2 q = v_local;
	vec3 col;
	if (mode == 0) {
		vec2 b = q - vec2(-0.45, 0.0);
		float behind = max(b.x, 0.0);
		vec2 s = vec2(b.x / (1.0 + behind * tail), b.y * (1.0 + behind * 1.2));
		vec2 flow = b * 3.0 - vec2(time * 7.0, 0.0);
		float warp = fbm(flow + seed);
		float n = fbm(b * 5.0 + vec2(-time * 9.0, warp * 2.0) + seed * 3.0);
		float d = length(s) * 2.2;
		float heat = (1.0 - d) + (n - 0.5) * 0.9 + (warp - 0.5) * 0.4;
		heat = max(heat, 0.0) * 2.2;
		float core = exp(-dot(b, b) * 40.0);
		col = fire_ramp(heat) * smoothstep(0.0, 0.25, heat) + vec3(1.0, 0.95, 0.85) * core * 3.0;
		col *= smoothstep(1.0, 0.85, max(abs(q.x), abs(q.y)));
	} else if (mode == 2) {
		float up = q.y * 0.5 + 0.5;
		float x = abs(q.x);
		float rim = mix(0.15, 1.0, pow(x, 4.0)) * smoothstep(1.0, 0.88, x);
		float lines = pow(vnoise(vec2(q.x * 9.0 + seed * 7.0, up * 1.2 - time * 1.6)), 3.0) * 2.5;
		float drift = fbm(vec2(q.x * 3.0 + seed, up * 2.0 - time * 0.9));
		float fade = smoothstep(0.0, 0.06, up) * pow(1.0 - up, 1.6);
		float heat = (0.4 + 0.55 * (1.0 - up)) * (0.6 + 0.8 * drift);
		col = fire_ramp(heat) * (rim + lines * smoothstep(1.0, 0.7, x)) * fade;
	} else {
		float up = q.y * 0.5 + 0.5;
		float width = mix(1.0, 0.35, up) * (0.85 + 0.15 * sin(time * 13.0 + up * 9.0));
		float x = q.x / width;
		float n = fbm(vec2(x * 2.0, up * 3.0 - time * 4.0) + seed);
		float n2 = fbm(vec2(x * 4.0 + n, up * 7.0 - time * 7.0) + seed * 2.0);
		float heat = (1.0 - abs(x)) * 1.6 - up * 0.9 + (n - 0.5) * 1.2 + (n2 - 0.5) * 0.6;
		heat = max(heat, 0.0) * 1.8 * smoothstep(0.0, 0.08, up);
		col = fire_ramp(heat) * smoothstep(0.0, 0.2, heat);
	}
	ALBEDO = vfx_out(col * intensity);
}
