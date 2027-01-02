shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled, cull_disabled;
stencil_mode read, compare_not_equal, 2;    // not over the folk (Cards3D.marking), who stand before it as well
// OurRings3D: what of a ring's nearer half is hidden below ground by what stands before it, the rock before one above all. It broke off along that rock's edge, and how far it
// reaches was not to be seen. A foe's warning under the same rock is not seen there: it is hidden by it as ever (DeepWarn), and where it is seen it is over this.
#define BEHIND
#include "our_ring.gdshaderinc"
