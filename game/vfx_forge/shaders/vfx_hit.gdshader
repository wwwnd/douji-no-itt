// Skill VFX Forge: the bright star where an attack lands (shaders/fire/hit_flash.frag).
// drawn over everything (depth test off): the star is in front of whatever was hit
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx_forge/shaders/vfx_common.gdshaderinc"
#include "res://vfx_forge/shaders/vfx_quad.gdshaderinc"
uniform float progress;
uniform float intensity;
uniform float spikes = 8.0;
uniform float thin = 0.06;
uniform float core = 0.18;
uniform float seed = 3.0;
uniform float grow = 1.0;

float spike_set(float r, float ang, float n, float len_min, float gr, float sd, float th) {
	float a = ang / 6.2831853 * n;
	float idx = floor(a + 0.5);
	float da = (a - idx) * 6.2831853 / n;
	float h = hash21(vec2(mod(idx, n) + sd, sd * 1.7));
	float L = mix(len_min, 1.0, h) * gr;
	float lat = abs(sin(da)) * r;
	float w = th * max(0.0, 1.0 - r / max(L, 1e-3));
	return smoothstep(w, w * 0.25, lat) * step(r, L);
}

void fragment() {
	float p = clamp(progress, 0.0, 1.0);
	float r = length(v_local);
	if (r > 1.0) discard;
	float ang = atan(v_local.y, v_local.x) + seed * 0.37;
	float th = thin * (1.0 - 0.7 * p);
	float big = spike_set(r, ang, spikes, 0.45, grow * (1.0 - 0.25 * p), seed, th);
	float small = spike_set(r, ang + 3.14159265 / spikes, spikes, 0.15, 0.55 * grow, seed + 9.0, th * 0.7);
	float core_r = core * (1.2 - p);
	float c = exp(-r * r / max(1e-4, core_r * core_r));
	float glow = exp(-r * r / max(1e-4, (core_r * 2.2) * (core_r * 2.2))) * 0.25 * smoothstep(1.0, 0.5, r);
	float fade = (1.0 - p) * (1.0 - p);
	vec3 col = fire_ramp(2.2) * c + fire_ramp(1.6 - r * 0.9) * max(big, small * 0.8) + fire_ramp(1.0) * glow;
	ALBEDO = vfx_out(col * fade * intensity);
}
