// Skill VFX Forge: smoke particles (normal alpha blending: they cover what is behind them).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#define SMOKE
#include "res://vfx_forge/shaders/vfx_particle_look.gdshaderinc"
