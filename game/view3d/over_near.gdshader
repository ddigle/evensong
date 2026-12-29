shader_type spatial;
render_mode cull_disabled, unshaded, depth_test_inverted, depth_draw_always, shadows_disabled, fog_disabled;
// The part of the upper picture over what stands nearer than the player (over_far.gdshader). To be drawn after that one: where both lie at one depth the
// engine's test leaves this out, so no px is drawn twice.
#include "res://view3d/over.gdshaderinc"
