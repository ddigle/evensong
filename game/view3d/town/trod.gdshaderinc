#ifndef TOWN_TROD
#define TOWN_TROD
// Who walks through the village's beds is seen down to the ankles: what grows before them, or where they stand, is no higher in the picture than that, and rises again behind them.
// As many as the wild ones give way to (card.gdshader), told by Town3D.tread. After told.gdshaderinc.
uniform vec4 trod_by[16];    // Decor3D.FEET: x and z where they are, and of where it has not risen yet behind them; in the map's units
uniform int trod_n = 0;
// PROVISIONAL (by eye), units:
const float ANKLE = 0.16;
const float UNEVEN = 0.14;    // one plant this much higher than another: no mown edge
const float BESIDE = 0.38;    // so far to each side of them, and by BESIDE_TO as high as ever
const float BESIDE_TO = 0.8;
const float BEHIND_TO = 0.35;
const float ON_LAND = 0.2;    // what has its foot higher than that over the land grows on a bush or a wall
// How low a plant `high` units high has to be for one who is `off` from it, as the camera has it (x aside, y before them); `much`: how far they are still there.
float below(vec2 off, float high, float ankle, float rises, float much) {
	much *= (1.0 - smoothstep(BESIDE, BESIDE_TO, abs(off.x))) * smoothstep(-BEHIND_TO, -0.1, off.y);
	return mix(high, min(high, ankle + max(off.y, 0.0) * rises), much);
}
// How high a plant `high` units high at `root` (the world) stands now; `own` 0 .. 1: which of them it is.
float stands_at(vec3 root, float high, float own) {
	float least = high;
	if (root.y - land_at(root.xz) > ON_LAND) {
		return high;
	}
	float ankle = ANKLE + UNEVEN * own;
	vec2 at = root.xz + flat_origin / vec2(16.0, 16.0 * ground_depth);
	float rises = LOOK_FROM.y / length(LOOK_FROM.xz);    // what stands a unit nearer to the camera may be so much higher, and hides no more
	for (int i = 0; i < trod_n; i++) {
		vec2 from = at - trod_by[i].xy;
		vec2 back = trod_by[i].zw - trod_by[i].xy;
		float t = clamp(dot(from, back) / max(dot(back, back), 1e-4), 0.0, 1.0);
		least = min(least, below(by_look(from), high, ankle, rises, 1.0));    // where they are, and by itself where they have been: what stands before them may be both
		least = min(least, below(by_look(from - back * t), high, ankle, rises, 1.0 - t * min(length(back), 1.0)));
	}
	return least;
}
#endif
