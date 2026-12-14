shader_type canvas_item;
// 終わる確認のうしろの幕(作者 2026-12-04「文字の後ろの背景は中心が黒で、バックグラウンドが広がるように」)。
// まん中がいちばん暗く、外へなめらかにうすくなる。spread = 0 → 1 で、まん中から外へ広がる。
// 2026-12-04 作者「もう少し透かしたい・四隅も暗すぎる・真ん中の暗い所が四角に見える」
//   → 画面全体にかけていたうすい黒をやめた(四隅)/横に長すぎて画面の左右からはみ出し、上下だけがぼける帯=四角に見えていた
//     → 少しだけ横長の、ふちのないガウスの形(どこにも角や線がない)/まん中の濃さ 87% → 70%。
uniform float spread = 1.0;
uniform float aspect = 1.7778;
uniform float strength = 0.70;    // まん中の濃さ
uniform float size = 0.40;        // 広がりきったときの大きさ(タイトルのうすい黒にも使う。そのときは大きめ)
void fragment() {
	vec2 d = (UV - 0.5) * vec2(aspect, 1.0);
	vec2 e = d * vec2(0.72, 1.0);                     // 少しだけ横長(字の横並びに合わせる)
	float sig = mix(0.04, size, spread);
	float a = exp(-dot(e, e) / (sig * sig));
	COLOR = vec4(0.0, 0.0, 0.0, a * strength * smoothstep(0.0, 0.25, spread));
}
