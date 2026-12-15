shader_type spatial;
// 縁の印:doll(stencil 1 = board_actor_doll.gdshader が描いた所)。中身は board_mask.gdshaderinc。
stencil_mode read, compare_equal, 1;
#define ACTOR_CODE 64.0
#include "res://shaders/board_mask.gdshaderinc"
