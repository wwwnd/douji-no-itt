shader_type spatial;
// 縁の印:enemy(stencil 2 = board_actor_enemy.gdshader が描いた所)。中身は board_mask.gdshaderinc。
stencil_mode read, compare_equal, 2;
#define ACTOR_CODE 80.0
#include "res://shaders/board_mask.gdshaderinc"
