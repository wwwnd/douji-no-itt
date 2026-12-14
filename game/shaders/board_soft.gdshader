shader_type spatial;
// 盤の上の やわらかい物:足もとの影(mode 0)と ランタンの光の輪(mode 1)。まるい形で、ふちが段々にうすくなる。
// 数字は scripts/battle/board_config.gd(board_view.gd が入れる)。
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color = vec4(0.0, 0.0, 0.0, 0.5);
uniform int mode = 0;
uniform float strength = 1.0;      // ランタンのゆらぎ

void vertex() {
	if (mode == 1) {   // 光の輪はいつもカメラを向く
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = 1.0 - smoothstep(0.35, 1.0, r);
	a = floor(a * 4.0 + 0.5) / 4.0;             // 4 段(ドットの陰とそろえる)
	if (mode == 1) a = a * a;
	ALBEDO = color.rgb;
	ALPHA = color.a * a * strength;
	if (mode == 1) { EMISSION = color.rgb * a * strength; }
}
