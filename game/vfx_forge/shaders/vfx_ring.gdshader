// Skill VFX Forge: expanding shockwave ring (shaders/fire/shockwave.frag, the glowing rim).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx_forge/shaders/vfx_common.gdshaderinc"
#include "res://vfx_forge/shaders/vfx_quad.gdshaderinc"
uniform float progress;
uniform float intensity;
uniform float thickness = 0.07;
uniform float seed;

void fragment() {
	float r = length(v_local);
	float d = (r - progress) / thickness;
	float band = exp(-d * d * 2.0);
	float fade = (1.0 - progress) * (1.0 - progress);
	float ang = atan(v_local.y, v_local.x);
	float n = vnoise(vec2(ang * 6.0, progress * 4.0) + seed);
	float t = (1.3 - progress) * (0.7 + 0.6 * n);
	ALBEDO = vfx_out(fire_ramp(t) * band * fade * intensity);
}
