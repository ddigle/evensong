shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
stencil_mode read, compare_not_equal, 2;    // not over the folk (Cards3D.marking): past_roof would draw it before them all
#include "zone.gdshaderinc"
#define LIES_UNDER
#include "warned.gdshaderinc"
global uniform float past_roof;    // > 0: so much nearer (units) is drawn what warns while this machine's player is behind a roof (Roofs)
// Pools3D: a corruption pool. Its cloth follows the ground (BurningGround3D.cloth). A dot of the picture is a quarter of a px. Numbers PROVISIONAL (by eye).
const float PAST = 6.0;    // Pools3D.PAST
// What the roots spit (fine_tail.gdshaderinc), as light: the palest first.
const vec3 SLIME[5] = { vec3(0.761, 0.807, 0.216), vec3(0.434, 0.552, 0.065), vec3(0.188, 0.289, 0.032), vec3(0.069, 0.122, 0.020), vec3(0.013, 0.023, 0.007) };
const vec3 DEEP = vec3(0.006, 0.008, 0.007);
const int BUBBLES = 7;
const int FOAM = 15;
uniform float hot = 1.0;    // Pools3D.HOT_ABOVE
instance uniform vec4 own;    // phase, how far it hurts (px), how much of it has come (0..1), how much is left of its last moments (1..0)
instance uniform float dark;    // somebody's body stands in it, and has to be read on it (HereticKindsView.OCCUPIED_POOL)
varying vec2 at;    // px from its middle
varying vec2 map;
varying flat vec2 right;    // which way on the map is to the right in the picture

float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	at = (UV - 0.5) * 2.0 * (own.y + PAST);
	right = normalize(INV_VIEW_MATRIX[0].xz);
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(w.xyz);
	// drawn as if it lay a little nearer, as aim_mark.gdshaderinc does
	vec4 v = VIEW_MATRIX * w;
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.2 + past_roof, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

// A bubble of `size` px that stands `d` px off (in the picture: to the right, down): its tone (SLIME), or -1.
int bubble(vec2 d, float size) {
	float low = d.y > 0.0 ? 2.0 : 1.0;    // round above; below it ends in the ring it stands in
	float r = length(d * vec2(1.0, low));
	if (r > size + 0.25) {
		return -1;
	}
	if (r > size - 0.05) {
		return 4;
	}
	vec2 shine = d - vec2(-0.36, -0.46) * size;
	if (length(shine) < max(size * 0.2, 0.2)) {
		return 0;
	}
	return r > size - 0.42 && d.x + d.y > 0.0 ? 1 : r > size * 0.55 ? 2 : 3;
}

