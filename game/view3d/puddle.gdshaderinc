#include "by_look.gdshaderinc"    // and before this one zone.gdshaderinc: cloud_noise
// Rain that stands in the hollows of the open land, where the picture is of whole dots (ground.gdshader): every dot of it asks for those over it and the one under it as
// well, so the bank throws its shade on the far side, the near one has a line of light, and the sky lies on it in level strokes. PROVISIONAL, all numbers (by eye).
// Who has places where none may stand defines BARRED before it: a function of the world px, how much is taken from `hollow` there (town/laid.gdshader). NIGHT_BODY: below.
global uniform float wet;    // how much rain lies on the land (Weather.damp)
const vec3 IN_IT = vec3(0.27, 0.4, 0.6);    // the sky
const vec3 BY_NIGHT = vec3(0.43, 0.56, 0.84);    // and by night, when the moon makes it blue and a lamp beside it gold: its strokes, its rim and its rings
const vec2 DOTS = vec2(4.0, 2.0);    // dots of the picture to a px of the ground: across, and towards the camera
const float DAMP = 0.012;    // how far round the water the land is soaked, as `hollow` has it
const float FINE = 0.14;    // what the finest shape of its edge lifts it by at most
const float CRUMB = 0.04;    // and what only that lifts over the edge by more than this is no puddle: scraps of a few dots, which no one could make out
const vec2 TURN = vec2(0.5234, 0.8521);    // the cosine and the sine of it
const float FAR = 5.0;    // dots of the water under the far bank that have its shade
const vec2 DROPS = vec2(44.0, 22.0);    // a ring at a time in every such piece of the water (dots)
#ifndef NIGHT_BODY
#define NIGHT_BODY 0.08    // how much of that the rest of it has: less than the open land, or it was lines on the grass (town/laid.gdshader has lamplit ways)
#endif
const float ROW = 3.0;    // dots: in every so many lines of them one has strokes of the sky, now the upper one, now the lower
const vec2 STANDS = vec2(1.06, 0.72);    // over what the wide noises stand for water: on dry land (over all they have, so the first rain finds it empty) and in full rain

// How deep the water stands at dot `on` of the picture: under 0 there is none. Two wide noises, one turned against the other: one alone laid the same puddle every ten tiles.
float hollow(vec2 on) {
	vec2 g = (on + 0.5) / DOTS;
	vec2 px = g.x * look_turn + g.y * vec2(-look_turn.y, look_turn.x);
	float wide = 0.5 * textureLod(cloud_noise, px / 210.0 + vec2(0.31, 0.07), 0.0).r
			+ 0.5 * textureLod(cloud_noise, vec2(px.x * TURN.x - px.y * TURN.y, px.x * TURN.y + px.y * TURN.x) / 270.0 + vec2(0.6, 0.0), 0.0).r - mix(STANDS.x, STANDS.y, wet);
#ifdef BARRED
	wide -= BARRED(px);
#endif
	if (wide < -FINE - DAMP) {
		return wide;
	}
	return min(wide + CRUMB, wide + FINE * textureLod(cloud_noise, vec2(px.x * TURN.x + px.y * TURN.y, px.y * TURN.x - px.x * TURN.y) / 41.0, 0.0).r);
}

// The ring a drop makes on it: how much of it is at dot `on`.
float drop_ring(vec2 on) {
	vec2 cell = floor(on / DROPS);
	float turn = TIME * 1.3 + 17.0 * fract(sin(dot(cell, vec2(12.99, 78.23))) * 437.5);
	float k = fract(turn);
	vec2 mid = floor((cell + 0.3 + 0.4 * fract(vec2(floor(turn) * 0.37, floor(turn) * 0.71) + cell * 0.3)) * DROPS);
	return step(abs(length((on - mid) * vec2(1.0, 2.0)) - 2.0 - floor(k * 9.0)), 1.0) * (1.0 - k);
}

// The rain on the land at world px `px`: what it adds to the land's colour, and how much of that colour is left (.a; under a half of it where water stands).
// `falls`: how hard it does; `night`: 1 by night.
vec4 puddle(vec2 px, float falls, float night) {
	vec2 on = floor(by_look(px) * DOTS);
	float here = hollow(on);
	if (here < 0.0) {
		return vec4(vec3(0.0), here > -DAMP ? 0.74 : 1.0);
	}
	if (hollow(on - vec2(0.0, 1.0)) < 0.0) {
		return vec4(vec3(0.0), 0.24);
	}
	if (hollow(on - vec2(0.0, FAR)) < 0.0) {
		return vec4(IN_IT * 0.11, 0.22);
	}
	vec4 water = vec4(mix(IN_IT * 0.27, BY_NIGHT * NIGHT_BODY, night), 0.14);
	vec3 light = mix(IN_IT, BY_NIGHT * 1.45, night);
	float row = floor(on.y / ROW), odd = fract(sin(row * 12.99) * 437.5);
	if (on.y - row * ROW == floor(odd * ROW)) {
		float sky = textureLod(cloud_noise, vec2((on.x + floor(TIME * (1.0 + 2.0 * odd))) / 75.0 + odd * 7.0, odd * 31.0), 0.0).r;
		water = sky > 0.72 ? vec4(light, 0.0) : sky > 0.58 ? vec4(light * 0.55, 0.1) : water;
	}
	if (hollow(on + vec2(0.0, 1.0)) < 0.0) {
		water = vec4(light * 0.65, 0.14);
	}
	return mix(water, water * 0.6 + vec4(light * 0.85, 0.0), drop_ring(on) * falls);
}
