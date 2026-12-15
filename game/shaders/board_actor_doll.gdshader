shader_type spatial;
// 人形:色と陰は board_obj と同じ。描いた所に stencil 1(人形の印)を書く。印は board_mask_*.gdshader が仕上げ(battle_pixel)へ渡し、そこで 1 ドットの縁を引く。
render_mode cull_disabled, specular_disabled;
stencil_mode write, compare_always, 1;
#include "res://shaders/board_obj.gdshaderinc"
