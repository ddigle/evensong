shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// The dark under the signs (warn.gdshaderinc): no more than once at any place. The 1 is also what the cards leave (Cards3D._marking), and
// card_behind.gdshader draws only where there is none: it has to come before this (its render_priority is the lower), or whoever is behind something is
// not seen where a sign lies.
stencil_mode read, write, compare_not_equal, 1;
#define UNDER
#include "warn.gdshaderinc"
