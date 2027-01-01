shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled, diffuse_lambert_wrap;
// Burst3D.WALL: as what breaks (fine_splash.gdshader), but every warning is drawn over it: its dust lay on them.
#define FLIES
#define SPLASHES
#define UNDER
#include "fine_arrow.gdshaderinc"
