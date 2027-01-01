// What the solids' shaders share (solid, burning; after zone.gdshaderinc): pixel textures kept crisp at any size, the wind, and the holes for whoever stands behind.
#include "window.gdshaderinc"
global uniform vec3 hero;
global uniform float gale;    // the wind over the ordinary (Weather)
instance uniform float veils = 1.0;    // 0: too low to hide anyone, so no hole is made in it
instance uniform float thin = 1.0;    // a tree with an enemy behind it: how much of it is drawn

vec4 crisp(sampler2D tex, vec2 uv) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 px = uv * size;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	return textureLod(tex, px / size, 0.0);
}

// How far the wind moves point `v` of a model that stands on `at` to the side; `give`: how much it gives (UV2.x).
float sway(vec3 v, vec3 at, float give, float now) {
	float t = now * 1.25 - at.x * 0.35 - at.z * 0.2 - v.x * 0.5;
	float gust = 0.6 + 0.4 * sin(now * 0.31 - at.x * 0.06);
	return give * gust * (sin(t) * (1.0 + 0.6 * gale) + 0.35 * sin(t * 2.7 + v.y) * (1.0 + gale) + gale * 1.2);
}

float grain_at(vec2 frag) {
	ivec2 b = ivec2(frag / 2.0) % 4;
	return (bayer[b.y * 4 + b.x] + 0.5) / 16.0;
}

const float RIM_TONE = 1.3;    // PROVISIONAL (by eye): hardly any stone is white (window.gdshaderinc's rim_at)

float stone_tone(vec3 c) {
	return RIM_TONE * sqrt(dot(c, vec3(0.3, 0.6, 0.1)));
}

// What the cut leaves of the light of the point `w` of the colour `c` (window.gdshaderinc's by_cut).
float cut_of(vec3 w, vec3 cam, vec3 c) {
	return veils < 0.5 ? 1.0 : by_cut(window_at(w, cam, hero), stone_tone(c), w);
}

// Whether the point `w`, of the colour `c`, is left out so that the player behind it shows (from `cam`).
bool holed(vec3 w, vec3 cam, float grain, vec3 c) {
	if (veils < 0.5) {
		return false;
	}
	float open_by = window_at(w, cam, hero);
	return look_dots > 1.5 ? opens(open_by, stone_tone(c), w) : open_by > grain;
}
