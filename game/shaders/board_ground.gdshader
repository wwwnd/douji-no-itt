shader_type spatial;
// 戦いの盤の外の地面:章の絵(assets/battle/ground_ch*.webp)を 1 枚しく(作者 2026-12-15「盤の後ろも同じマスで面白みがない。章の雰囲気に」)。
// 光は盤の物と同じ(夕日・月・まわりの光)。平らな 1 枚なので 陰の段は要らない。tint で暗く・青くして盤と見分ける(board_config.gd の GROUND_TINT)。
render_mode specular_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);

void fragment() {
	ALBEDO = texture(art, UV).rgb * tint;
	ROUGHNESS = 1.0;
}
