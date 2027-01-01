// What the solids' shaders share (solid, burning; after zone.gdshaderinc): pixel textures kept crisp at any size, the wind, and the holes for whoever stands behind.
#include "window.gdshaderinc"
global uniform vec3 hero;
global uniform float gale;    // the wind over the ordinary (Weather)
instance uniform float veils = 1.0;    // 0: too low to hide anyone, so no hole is made in it; 2: it stands by itself, and the hole is no larger than he is, and between them on its way (Cards3D._open_wide)
instance uniform float thin = 1.0;    // a tree with an enemy behind it: how much of it is drawn
instance uniform float tree_tall = 0.0;    // a tree: how high its model is (units); else 0
// Where its middle is (z: the models stand on the back edge of their tile), PROVISIONAL (by eye): so far round it what is seen of a tree is its trunk; up to where that is
// bare, and up to where the leaves round it hold its crown (units).
const vec4 TRUNK = vec4(-0.5, 0.5, 1.7, 3.1);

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

// A tree that gives way because somebody stands behind it: where the picture is of whole dots its leaves go from the top down, a clump at a time, and what is left is its
// stump. A net of holes over all of it was dots on the grass, not a tree. STUB: how high that is (units, by eye); LEAST: VillageView.BEHIND_ALPHA.
const float STUB = 1.2;
const float LEAST = 0.4;
// Whether the point `at` of it (its own units; `w` in the world) has given way.
bool gives_way(float grain, vec3 at, vec3 w) {
	if (look_dots < 1.5 || tree_tall <= 0.0) {
		return grain > thin;
	}
	float part = clamp((thin - LEAST) / (1.0 - LEAST), 0.0, 1.0);
	return thin < 1.0 && at.y + (bays(w, WANDER.y) - 0.5) * mix(0.3, 1.6, part) > mix(STUB, tree_tall + 0.85, part);
}

// Whether the point `at` is in the crown of a tree, not in its bare trunk.
bool in_leaves(vec3 at) {
	return tree_tall > 0.0 && (at.y >= TRUNK.z || length(at.xz - vec2(0.0, TRUNK.x)) >= TRUNK.y);
}

// How far the window is open at the point `w` (`at` in the model's own units), from `cam`: round the player behind it, in a tree's trunk and in what stands by itself no wider than he is (of a way down only its black floor was left), and in
// its crown by the clumps of its leaves, as in the village's.
float open_at(vec3 w, vec3 at, vec3 cam) {
	if (veils < 0.5) {
		return 0.0;
	}
	if (look_dots < 1.5) {
		return window_at(w, cam, hero);
	}
	if (tree_tall <= 0.0) {
		float by = wall_at(w, cam, hero);
		return veils > 1.0 ? mix(by, body_at(w, cam, hero), veils - 1.0) : by;
	}
	vec2 aside = at.xz - vec2(0.0, TRUNK.x);    // (a tree that stands is not turned)
	bool stem = length(aside) < TRUNK.y && at.y < TRUNK.w;
	float by = stem ? trunk_at(w, w.xz - aside, 0.0, cam, hero) : 0.0;
	if (!in_leaves(at)) {
		return by;
	}
	float leaves = window_through(w, cam, hero, true);
	if (stem) {    // these go with the crown over them: left alone they were a bush on a stick, and without them the crown hung in the air over him who fells it
		leaves *= window_at(w + vec3(-aside.x, TRUNK.w - at.y, -aside.y), cam, hero);
	}
	return max(by, leaves);
}

// What the cut leaves of the light of the point `w` (`at` in the model) of the colour `c` (window.gdshaderinc's by_cut). Leaves have none: a line round them was a ring.
float cut_of(float open_by, vec3 w, vec3 at, vec3 c) {
	return in_leaves(at) ? 1.0 : by_cut(open_by, stone_tone(c), w);
}

// Whether the point `w`, of the colour `c`, is left out so that the player behind it shows.
bool holed(float open_by, vec3 w, float grain, vec3 c) {
	return look_dots > 1.5 ? opens(open_by, stone_tone(c), w) : open_by > grain;
}
