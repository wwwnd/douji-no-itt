// Skill VFX Forge: how a particle looks (shaders/fire/particle.vert/.frag): fire puff, spark, smoke,
// ember or glint, facing the camera; sparks stretch along their motion.
// Smoke is drawn by vfx_particle_smoke.gdshader (same code, other blending).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://vfx_forge/shaders/vfx_particle_look.gdshaderinc"
