// Skill VFX Forge: the look of one particle (shared by vfx_particle_draw and vfx_particle_smoke).
#include "res://vfx_forge/shaders/vfx_common.gdshaderinc"
uniform int type = 0;           // 0 fire, 1 spark, 2 smoke, 3 ember, 4 glint
uniform vec2 size_range = vec2(0.05, 0.05);   // start and end size, tool units
uniform float stretch = 0.0;
uniform vec3 smoke_color = vec3(0.035, 0.032, 0.033);
uniform float smoke_alpha = 0.85;
uniform float fire_gain = 0.3;
uniform float spark_gain = 0.7;
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform int tiles = 0;          // pictures side by side in `picture`, 0 = shader shapes only
uniform float picture_mix = 0.0;

varying vec2 v_uv;
varying float v_f;
varying float v_heat;
varying float v_seed;

void vertex() {
	// MODEL_MATRIX: the particle (no rotation) inside the effect (scaled to metres)
	vec3 pos = MODEL_MATRIX[3].xyz;
	float unit = length(MODEL_MATRIX[0].xyz);   // metres per tool unit
	vec3 cr = normalize(INV_VIEW_MATRIX[0].xyz), cu = normalize(INV_VIEW_MATRIX[1].xyz), cf = -normalize(INV_VIEW_MATRIX[2].xyz);
	float age = INSTANCE_CUSTOM.x, life = max(INSTANCE_CUSTOM.y, 1e-4);
	float f = clamp(age / life, 0.0, 1.0);
	vec3 vel = COLOR.rgb * unit;
	vec3 vs = vel - cf * dot(vel, cf);
	float sp = length(vs) / unit;
	float size = mix(size_range.x, size_range.y, sqrt(f)) * INSTANCE_CUSTOM.z * unit;
	vec3 ax = cr, ay = cu;
	vec2 ext = vec2(size);
	if (type == 1 || type == 3) {
		vec3 d = sp > 1e-4 ? normalize(vs) : cr;
		ax = d; ay = cross(cf, d);
		ext = vec2(size + sp * stretch * unit, size * 0.5);
	} else if (type == 0) {
		vec3 d = sp > 1e-4 ? normalize(vs) : cu;
		ax = d; ay = cross(cf, d);
		ext = vec2(size * (1.0 + min(sp * 0.25, 0.45)), size);
	} else {
		float a = INSTANCE_CUSTOM.w * 6.2831853 + age * (INSTANCE_CUSTOM.w - 0.5) * 2.0;
		ax = cr * cos(a) + cu * sin(a);
		ay = cross(cf, ax);
	}
	vec3 wp = pos + ax * VERTEX.x * ext.x + ay * VERTEX.y * ext.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	v_uv = VERTEX.xy;
	v_f = f;
	v_heat = COLOR.a;
	v_seed = INSTANCE_CUSTOM.w;
	if (age >= life) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}

vec4 pic(vec2 uv) {
	float t = min(floor(v_seed * float(tiles)), float(tiles - 1));
	vec2 tuv = vec2(uv.y * 0.5 + 0.5, 0.5 - 0.5 * uv.x);   // flames point up in the picture, up = travel here
	return texture(picture, vec2((t + tuv.x) / float(tiles), tuv.y));
}

void fragment() {
	vec2 uv = v_uv;
	float r = length(uv);
	if (r > 1.0) discard;
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	if (type == 0) {
		float n = fbm(uv * 1.7 + v_seed * 37.0 + vec2(-v_f * 2.5, 0.0));
		float shape = exp(-r * r * 2.6) * smoothstep(1.0, 0.6, r);
		float a = shape * smoothstep(0.32 + v_f * 0.4, 0.72 + v_f * 0.2, n + shape * 0.3);
		a *= smoothstep(0.0, 0.05, v_f) * pow(1.0 - v_f, 1.2);
		float n3 = vnoise(uv * 6.0 + v_seed * 91.0 - vec2(0.0, v_f * 4.0));
		float t = v_heat * pow(1.0 - v_f, 1.4) * (0.3 + 1.1 * n * n3 * 1.6) * (0.55 + 0.45 * shape);
		float mixf = tiles > 0 ? picture_mix : 0.0;
		if (mixf > 0.0) {
			vec4 tx = pic(uv);
			float lum = dot(tx.rgb, vec3(0.3, 0.55, 0.15));
			float ta = tx.a * smoothstep(0.0, 0.05, v_f) * pow(1.0 - v_f, 1.2);
			float tt = v_heat * pow(1.0 - v_f, 1.4) * (0.25 + 1.4 * lum);
			a = mix(a, ta, mixf);
			t = mix(t, tt, mixf);
		}
		col = fire_ramp(t) * a * fire_gain;
	} else if (type == 4) {
		vec2 a = abs(uv);
		float star = exp(-a.x * 14.0) * exp(-a.y * 2.2) + exp(-a.y * 14.0) * exp(-a.x * 2.2);
		float core = exp(-r * r * 30.0);
		float tw = 0.5 + 0.5 * sin(v_f * 18.0 + v_seed * 40.0);
		float k = (star * (0.4 + 0.6 * tw) + core) * smoothstep(0.0, 0.1, v_f) * (1.0 - v_f);
		col = fire_ramp(v_heat * (0.7 + 0.5 * tw)) * k * spark_gain;
	} else if (type == 1 || type == 3) {
		float w = exp(-uv.y * uv.y * 6.0) * smoothstep(1.0, 0.3, abs(uv.x));
		float flick = type == 3 ? 0.6 + 0.4 * sin(v_f * 40.0 + v_seed * 50.0) : 1.0;
		float t = v_heat * (1.0 - v_f * 0.85);
		col = fire_ramp(t) * w * flick * (1.0 - v_f) * spark_gain;
	} else {
		float n = fbm(uv * 1.6 + v_seed * 23.0 + vec2(v_f * 0.8, -v_f * 1.5));
		float shape = smoothstep(1.0, 0.1, r);
		float a = shape * smoothstep(0.3, 0.75, n + shape * 0.25);
		a *= smoothstep(0.0, 0.12, v_f) * (1.0 - v_f) * smoke_alpha;
		float mixs = tiles > 0 ? picture_mix : 0.0;
		if (mixs > 0.0) {
			vec4 tx = pic(uv);
			float ta = tx.a * smoothstep(0.0, 0.12, v_f) * (1.0 - v_f) * smoke_alpha;
			a = mix(a, ta, mixs);
			n = mix(n, dot(tx.rgb, vec3(0.33)), mixs);
		}
		vec3 c = smoke_color * (0.7 + 0.6 * (uv.y * 0.5 + 0.5)) * (0.8 + 0.4 * n);
		c += fire_ramp(v_heat * max(0.0, 0.3 - v_f) * 3.0) * 0.12 * (1.0 - n * 0.5);
		col = vfx_cover(c);   // mixed by ALPHA (blend_mix)
		alpha = a;
	}
	ALBEDO = type == 2 ? col : vfx_out(col);
#ifdef SMOKE
	ALPHA = alpha;
#endif
}
