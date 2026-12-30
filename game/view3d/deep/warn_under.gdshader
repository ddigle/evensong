shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// The dark under the signs (warn.gdshaderinc): no more than once at any place.
stencil_mode read, write, compare_not_equal, 1;
#define UNDER
#include "warn.gdshaderinc"
