shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never, specular_disabled, diffuse_lambert_wrap;
// Burst3D.LIES: what stays on the floor, by the cells of a strip that breaks there. It is lit by the lamps alone, as the floor is, and every warning lies over it.
#define SPLASHES
#define LIES
#include "warned.gdshaderinc"
#include "fine_arrow.gdshaderinc"
