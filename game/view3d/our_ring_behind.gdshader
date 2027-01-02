shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled, cull_disabled;
stencil_mode read, compare_not_equal, 2;    // the folk hide it, as they do the rest of it
// OurRings3D: what of a ring lies under the rock before one in a wide dungeon. It broke off along the rock's edge, and how far it reaches was not to be seen.
#define BEHIND
#include "our_ring.gdshaderinc"
