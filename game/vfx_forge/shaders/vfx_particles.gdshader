// Skill VFX Forge: particles move as in the tool (shaders/fire/particles_spawn.comp and _update.comp).
// One GPUParticles3D per emitter, local coordinates in the tool's units (the effect scales them).
// The draw pass (vfx_particle_draw.gdshader) gets: COLOR.rgb = velocity, COLOR.a = heat,
// INSTANCE_CUSTOM = (age, life, size factor, seed).
shader_type particles;
render_mode disable_velocity, disable_force;
#include "res://vfx_forge/shaders/vfx_common.gdshaderinc"

uniform vec3 center;        // where the emitter is now (the effect script moves it)
uniform float radius;
uniform int shape = 0;      // 0 ball, 1 ring, 2 disc
uniform vec3 axis = vec3(0.0, 1.0, 0.0);
uniform vec3 dir = vec3(0.0, 1.0, 0.0);
uniform float spread = 3.1416;
uniform vec2 speed_range;
uniform vec2 life_range = vec2(0.5, 1.0);
uniform float heat = 1.0;
uniform float drag = 1.0;
uniform float buoyancy = 0.0;
uniform float turbulence = 0.0;
uniform float gravity = 0.0;
uniform float inward = 0.0;
uniform float swirl = 0.0;
uniform vec3 inherit = vec3(0.0);
uniform int bounce = 0;     // sparks bounce off the floor
uniform float sim_time = 0.0;

void basis(vec3 n, out vec3 t, out vec3 b) {
	t = normalize(abs(n.y) < 0.95 ? cross(n, vec3(0, 1, 0)) : cross(n, vec3(1, 0, 0)));
	b = cross(n, t);
}
float n3(vec3 p) { return vnoise3(p) + 0.5 * vnoise3(p * 2.03 + 11.7); }
vec3 grad3(vec3 p) {
	const float e = 0.03;
	return vec3(n3(p + vec3(e, 0, 0)) - n3(p - vec3(e, 0, 0)), n3(p + vec3(0, e, 0)) - n3(p - vec3(0, e, 0)),
			n3(p + vec3(0, 0, e)) - n3(p - vec3(0, 0, e))) / (2.0 * e);
}
vec3 curl(vec3 p, float t) {
	vec3 q = p + vec3(0.0, -t * 0.5, t * 0.3);
	return cross(grad3(q), grad3(q + vec3(31.4, 17.2, 5.9))) * 0.6;
}

void start() {
	if (RESTART_POSITION) {
		uint s = hash_u(NUMBER * 747796405u + RANDOM_SEED);
		float r0 = hash1(s), r1 = hash1(s + 1u), r2 = hash1(s + 2u), r3 = hash1(s + 3u), r4 = hash1(s + 4u),
				r5 = hash1(s + 5u), r6 = hash1(s + 8u), r7 = hash1(s + 9u);
		vec3 at, ab;
		basis(axis, at, ab);
		vec3 off;
		if (shape > 0) {
			float a = r0 * 6.2831853;
			float rad = radius * (shape == 1 ? (0.85 + 0.15 * r1) : sqrt(r1));
			off = (at * cos(a) + ab * sin(a)) * rad;
		} else {
			float z = r0 * 2.0 - 1.0, a = r1 * 6.2831853;
			vec3 d = vec3(sqrt(1.0 - z * z) * cos(a), z, sqrt(1.0 - z * z) * sin(a));
			off = d * radius * pow(r6, 1.0 / 3.0);
		}
		vec3 dt_, db_;
		basis(dir, dt_, db_);
		float cosmax = cos(min(spread, 3.14159));
		float cz = mix(1.0, cosmax, r2);
		float sz = sqrt(max(0.0, 1.0 - cz * cz));
		float pa = r7 * 6.2831853;
		vec3 vdir = dir * cz + (dt_ * cos(pa) + db_ * sin(pa)) * sz;
		vec3 vel = vdir * mix(speed_range.x, speed_range.y, r3 * r3) + inherit;
		if (length(off) > 1e-5) {
			vec3 n = normalize(off);
			vec3 sw = cross(axis, n);
			vel += -n * inward + (length(sw) > 1e-5 ? normalize(sw) : vec3(0.0)) * swirl;
		}
		TRANSFORM = mat4(1.0);
		TRANSFORM[3].xyz = center + off;
		VELOCITY = vel;
		CUSTOM = vec4(0.0, mix(life_range.x, life_range.y, r4), 0.6 + 0.8 * r5, hash1(s + 7u));
		COLOR = vec4(vel, heat * (0.75 + 0.5 * hash1(s + 6u)));
	}
}

void process() {
	float age = CUSTOM.x, life = CUSTOM.y;
	if (age >= life) {
		ACTIVE = false;
	} else {
		float f = age / life;
		vec3 pos = TRANSFORM[3].xyz;
		vec3 vel = VELOCITY;
		vec3 acc = vec3(0.0, buoyancy * (1.0 - f) - gravity, 0.0);
		if (turbulence > 0.0) acc += curl(pos * 3.5, sim_time * 0.6 + CUSTOM.w * 3.0) * turbulence;
		acc -= vel * drag;
		vel += acc * DELTA;
		pos += vel * DELTA;
		if (pos.y < 0.0) {
			if (bounce == 1) { pos.y = 0.0; vel.y = abs(vel.y) * 0.3; vel.xz *= 0.75; }
			else { pos.y = 0.0; vel.y = max(vel.y, 0.0); vel.xz *= 0.98; }
		}
		TRANSFORM[3].xyz = pos;
		VELOCITY = vel;
		COLOR.rgb = vel;
		CUSTOM.x = age + DELTA;
	}
}
