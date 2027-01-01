shader_type canvas_item;
// The edge between the meadow and the corrupted land where the picture is of whole dots (GroundView.run_wild). A tile's own edge goes by the grid: single tiles were
// beads on a string, and the flower in every one of them stood in rows. Here both paintings go right up to it, and it wanders: the place asked for is a few px off, by a
// noise. What is near no edge, and what touches a field, stays as the tiles have it. The corrupted land itself is one colour here (ash_flat.gdshaderinc).
#include "ash_flat.gdshaderinc"
uniform sampler2D land : filter_nearest, repeat_disable;    // a texel a tile: red its terrain (0 meadow, 1 corrupted, between them a field), green: an edge may be near
uniform sampler2D meadow : source_color, filter_nearest, repeat_enable;
// PROVISIONAL, all of these (by eye). How far it wanders (px), by a slow noise and a quick one, and over how many px those change. Together under 7: `green` knows of the
// tiles right beside alone.
const vec2 WANDER = vec2(5.0, 1.8);
const vec2 OVER = vec2(19.0, 5.0);
const float CUT = 0.42;    // under a half: a single tile is no less than it was
const vec3 LIP = vec3(0.62, 0.72, 0.6);    // the meadow's last px where the land beyond it is nearer to the camera (right and down on the map), and the bare ground's
// first beneath it. On its other side blades stand before the land (ash.gdshaderinc).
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

// A px of the corrupted land as the tiles paint it: grey, or violet.
bool ashen(vec3 c) {
	return c.g < c.r && c.r - c.b < 0.11;
}

void fragment() {
	vec2 at = floor(world) + 0.5;
	bool its = terrain(ivec2(floor(at / 16.0))) > 0.9;
	if (by_edge(ivec2(floor(at / 16.0)))) {
		float here = bad(at);
		if (here > 0.5) {
			float over = min(min(abs(bad(at - vec2(1.0, 0.0))), abs(bad(at - vec2(0.0, 1.0)))), abs(bad(at - vec2(1.0))));
			COLOR = vec4(ASH_FLAT * mix(UNDER, 1.0, over), ASH_SHARE);
		} else if (here > -0.5) {
			float by = max(bad(at + vec2(1.0, 0.0)), bad(at + vec2(0.0, 1.0)));
			COLOR.rgb = textureLod(meadow, at / 512.0, 0.0).rgb * mix(vec3(1.0), LIP, max(by, 0.0));
		} else if (its && ashen(COLOR.rgb)) {
			COLOR = vec4(ASH_FLAT, ASH_SHARE);
		}
	} else if (its) {
		COLOR = vec4(ASH_FLAT, ASH_SHARE);
	}
}
