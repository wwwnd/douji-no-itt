shader_type spatial;
// 戦いの盤の物(HAKO の GLB)の色と陰。boot/title_world_obj.gdshader と同じ考え(色 = 点の色・陰は段)に、
// 盤の外のマスを暗くする tint・ふちの光(逆光の夕日が輪郭に当たる)・当たったときの一瞬の明るさ を足した物
// (入口 boot/ の物は変えないので、こちらに写した)。数字は scripts/battle/board_config.gd。
render_mode cull_disabled, specular_disabled;
#include "res://shaders/board_obj.gdshaderinc"
