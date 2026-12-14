// Skill VFX Forge: the quad is placed by the effect script; this only passes the -1..1 corner.
// The node's transform: x and y columns are the quad's half axes (already in place), origin = centre.
varying vec2 v_local;
void vertex() {
	v_local = VERTEX.xy;
	vec3 wp = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * VERTEX.x + MODEL_MATRIX[1].xyz * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
}
