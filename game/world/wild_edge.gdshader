shader_type canvas_item;
// What the ground is where the picture is of whole dots (GroundView.run_wild): the tiles' own px are not shown at all. The corrupted land is one colour here, tilled soil
// the same (ash_flat.gdshaderinc), for the floors have their dots (ash.gdshaderinc), and the meadow is nothing, for it lies under this picture (ground.gdshader; the river
// village's painted land). The edge between the meadow and the corrupted land wanders: a tile's own goes by the grid, and single tiles were beads on a string. The place
// asked for is a few px off, by a noise. A field keeps to its tiles, only its rim is uneven.
#include "ash_flat.gdshaderinc"
uniform sampler2D land : filter_nearest, repeat_disable;    // a texel a tile: red its terrain (0 meadow, 1 corrupted, between them tilled), green: an edge may be near
// PROVISIONAL, all of these (by eye). How far it wanders (px), by a slow noise and a quick one, and over how many px those change. Together under 7: `green` knows of the
// tiles right beside alone.
const vec2 WANDER = vec2(5.0, 1.8);
const vec2 OVER = vec2(19.0, 5.0);
const float CUT = 0.42;    // under a half: a single tile is no less than it was
const float LIP = 0.34;    // how much darker the meadow's last px is where the land beyond it is nearer to the camera (right and down on the map), and UNDER the bare
// ground's first beneath it. On its other side blades stand before the land (ash.gdshaderinc).
const float UNDER = 0.72;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p, float n) {
	vec3 q = fract(vec3(p.xyx) * 0.1031 + n * 0.137);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p, float n) {
	vec2 a = floor(p);
	vec2 f = p - a;
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(hash(a, n), hash(a + vec2(1.0, 0.0), n), f.x), mix(hash(a + vec2(0.0, 1.0), n), hash(a + vec2(1.0), n), f.x), f.y) * 2.0 - 1.0;
}

// Past the map it is meadow (WorldData.OUTSIDE_TERRAIN).
float terrain(ivec2 c) {
	return c == clamp(c, ivec2(0), textureSize(land, 0) - 1) ? texelFetch(land, c, 0).r : 0.0;
}

// Whether a px of tile `c` has an edge within its reach: green stays where there was one once, and is set deep in the corrupted land too.
bool by_edge(ivec2 c) {
	vec2 own = texelFetch(land, clamp(c, ivec2(0), textureSize(land, 0) - 1), 0).rg;
	if (own.g < 0.5) {
		return false;
	}
	for (int i = 0; i < 9; i++) {
		if (abs(terrain(c + ivec2(i % 3 - 1, i / 3 - 1)) - own.r) > 0.1) {
			return true;
		}
	}
	return false;
}

// Whether px `at` is corrupted: 0 or 1; -1: a field is by it.
float bad(vec2 at) {
	at += vec2(noise(at / OVER.x, 1.0), noise(at / OVER.x, 2.0)) * WANDER.x + vec2(noise(at / OVER.y, 3.0), noise(at / OVER.y, 4.0)) * WANDER.y;
	vec2 c = at / 16.0 - 0.5;
	ivec2 i = ivec2(floor(c));
	vec4 t = vec4(terrain(i), terrain(i + ivec2(1, 0)), terrain(i + ivec2(0, 1)), terrain(i + ivec2(1)));
	if (any(lessThan(abs(t - 0.5), vec4(0.3)))) {
		return -1.0;
	}
	vec2 f = fract(c);
	f *= f * (3.0 - 2.0 * f);
	return step(CUT, mix(mix(t.x, t.y, f.x), mix(t.z, t.w, f.x), f.y));
}

// How far a field's rim lies within its tiles where it ends (px): at least, and as much more by a noise. PROVISIONAL (by eye).
const vec2 RIM_IN = vec2(0.3, 1.7);

bool field(ivec2 c) {
	return abs(terrain(c) - 0.5) < 0.3;
}

// Whether px `at` is of a field: 0 or 1.
float tilled(vec2 at) {
	ivec2 c = ivec2(floor(at / 16.0));
	if (!field(c)) {
		return 0.0;
	}
	vec2 f = at - vec2(c) * 16.0;
	float rim = RIM_IN.x + RIM_IN.y * (0.5 + 0.5 * noise(at / 3.3, 5.0));
	vec4 to = vec4(f.x, 16.0 - f.x, f.y, 16.0 - f.y) + 16.0 * vec4(float(field(c - ivec2(1, 0))), float(field(c + ivec2(1, 0))), float(field(c - ivec2(0, 1))),
			float(field(c + ivec2(0, 1))));    // how far to each side it ends on
	float corner = min(to.x, to.y) + min(to.z, to.w);    // a corner is round
	return step(rim, min(min(to.x, to.y), min(to.z, to.w))) * step(rim + 2.5, corner);
}

void fragment() {
	vec2 at = floor(world) + 0.5;
	ivec2 c = ivec2(floor(at / 16.0));
	bool its = terrain(c) > 0.9;
	float here = by_edge(c) ? bad(at) : -1.0;
	if (here > -0.5) {
		if (here > 0.5) {
			float over = min(min(abs(bad(at - vec2(1.0, 0.0))), abs(bad(at - vec2(0.0, 1.0)))), abs(bad(at - vec2(1.0))));
			COLOR = vec4(ASH_FLAT * mix(UNDER, 1.0, over), ASH_SHARE);
		} else {
			float by = max(bad(at + vec2(1.0, 0.0)), bad(at + vec2(0.0, 1.0)));
			COLOR = vec4(vec3(0.0), LIP * max(by, 0.0));
		}
	} else if (its) {
		COLOR = vec4(ASH_FLAT, ASH_SHARE);
	} else if (tilled(at) > 0.5) {
		float over = min(min(tilled(at - vec2(1.0, 0.0)), tilled(at - vec2(0.0, 1.0))), tilled(at - vec2(1.0)));
		COLOR = vec4(ASH_FLAT * mix(UNDER, 1.0, over), ASH_SHARE);
	} else {
		COLOR = vec4(vec3(0.0), LIP * max(tilled(at + vec2(1.0, 0.0)), tilled(at + vec2(0.0, 1.0))));
	}
}
