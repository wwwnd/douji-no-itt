shader_type spatial;
// 縁(裏返しの殻):物を ならした法線(board_build.gd の _edge_mesh)の向きに少しふくらませ、裏の面だけを 1 色でぬる。
// 暗い敵を暗いマスから浮かせる(見直し #1)。数字は scripts/battle/board_config.gd。
// 殻は カメラから 少し 奥へ ずらす(push):同じ体の 手前の面(顔・服)には 線が 出ず、まわりの ふちだけに 出る
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 color : source_color = vec4(0.6, 0.55, 0.47, 1.0);
uniform float width = 0.028;
uniform float push = 0.12;
void vertex() {
	VERTEX += normalize(NORMAL) * width;
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(v + normalize(v) * push, 1.0);   // 見る向きに そって 奥へ(画面の 位置は 同じ)
}
void fragment() {
	ALBEDO = color.rgb;
}
