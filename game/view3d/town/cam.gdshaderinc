#ifndef TOWN_CAM
#define TOWN_CAM
// What the river village's shaders know of the picture: the fixed camera of the wide maps (MapCam.LAND; test_town3d.gd holds the two together), the player's feet, the village's clock and its sun.
const vec3 LOOK_FROM = vec3(0.0, 0.46330, 0.88620);    // towards the camera
const float PLAY_DEEP = 25.749;    // the player's feet's depth before the camera
const float PLAY_SLOPE = 1.12924;    // the ranges were told for a camera that looked down 38.3 degrees: how much deeper a place behind the player lies for this one
const float PLAY_HIDE = 1.18560;    // and how much farther a thing of the same height hides
const vec2 PLAY_EDGE = vec2(6.943, 1.126);    // the picture's lower edge: so far before the player on the ground, and so much more for a unit of height
const vec4 LAND = vec4(-29.5, -21.5, 30.5, 22.5);    // the village's cells (layout.json): from x, z to x, z; beyond lies the open land
// 1 on the village's land, 0 from `soft` units beyond its edge on.
float on_land(vec2 p, float soft) {
	vec2 past = max(max(LAND.xy - p, p - LAND.zw), 0.0);
	return 1.0 - smoothstep(0.0, soft, max(past.x, past.y));
}
global uniform vec3 hero;    // the middle of the player's body (View3D): .625 over the feet
#define FEET (hero - vec3(0.0, 0.625, 0.0))
global uniform float town_clock;    // seconds
global uniform vec3 town_sun;    // towards the sun or the moon
#endif
