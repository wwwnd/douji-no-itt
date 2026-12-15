// 縁の印(board_mask_doll / board_mask_enemy が読む)。画面いっぱいの 1 枚を、stencil の印の所(人形・敵を描いた所)だけ描き、
// 色はそのまま(blend_mul で ×1)、すき通り(alpha)を「印の数」にする:ACTOR_CODE + 上下左右のとなりが この物より push(m)以上 奥なら 1 ビットずつ。
// 盤の絵の alpha は ふだん 空 0・物 1 なので、仕上げ(battle_pixel.gdshader)は この数を読んで、奥のとなりに 1 ドットの縁を引く
// (前の「形をふくらませた写しを カメラから push だけ奥へずらして重ねる」縁と同じ所に出る。数字は board_config.gd の EDGE_PUSH)。
// 透ける物(光・技)を描いたあと、いちばん最後に描く(render_priority を いちばん大きく)。
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float push = 0.12;

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0); }

// カメラからの きょり(m)
float dist_at(vec2 suv, mat4 inv_proj) {
	float d = texture(depth_tex, suv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(suv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(suv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return length(v.xyz / v.w);
}

void fragment() {
	vec2 tp = 1.0 / VIEWPORT_SIZE;
	float me = dist_at(SCREEN_UV, INV_PROJECTION_MATRIX) + push;
	float bits = 0.0;
	if (dist_at(SCREEN_UV + vec2(tp.x, 0.0), INV_PROJECTION_MATRIX) > me) bits += 1.0;
	if (dist_at(SCREEN_UV - vec2(tp.x, 0.0), INV_PROJECTION_MATRIX) > me) bits += 2.0;
	if (dist_at(SCREEN_UV + vec2(0.0, tp.y), INV_PROJECTION_MATRIX) > me) bits += 4.0;
	if (dist_at(SCREEN_UV - vec2(0.0, tp.y), INV_PROJECTION_MATRIX) > me) bits += 8.0;
	ALBEDO = vec3(1.0);
	ALPHA = (ACTOR_CODE + bits) / 255.0;
}
