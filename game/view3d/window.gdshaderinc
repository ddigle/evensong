#include "res://view3d/by_look.gdshaderinc"
// Soft bays (0..1) in the picture's own two directions at `w`, `many` of them to a unit: they stay where they are in the world.
float bays(vec3 w, float many) {
	vec2 to = by_look(w.xz);
	vec2 p = vec2(to.x, w.y - 0.5 * to.y) * many;
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9898, 78.233)), dot(i + vec2(1.0, 0.0), vec2(12.9898, 78.233)), dot(i + vec2(0.0, 1.0), vec2(12.9898, 78.233)), dot(i + 1.0, vec2(12.9898, 78.233)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}
// The round window through what stands before the player: how much of the point `w` is left out so that he shows, seen from `cam`. `hero_`: the middle of his body.
float window_at(vec3 w, vec3 cam, vec3 hero_) {
	vec3 ray = hero_ - cam;
	ray /= length(ray);
	vec3 q = w - cam;
	float along = dot(q, ray);
	float off = length(q - ray * along);
	vec2 wide = look_turn.y == 0.0 ? vec2(1.9, 1.05) : vec2(1.28, 1.0);    // PROVISIONAL (by eye): turned (MapCam.MA) he is half as large again in the picture, and a wall at his side stands before him by a corner
	float most = look_turn.y == 0.0 ? 0.82 : 1.0;    // PROVISIONAL (by eye): there, of whole dots, what was left are specks on his face and round him: a clean hole, as the houses have
	return smoothstep(wide.x, wide.y, off) * smoothstep(0.0, 0.2, by_look(w.xz - hero_.xz).y) * step(hero_.y - 0.2, w.y) * most;    // all that stands before him, however near; nothing lower than his waist
}
// PROVISIONAL (by eye): how near before him (units) a wall is beside him rather, and from where on it is before him; there the window is so much of its own width.
const vec3 BESIDE_HIM = vec3(0.1, 0.9, 0.5);
// The window through a wall. What runs past him at his side, or ends beside him at a doorway, is before him by a corner only and hides nothing of him: it was bitten into.
float wall_at(vec3 w, vec3 cam, vec3 hero_) {
	if (look_dots < 1.5) {
		return window_at(w, cam, hero_);
	}
	vec3 ray = normalize(hero_ - cam), off = w - hero_;
	off -= ray * dot(off, ray);
	float wide = mix(BESIDE_HIM.z, 1.0, smoothstep(BESIDE_HIM.x, BESIDE_HIM.y, by_look(w.xz - hero_.xz).y));
	return min(window_at(w, cam, hero_), smoothstep(1.28, 1.0, length(off) / wide));
}
// PROVISIONAL (by eye): so far at the least, so much more for the lightest tone, and for the bays.
const vec3 RIM_FROM = vec3(0.06, 0.42, 0.46);
const float LEAF = 9.0;    // PROVISIONAL (by eye): so many leaves to a unit
// How far the window has to be open for a dot of this tone (0 dark .. 1) at `w` to be left out. By a net of dots the rim was a grey seam round the hole; where the
// picture is of whole ones (look_dots > 1.5) it opens along what is painted, the dark between two leaves first, and where all of it is dark in bays as wide as a leaf.
float rim_at(float tone, vec3 w) {
	return RIM_FROM.x + RIM_FROM.y * clamp(tone, 0.0, 1.0) + RIM_FROM.z * bays(w, LEAF);
}
bool opens(float open_by, float tone, vec3 w) {
	return open_by > RIM_FROM.x && open_by > rim_at(tone, w);
}
// PROVISIONAL (by eye): how much of its light the cut through a thing keeps, and how far (of the window's own measure) it is from one dot to the next, at the window's ends
// and in its middle: reckoned from how steep it is there, for the dots beside one may be gone and then tell nothing.
const vec3 CUT = vec3(0.3, 0.04, 0.12);
// What is left of the light of a dot of stone or wood that stays: beside the opening it is the cut itself, a dot wide and dark, else the hole looked rubbed out.
float by_cut(float open_by, float tone, vec3 w) {
	if (look_dots < 1.5 || open_by <= 0.0) {
		return 1.0;
	}
	return rim_at(tone, w) - open_by < mix(CUT.y, CUT.z, 2.0 * sqrt(open_by * (1.0 - min(open_by, 1.0)))) ? CUT.x : 1.0;
}
// The same no larger than he is himself, for a thing one is to know by its shape: a tree's trunk too, or its crown hung in the air over him who fells it.
float slim_at(vec3 w, vec3 cam, vec3 hero_, float half_, float past) {
	vec3 ray = normalize(hero_ - cam);
	vec3 off = w - cam;
	off -= ray * dot(off, ray);
	float aside = dot(off, vec3(look_turn.x, 0.0, look_turn.y));
	float up = sqrt(max(dot(off, off) - aside * aside, 0.0));
	float tall = off.y < 0.0 ? 0.7 : 0.95;    // his feet are 0.54 under this middle of him: what is before them and lower in the picture stays
	return smoothstep(1.0, 0.78, length(vec2(aside / half_, up / tall)) - past) * smoothstep(0.0, 0.2, by_look(w.xz - hero_.xz).y);    // PROVISIONAL (by eye)
}
float body_at(vec3 w, vec3 cam, vec3 hero_) {
	return slim_at(w, cam, hero_, 0.62, 0.0);
}
// PROVISIONAL (judges): how far (of its own width) the window goes past himself in the bays of a crown, and how many of those there are to a unit: clumps of leaves. A
// clean round looked rubbed out. Not in stone, which it left in crumbs that hung in the air: there the cut shows instead (by_cut).
const vec2 WANDER = vec2(0.5, 3.2);
// PROVISIONAL (judges): so near to a tree's middle behind it (units aside) he is beside it, and behind it; so far from its middle its leaves stay beside him, and give way.
const vec4 BEHIND = vec4(0.62, 0.34, 0.35, 0.6);
// PROVISIONAL (judges): half the width of the arch a crown opens over who is behind its trunk, how high over his middle, and how far that goes past itself in the bays.
const vec3 ARCH = vec3(1.15, 1.1, 0.3);
const vec2 ARCH_NEAR = vec2(4.2, 2.9);    // PROVISIONAL (by eye): so far before him (units) the tree stands for which it has closed, and is whole: three tiles off it was all the crown
const vec2 NO_TRUNK = vec2(1.0e4, -1.0e4);    // of a bush: far aside, from either look (1, 1 is the way to the turned camera)
// The window through the leaves over a trunk that stands at `foot` (NO_TRUNK: a bush's). Where the picture is of whole dots it is no larger than he is, by the clumps: as
// wide as a wall's it took the underside off every tree he stood beside with his axe, though it hung over his head and hid nothing of him. Right behind a trunk, which is
// cut there, the crown is an arch over him instead, and under its spring nothing is left: a strand of leaves hung down at his side.
float crown_at(vec3 w, vec2 foot, vec3 cam, vec3 hero_) {
	if (look_dots < 1.5) {
		return window_at(w, cam, hero_);
	}
	vec2 lies = by_look(w.xz - hero_.xz);
	if (lies.y < 0.0 || abs(lies.x) > 3.0) {    // as most leaves of a picture
		return 0.0;
	}
	float wild = bays(w, WANDER.y);
	float behind = smoothstep(BEHIND.x, BEHIND.y, abs(by_look(foot - hero_.xz).x));
	float beside = smoothstep(BEHIND.z, BEHIND.w, abs(by_look(w.xz - foot).x));    // what grows round the trunk stays but for himself, or a branch sticks out of it, bare
	vec3 ray = normalize(hero_ - cam);
	vec3 off = w - cam;
	off -= ray * dot(off, ray);
	float side = dot(off, vec3(look_turn.x, 0.0, look_turn.y));
	float up = sqrt(max(dot(off, off) - side * side, 0.0));
	float near = max(smoothstep(ARCH_NEAR.x, ARCH_NEAR.y, by_look(foot - hero_.xz).y), 0.05);
	float round_ = off.y > 0.0 ? length(vec2(side / ARCH.x, up / ARCH.y)) / near : max(abs(side) / (ARCH.x + up) / near, up / (0.7 + 2.5 * near));    // to his feet as it closes, or a slit was left
	float arch = smoothstep(1.0, 0.8, round_ - ARCH.z * wild) * step(0.051, near);
	arch *= behind * smoothstep(0.0, 0.2, lies.y) * step(hero_.y - 0.2, w.y);
	return max(max(slim_at(w, cam, hero_, 0.5, 0.0), slim_at(w, cam, hero_, 0.72, WANDER.x * wild) * max(beside, behind)), arch);
}
// PROVISIONAL (by eye): he stands so near to the middle behind a trunk (units aside) that it is cut through, all of it and none; and how far to his side it gives way where it is
// not: no more than his shoulder, for of a trunk half a unit wide a thorn was left.
const vec3 CUT_THROUGH = vec3(0.31, 0.36, 0.42);
// `foot`: where the trunk stands, `give` units off at the most. Cut through it is a stump well under his feet: cut at them he stood on it.
float trunk_at(vec3 w, vec2 foot, float give, vec3 cam, vec3 hero_) {
	if (look_dots < 1.5) {
		return window_at(w, cam, hero_);
	}
	return max(slim_at(w, cam, hero_, CUT_THROUGH.z, 0.0) * step(hero_.y - 0.2, w.y), window_at(w, cam, hero_) * smoothstep(CUT_THROUGH.y, CUT_THROUGH.x, abs(by_look(foot - hero_.xz).x) - give));
}