void fragment() {
	float seed = own.x * 50.0;
	float t = floor(TIME * 12.0) / 12.0;
	float r = length(at);
	vec2 way = at / max(r, 0.01);
	vec2 down = vec2(-right.y, right.x);
	vec2 seen = vec2(dot(at, right), dot(at, down) * 0.5);    // as the picture has it: half as deep
	float run = noise(way * 1.7 + seed) * 0.6 + noise(way * 4.6 + seed + t * 0.22) * 0.4;
	float edge = (own.y - 1.3 + 2.6 * run) * mix(0.4, 1.0, own.z);    // it has run a little farther here than there: never more than 1.3 px from where it hurts
	float s = edge - r;    // how far within its rim
	float shines = mix(1.0, 0.6, dark) * mix(0.55, 1.0, own.w);
	float to_light = dot(vec2(dot(way, right), dot(way, down)), vec2(-0.53, -0.85));    // its thick rim, toward the light and away from it
	int tone = -1;
	float solid = 0.0;
	vec3 c = vec3(0.0);
	if (s > 0.0) {
		vec2 q = at * 0.13 + seed;
		float w = noise(q + 1.7 * vec2(noise(q * 1.6 + t * 0.13), noise(q * 1.6 - t * 0.11 + 5.0)));
		float scum = 1.0 - abs(2.0 * w - 1.0);
		float bank = s + 1.3 * noise(at * 0.6 + seed) - 0.6;    // how far from it, as uneven as what clings there
		float wide = 0.5 + 0.35 * to_light;
		if (s < wide) {
			tone = to_light > 0.25 ? 0 : 1;
		} else if (bank < 1.5 + 0.6 * to_light) {
			tone = 2;
		} else if (bank < 3.0 + 1.2 * to_light) {
			tone = 3;
		} else if (scum > 0.94) {
			tone = 3;
		} else if (scum > 0.80 || w > 0.70) {
			tone = 4;
		}
		c = tone < 0 ? DEEP : SLIME[tone];
		solid = tone >= 0 && tone < 2 ? 1.0 : 0.975;
		if (tone < 0 && noise(vec2(seen.x * 0.35, seen.y * 1.9) + vec2(seed, t * 0.35)) > 0.88) {
			c = SLIME[3];    // what little of the sky it gives back
		}
		float dries = noise(at * 0.4 + seed + 3.0);
		if (s >= wide && dries > own.w * 1.1) {
			solid = 0.45;    // gone there: what is left is the stain
			c = SLIME[4];
		}
	} else if (s > -0.3) {
		solid = 0.75;    // a dark line between it and the grass
		c = DEEP;
	}
	if (own.w > 0.5 && s > -0.3) {    // none past its dark line
		for (int i = 0; i < FOAM; i++) {    // it froths along its rim
			float o = h1(vec2(float(i), seed));
			float turn = (h1(vec2(float(i) * 1.7, seed + 4.0)) + floor(3.0 * h1(vec2(float(i) + 9.0, seed)))) / 3.0 * TAU + seed;    // in clots, not all round alike
			vec2 p = vec2(cos(turn), sin(turn)) * (own.y * mix(0.4, 1.0, own.z) - 1.6 - 1.8 * o);
			vec2 d = at - p;
			int b = bubble(vec2(dot(d, right), dot(d, down) * 0.5), 0.35 + 1.1 * pow(h1(vec2(seed, float(i) + 3.0)), 2.0));
			if (b >= 0) {
				tone = b;
				c = SLIME[b];
				solid = 1.0;
			}
		}
		for (int i = 0; i < BUBBLES; i++) {    // and boils, slowly
			float lasts = 2.2 + 1.6 * h1(vec2(float(i), seed + 1.0));
			float n = t / lasts + h1(vec2(seed + 2.0, float(i)));
			float k = fract(n);
			vec2 o = vec2(h1(vec2(floor(n), float(i) + seed)), h1(vec2(float(i) + seed, floor(n) + 7.0)));
			vec2 p = vec2(cos(o.x * TAU), sin(o.x * TAU)) * sqrt(o.y) * (own.y - 6.0);
			vec2 d = at - p;
			float size = (1.1 + 0.055 * own.y * h1(o)) * own.z;
			if (k < 0.72) {
				int b = bubble(vec2(dot(d, right), dot(d, down) * 0.5), size * smoothstep(0.0, 0.6, k));
				if (b >= 0 && k > 0.06) {
					tone = b;
					c = SLIME[b];
					solid = 1.0;
				}
			} else if (abs(length(d) - size * (1.0 + 2.2 * (k - 0.72))) < 0.42 * (1.0 - k) / 0.28 + 0.1 && s > 1.0) {    // burst: a ring runs out from it
				tone = 2;
				c = SLIME[k < 0.82 ? 1 : 2];
			}
		}
	}
	if (tone >= 0 && tone < 4) {
		c *= shines * hot;
	}
	float breath = 0.8 + 0.2 * sin(t * 1.9 + seed);
	vec3 light = step(s, 0.0) * SLIME[1] * exp(s / 1.9) * 0.34 * breath * shines * hot * smoothstep(own.y + PAST, own.y + PAST - 2.5, r);
	float shown = 1.0 - warned(map);
	ALBEDO = (c * solid + light * (1.0 - solid)) * shown;
	ALPHA = solid * shown;
}
