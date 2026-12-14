// Skill VFX Forge: the burn mark on the ground (the scorch of shaders/fire/background.frag),
// on a quad lying on the floor: it darkens what is under it and its cracks glow while hot.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx_forge/shaders/vfx_common.gdshaderinc"
#include "res://vfx_forge/shaders/vfx_quad.gdshaderinc"
uniform float heat;
uniform float time;
uniform sampler2D scorch_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float scorch_mix = 0.0;
uniform float fade_out = 1.0;   // 1 while the effect plays, to 0 at its very end

void fragment() {
	vec2 sd = v_local;
	float r = length(sd);
	if (r > 1.0) discard;
	float burn = smoothstep(1.0, 0.3, r + (fbm(sd * 3.0) - 0.5) * 0.4);
	float cells = abs(fbm(sd * 4.0 + 7.0) - 0.5);
	float crack = smoothstep(0.022, 0.0, cells) * smoothstep(1.0, 0.15, r);
	if (scorch_mix > 0.0) {
		vec4 tx = texture(scorch_tex, sd * 0.5 + 0.5);
		float lum = dot(tx.rgb, vec3(0.3, 0.55, 0.15));
		burn = mix(burn, tx.a * (1.0 - lum * 0.5), scorch_mix);
		crack = mix(crack, smoothstep(0.35, 0.8, lum) * tx.a, scorch_mix);
	}
	float pulse = 0.85 + 0.15 * sin(time * 6.0 + r * 8.0);
	vec3 glow = fire_ramp(heat * 1.1 * pulse) * crack * heat * 0.9 + fire_ramp(heat) * burn * heat * 0.15;
	// premultiplied: darken by the burn, add the glow
	ALBEDO = vfx_out(glow) * fade_out;
	ALPHA = burn * 0.75 * fade_out;
}
