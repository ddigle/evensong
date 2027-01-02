shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
stencil_mode read, compare_not_equal, 2;    // not over the folk (Cards3D.marking): past_roof would draw it before them all
// The light of the signs, over the dark that warn_under.gdshader has laid.
#include "warn.gdshaderinc"
