// Skill VFX Forge: sword trail (shaders/fire/slash.vert/.frag). The mesh is a strip: UV.x 0 tail .. 1 head,
// UV.y 0 blade edge .. 1 inner edge; the vertex shader bends it round the arc.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx_forge/shaders/vfx_common.gdshaderinc"
uniform vec3 center;
uniform vec3 axis_u;
uniform vec3 axis_v;
uniform float radius;
uniform float width;
uniform float tail_a;
uniform float head_a;
uniform float peak = 0.7;
uniform float since;
uniform float swing = 0.12;
uniform float from_a;
uniform float to_a;
uniform float fade = 0.12;
uniform float intensity;
uniform float core = 1.0;
uniform float streaks = 0.6;
uniform float seed = 1.0;
varying vec2 v_uv;
varying float v_angle;

void vertex() {
	float u = UV.x, side = UV.y;
	float a = mix(tail_a, head_a, u);
	float k = log(0.5) / log(clamp(peak, 0.05, 0.95));
	float w = width * pow(max(sin(3.14159265 * pow(u, k)), 0.0), 0.8);
	float r = radius - w * side;
	vec3 p = center + (axis_u * cos(a) + axis_v * sin(a)) * r;
	v_uv = vec2(u, side);
	v_angle = a;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0);
}

float passed_at(float a) {
	float y = clamp((a - from_a) / (to_a - from_a), 0.0, 1.0);
	return (1.0 - pow(1.0 - y, 1.0 / 3.0)) * swing;
}

void fragment() {
	float age = max(0.0, since - passed_at(v_angle));
	float life = exp(-age / max(fade, 1e-3));
	float v = v_uv.y;
	float sa = v_angle * 7.0 * sign(to_a - from_a);
	float st = fbm(vec2(sa * 0.6 - since * 3.0 + seed, v * 16.0));
	float streak = mix(1.0, smoothstep(0.25, 0.75, st) * 1.8, streaks);
	float body = pow(1.0 - v, 2.5) * streak;
	float c = exp(-pow(v / 0.05, 2.0));
	float n = fbm(vec2(sa * 1.7 + seed * 3.1, v * 6.0 - since * 2.0));
	float keep = smoothstep(n - 0.2, n + 0.2, life * 1.3);
	float ends = smoothstep(0.0, 0.25, v_uv.x) * smoothstep(1.0, 0.97, v_uv.x);
	float k = (0.45 * body + core * c) * keep * ends * life;
	float heat = 0.35 + 0.7 * body * life + 1.8 * c * life;
	ALBEDO = vfx_out(fire_ramp(heat) * k * intensity * 0.5);
}
