shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_always, shadows_disabled, fog_disabled;
// over.gdshader while a new map is blurred before and behind the player: a letter is as far off as he is, for the blur goes by the depth that is there, and
// a name over the far woods was smeared with them. This is the part of it over what stands farther off; over_near.gdshader draws the rest after it.
#include "res://view3d/over.gdshaderinc"
