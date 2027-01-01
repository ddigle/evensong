#ifndef TOWN_CAM
#define TOWN_CAM
// What the river village's shaders know of the picture: the camera that follows the player (MapCam.tell; test_town3d.gd holds what LAND tells to what the art was made with), the player's
// feet, the village's clock and its sun.
#include "res://view3d/by_look.gdshaderinc"
global uniform vec3 look_from;    // towards the camera
global uniform vec4 play_cam;
global uniform vec2 play_edge;
#define LOOK_FROM look_from
// the player's feet's depth before the camera
#define PLAY_DEEP play_cam.x
// the ranges were told for a camera that looked down 38.3 degrees: how much deeper a place behind the player lies for this one
#define PLAY_SLOPE play_cam.y
// and how much farther a thing of the same height hides
#define PLAY_HIDE play_cam.z
// 1: what stands far before the player is a blur, 0: this picture has none
#define PLAY_BLUR play_cam.w
// the picture's lower edge: so far before the player on the ground, and so much more for a unit of height
#define PLAY_EDGE play_edge
const vec4 LAND = vec4(-29.5, -21.5, 30.5, 22.5);    // the village's cells (layout.json): from x, z to x, z; beyond lies the open land
// 1 on the village's land, 0 from `soft` units beyond its edge on.
float on_land(vec2 p, float soft) {
	vec2 past = max(max(LAND.xy - p, p - LAND.zw), 0.0);
	return 1.0 - smoothstep(0.0, soft, max(past.x, past.y));
}
// What a corner of the spots' net has, 0 .. 1. Out of whole numbers: by the fraction of a great sine the same corner came out otherwise from the cell beside it, and the
// spots broke off along the net: the village's land ended in straight steps.
float corner_(ivec2 at_) {
	uint x = uint(at_.x + 32768) * 374761393u + uint(at_.y + 32768) * 668265263u;
	x = (x ^ (x >> 13u)) * 1274126177u;
	return float((x ^ (x >> 16u)) & 0xffffffu) / 16777215.0;
}
float lumps_(vec2 p) {    // soft spots, 0 .. 1
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(corner_(i), corner_(i + ivec2(1, 0)), f.x), mix(corner_(i + ivec2(0, 1)), corner_(i + 1), f.x), f.y);
}
// The same for the light and the shade under the village's trees: to the west, the south and the east they end in lumps, as crowns throw them, not along the line of its land. PROVISIONAL (by eye).
float under_trees(vec2 p) {
	float in_ = min(min(p.x - LAND.x, LAND.z - p.x), LAND.w - p.y);
	return (1.0 - smoothstep(0.0, 3.0, LAND.y - p.y)) * smoothstep(-0.7, 0.7, in_ + 2.8 - 4.6 * lumps_(p * 0.34) - 0.9 * lumps_(p * 1.3));
}
global uniform vec3 hero;    // the middle of the player's body (View3D): .625 over the feet
#define FEET (hero - vec3(0.0, 0.625, 0.0))
global uniform float town_clock;    // seconds
global uniform vec3 town_sun;    // towards the sun or the moon
global uniform float overcast;    // how much of the sky the rain or the fog has closed (View3D._set_sky): the sun's patches fade with it
const float VEILED = 0.6;    // so much of them. PROVISIONAL (by eye)
// A building's foot, half `h.x` broad and `h.y` deep, its middle `to` from the player, as the camera has it: how far he stands beside its middle and how much of it lies to that side; where his
// way toward the camera comes into it and leaves it; and its corner that is nearest to the camera.
struct Foot { float aside; float wide; float enters; float leaves; float front; };
Foot foot_of(vec2 to, vec2 h) {
	vec2 way = vec2(-look_turn.y, look_turn.x);
	vec2 rel = by_look(to);
	Foot f;
	f.aside = abs(rel.x);
	f.wide = dot(h, abs(look_turn));
	f.front = rel.y + dot(h, abs(way));
	vec2 q = -(look_turn * clamp(rel.x, 0.05 - f.wide, f.wide - 0.05) + way * rel.y) * sign(way);
	vec2 much_ = max(abs(way), vec2(0.0001));    // a side he goes along is never met
	vec2 in_ = (-h - q) / much_, out_ = (h - q) / much_;
	f.enters = max(in_.x, in_.y);
	f.leaves = min(out_.x, out_.y);
	return f;
}
#endif
