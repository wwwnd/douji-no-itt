shader_type spatial;
// 敵:色と陰は board_obj と同じ。描いた所に stencil 2(敵の印)を書く。印は board_mask_*.gdshader が仕上げ(battle_pixel)へ渡し、そこで 1 ドットの縁を引く。
render_mode cull_disabled, specular_disabled;
stencil_mode write, compare_always, 2;
#include "res://shaders/board_obj.gdshaderinc"
