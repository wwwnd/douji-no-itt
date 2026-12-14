// Skill VFX Forge: helpers shared by the effect shaders (same as shaders/fire/common.glsl of the tool).
uniform vec3 col_hot = vec3(1.0, 0.86, 0.55);
uniform vec3 col_mid = vec3(1.0, 0.42, 0.08);
uniform vec3 col_cool = vec3(0.55, 0.07, 0.02);
uniform float gain = 1.0;   // overall brightness in the game (the tool's exposure)

// The tool adds light in HDR and tone-maps the sum once (ACES, then gamma). A game draws every quad on
// its own and adds them on screen, so here:
//   vfx_out    light that adds: a curve that is straight for faint light (many faint layers add up as in
//              the tool) and only bends where it gets bright (matches the tool's 0.5 -> 0.8)
//   vfx_cover  smoke that covers: the tool's curve itself
// Compatibility (Web, phones) shows ALBEDO as it is; Forward+ / Mobile turn linear into sRGB themselves,
// so there the value is put back into linear first.
vec3 vfx_screen(vec3 v) {
	if (CURRENT_RENDERER == RENDERER_COMPATIBILITY) return v;
	return pow(v, vec3(2.2));
}
vec3 vfx_out(vec3 x) {
	return vfx_screen(1.0 - exp(-3.2 * max(x * gain, vec3(0.0))));
}
vec3 vfx_cover(vec3 x) {
	x = max(x * gain, vec3(0.0));
	vec3 t = clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
	return vfx_screen(pow(t, vec3(1.0 / 2.2)));
}

uint hash_u(uint x) {
	x ^= x >> 16u; x *= 0x7feb352du;
	x ^= x >> 15u; x *= 0x846ca68bu;
	x ^= x >> 16u;
	return x;
}
float hash1(uint x) { return float(hash_u(x)) * (1.0 / 4294967296.0); }
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i), b = hash21(i + vec2(1, 0)), c = hash21(i + vec2(0, 1)), d = hash21(i + vec2(1, 1));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
float vnoise3(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n0 = mix(mix(hash21(i.xy + i.z * 17.1), hash21(i.xy + vec2(1, 0) + i.z * 17.1), u.x),
			mix(hash21(i.xy + vec2(0, 1) + i.z * 17.1), hash21(i.xy + vec2(1, 1) + i.z * 17.1), u.x), u.y);
	float n1 = mix(mix(hash21(i.xy + (i.z + 1.0) * 17.1), hash21(i.xy + vec2(1, 0) + (i.z + 1.0) * 17.1), u.x),
			mix(hash21(i.xy + vec2(0, 1) + (i.z + 1.0) * 17.1), hash21(i.xy + vec2(1, 1) + (i.z + 1.0) * 17.1), u.x), u.y);
	return mix(n0, n1, u.z);
}
float fbm(vec2 p) {
	float s = 0.0, a = 0.5;
	for (int i = 0; i < 5; ++i) { s += a * vnoise(p); p = p * 2.03 + vec2(17.3, 9.1); a *= 0.5; }
	return s;
}
// fire colour from temperature t (0 cold .. 1 mid .. 2+ white hot), brighter when hotter
vec3 fire_ramp(float t) {
	t = max(t, 0.0);
	vec3 c = mix(vec3(0.0), col_cool, smoothstep(0.0, 0.35, t));
	c = mix(c, col_mid, smoothstep(0.25, 0.8, t));
	c = mix(c, col_hot, smoothstep(0.7, 1.4, t));
	c = mix(c, vec3(1.0, 0.98, 0.94), smoothstep(1.4, 2.4, t));
	return c * (0.35 + 1.6 * t);
}
