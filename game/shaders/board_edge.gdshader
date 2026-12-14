shader_type spatial;
// 1 ドットの縁(裏返しの殻):物を法線の向きに少しふくらませ、裏の面だけを 1 色でぬる。
// 暗い敵を暗いマスから浮かせる(見直し #1)。数字は scripts/battle/board_config.gd。
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 color : source_color = vec4(0.6, 0.55, 0.47, 1.0);
uniform float width = 0.028;
void vertex() {
	VERTEX += normalize(NORMAL) * width;
}
void fragment() {
	ALBEDO = color.rgb;
}
