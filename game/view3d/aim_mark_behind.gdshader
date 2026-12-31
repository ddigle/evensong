shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled, cull_disabled;
// AimMark3D: what of it is seen through whatever stands before it. Only there: elsewhere it is aim_mark.gdshader's.
#define BEHIND
#include "aim_mark.gdshaderinc"
