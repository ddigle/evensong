#ifndef TOWN_TOLD
#define TOWN_TOLD
// A warning on the village's ground is never covered: what grows before it leaves out the dots it would lie behind, and no tree shades it. After cam.gdshaderinc.
#include "res://view3d/warned.gdshaderinc"
global uniform vec2 flat_origin;
global uniform float ground_depth;
uniform sampler2D told_land : filter_linear, repeat_disable, hint_default_black;    // how high the land is, 1 = the hill: pools.gdshader's own (Town3D)
uniform vec4 told_box = vec4(0.0, 0.0, 1.0, 1.0);    // x0, z0, wide, deep: units
uniform float told_hill = 1.2;    // units
float land_at(vec2 at) {
	return 0.03 + told_hill * textureLod(told_land, (at - told_box.xy) / told_box.zw, 0.0).r;
}
// Whether a dot at `p` (the world), seen from `eye`, stands before a warning. How high the ground behind it is, is asked where one looks past it from here.
bool before_warning(vec3 p, vec3 eye) {
	if (!signs_any) {
		return false;
	}
	vec3 way = p - eye;
	float high = land_at(p.xz + way.xz * (min(land_at(p.xz), p.y) - p.y) / min(way.y, -0.01));
	return high < p.y + 0.2 && warned(ground_behind(p, eye, min(high, p.y), flat_origin, ground_depth)) > 0.4;
}
// How much of a warning lies at the place `p` of the ground, or of a bridge the player is on.
float warning_at(vec3 p) {
	if (!signs_any) {
		return 0.0;
	}
	float over = min(abs(p.y - land_at(p.xz)), abs(p.y - FEET.y));
	return over < 0.25 ? warned(p.xz * vec2(16.0, 16.0 * ground_depth) + flat_origin) * (1.0 - smoothstep(0.10, 0.25, over)) : 0.0;
}
#endif
