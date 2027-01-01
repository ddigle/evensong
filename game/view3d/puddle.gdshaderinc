#include "by_look.gdshaderinc"    // and before this one zone.gdshaderinc: cloud_noise
// Rain that stands in the hollows of the open land, where the picture is of whole dots (ground.gdshader): every dot of it asks for those over it and the one under it as
// well, so the bank throws its shade on the far side, the near one has a line of light, and the sky lies on it in level strokes. PROVISIONAL, all numbers (by eye).
global uniform float wet;    // how much rain lies on the land (Weather.damp)
const vec3 IN_IT = vec3(0.27, 0.4, 0.6);    // the sky
const vec2 DOTS = vec2(4.0, 2.0);    // dots of the picture to a px of the ground: across, and towards the camera
const float DAMP = 0.022;    // how far round the water the land is soaked, as `hollow` has it
const float CRUMB = 0.1;    // what only its fine shape (up to 0.17) lifts over the edge by more than this is no puddle: scraps of a few dots, which no one could make out
const float FAR = 5.0;    // dots of the water under the far bank that have its shade
const vec2 DROPS = vec2(44.0, 22.0);    // a ring at a time in every such piece of the water (dots)
const float BY_NIGHT = 0.9;    // how much more of the sky its strokes, its rim and its rings have by night, when all the land is as blue in the rain
const float ROW = 3.0;    // dots: in every so many lines of them one has strokes of the sky, now the upper one, now the lower
const vec2 EDGE = vec2(1.12, 0.83);    // over what `hollow`'s picture stands for water: on dry land (over all it has, so the first rain finds it empty) and in full rain

// How deep the water stands at dot `on` of the picture: under 0 there is none.
float hollow(vec2 on) {
	vec2 g = (on + 0.5) / DOTS;
	vec2 px = g.x * look_turn + g.y * vec2(-look_turn.y, look_turn.x);
	float wide = textureLod(cloud_noise, px / 170.0 + vec2(0.31, 0.07), 0.0).r - mix(EDGE.x, EDGE.y, wet);
	return min(wide + CRUMB, wide + 0.12 * textureLod(cloud_noise, px / 45.0, 0.0).r + 0.05 * textureLod(cloud_noise, px / 13.0, 0.0).r);
}

// The ring a drop makes on it: how much of it is at dot `on`.
float drop_ring(vec2 on) {
	vec2 cell = floor(on / DROPS);
	float turn = TIME * 1.3 + 17.0 * fract(sin(dot(cell, vec2(12.99, 78.23))) * 437.5);
	float k = fract(turn);
	vec2 mid = floor((cell + 0.3 + 0.4 * fract(vec2(floor(turn) * 0.37, floor(turn) * 0.71) + cell * 0.3)) * DROPS);
	return step(abs(length((on - mid) * vec2(1.0, 2.0)) - 2.0 - floor(k * 9.0)), 1.0) * (1.0 - k);
}

// The land's colour `c` at world px `px`, in the rain. `falls`: how hard it does; `night`: 1 by night; `dry`: 0 where water stands.
vec3 puddle(vec3 c, vec2 px, float falls, float night, out float dry) {
	vec2 on = floor(by_look(px) * DOTS);
	float here = hollow(on);
	dry = step(here, 0.0);
	if (here < 0.0) {
		return c * (here > -DAMP ? 0.74 : 1.0);
	}
	if (hollow(on - vec2(0.0, 1.0)) < 0.0) {
		return c * 0.24;
	}
	if (hollow(on - vec2(0.0, FAR)) < 0.0) {
		return c * 0.22 + IN_IT * 0.11;
	}
	vec3 water = c * 0.2 + IN_IT * mix(0.25, 0.1, night);    // by night darker than the land: as light as that it was lines on the grass
	vec3 light = IN_IT * (1.0 + BY_NIGHT * night);
	float row = floor(on.y / ROW), odd = fract(sin(row * 12.99) * 437.5);
	if (on.y - row * ROW == floor(odd * ROW)) {
		float sky = textureLod(cloud_noise, vec2((on.x + floor(TIME * (1.0 + 2.0 * odd))) / 75.0 + odd * 7.0, odd * 31.0), 0.0).r;
		water = sky > 0.72 ? light : sky > 0.58 ? c * 0.1 + light * 0.55 : water;
	}
	if (hollow(on + vec2(0.0, 1.0)) < 0.0) {
		water = c * 0.2 + light * 0.65;
	}
	return mix(water, water * 0.6 + light * 0.85, drop_ring(on) * falls);
}
