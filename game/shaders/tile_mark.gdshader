shader_type spatial;
// 盤のマスの印(敵の予告・選べるマス・動く先)。色だけで分けないよう、模様(しま・点)と縁を足す。
// 値は scripts/ui/battle_theme.gd の色(scripts/battle/board_view.gd が入れる)。
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec4 fill = vec4(0.0);          // 地の色(a = こさ)
uniform vec4 stripe_a = vec4(0.0);      // しま「/」の色(敵 0 の予告)
uniform vec4 stripe_b = vec4(0.0);      // 格子「#」の色(敵 1 の予告。しまの向きだけで分けない:見直し #4)
uniform vec4 dots = vec4(0.0);          // 点の模様(動く先)
uniform vec4 border = vec4(0.0);        // 縁の色
uniform float border_w = 0.08;          // 縁の太さ(マスに対して)
uniform float pulse = 0.0;              // 明るさの波(0〜1)

void fragment() {
	vec2 p = UV;
	vec4 c = fill;
	float d1 = fract((p.x + p.y) * 4.0);
	vec2 gq = fract(p * 3.0);
	float grid = min(min(gq.x, 1.0 - gq.x), min(gq.y, 1.0 - gq.y));
	if (stripe_a.a > 0.0 && d1 < 0.42) c = mix(c, vec4(stripe_a.rgb, 1.0), stripe_a.a);
	if (stripe_b.a > 0.0 && grid < 0.11) c = mix(c, vec4(stripe_b.rgb, 1.0), stripe_b.a);
	vec2 g = fract(p * 4.0) - 0.5;
	if (dots.a > 0.0 && length(g) < 0.18) c = mix(c, vec4(dots.rgb, 1.0), dots.a);
	float e = min(min(p.x, 1.0 - p.x), min(p.y, 1.0 - p.y));
	if (border.a > 0.0 && e < border_w) c = vec4(border.rgb, border.a);
	// 縁の内がわに 1 本の暗い線:紙のマスでも青いマスでも縁が読める
	if (border.a > 0.0 && e >= border_w && e < border_w + 0.035) c = vec4(0.03, 0.02, 0.06, max(c.a, 0.55));
	ALBEDO = c.rgb * (1.0 + 0.15 * pulse);
	ALPHA = c.a;
}
