// Skill VFX Forge: one frame of a flipbook on a quad that always faces the camera.
// The picture is premultiplied: light adds (alpha 0), smoke covers (alpha).
// Works in every renderer, also Compatibility (Web, phones).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform int columns = 1;
uniform int rows = 1;
uniform int frame = 0;
uniform float brightness = 1.0;
// metres the picture is drawn nearer the camera than it is, so the floor and the target do not
// cut it (the origin is at the target's feet)
uniform float toward_camera = 1.0;

void vertex() {
	// face the camera, keep the node's scale
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
			INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
			INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz),
			MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view_pos.xyz *= max(0.0, 1.0 - toward_camera / max(0.001, -view_pos.z));   // same size on screen
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	vec2 cell = vec2(float(frame % columns), float(frame / columns));
	vec4 c = texture(sheet, (cell + UV) / vec2(float(columns), float(rows)));
	ALBEDO = c.rgb * brightness;
	ALPHA = c.a;
}
