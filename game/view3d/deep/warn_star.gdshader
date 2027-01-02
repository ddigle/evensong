shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// The flash at the head of who is about to strike (warn.gdshaderinc), a pass of its own: what lies on the ground stays off the folk (warn.gdshader's stencil),
// and this stands before them.
#define STAR
#include "warn.gdshaderinc"
