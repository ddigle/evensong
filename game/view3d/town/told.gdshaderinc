#ifndef TOWN_TOLD
#define TOWN_TOLD
// A warning on the village's ground is never covered: what grows before it leaves out the dots it would lie behind, and no tree shades it. After cam.gdshaderinc.
#include "res://view3d/warned.gdshaderinc"
global uniform vec2 flat_origin;
global uniform float ground_depth;
// Whether a dot at `p` (the world), seen from `eye`, stands before a warning. The ground is taken to be as high as the player's feet: on the other side of a rise
// it is a little off, and there one sees no warning over the edge anyway.
bool before_warning(vec3 p, vec3 eye) {
	return warned(ground_behind(p, eye, FEET.y, flat_origin, ground_depth)) > 0.4;
}
// How much of a warning lies at the place `p` of the ground.
float warning_at(vec3 p) {
	return warned(p.xz * vec2(16.0, 16.0 * ground_depth) + flat_origin) * (1.0 - smoothstep(0.10, 0.25, abs(p.y - FEET.y)));
}
#endif
