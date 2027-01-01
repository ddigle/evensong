shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "zone.gdshaderinc"
#include "warned.gdshaderinc"
// OurRings3D: what a blow of our own leaves on the ground for as long as it is seen (Config.SKILL_BURST_TICKS), in the picture's own dots: cracks of one to five, a front of
// two to four, where the flat game's strips (SkillVfx.GROUND) had twelve. A foe's warning is over it. PROVISIONAL (by eye), all of it.
instance uniform vec4 own;    // phase, how far it reaches (px), its age (0 .. 1), how much of it is there
instance uniform int kind = 7;    // OurRings3D.Kind: 7 the ground slammed, 8 the heavy blow

// The cracks, in px round where it landed for a blow of 24: each piece from (x, y) to (z, w), and how far along the crack it begins and ends.
const int PIECES = 28;
const vec4 CRACK[PIECES] = {
	vec4(0.0, 0.0, 5.2, 0.1), vec4(5.2, 0.1, 9.3, 3.3), vec4(9.3, 3.3, 13.2, 2.7), vec4(9.3, 3.3, 14.4, 2.8),
	vec4(0.0, 0.0, 4.4, 2.3), vec4(4.4, 2.3, 6.4, 6.7), vec4(0.0, 0.0, 1.1, 5.5), vec4(1.1, 5.5, -1.9, 10.3),
	vec4(-1.9, 10.3, -0.0, 14.2), vec4(-1.9, 10.3, -0.4, 15.8), vec4(0.0, 0.0, -4.1, 1.7), vec4(-4.1, 1.7, -5.8, 5.9),
	vec4(0.0, 0.0, -4.8, 2.6), vec4(-4.8, 2.6, -10.0, 1.3), vec4(-10.0, 1.3, -13.7, 3.3), vec4(-10.0, 1.3, -14.9, 3.7),
	vec4(0.0, 0.0, -2.2, -4.5), vec4(-2.2, -4.5, -6.8, -6.7), vec4(0.0, 0.0, -3.5, -4.3), vec4(-3.5, -4.3, -3.1, -9.8),
	vec4(-3.1, -9.8, -7.0, -13.0), vec4(-3.1, -9.8, -6.3, -14.3), vec4(0.0, 0.0, 3.9, -2.5), vec4(3.9, -2.5, 5.4, -6.8),
	vec4(0.0, 0.0, 5.4, -1.1), vec4(5.4, -1.1, 8.9, -5.2), vec4(8.9, -5.2, 14.1, -5.3), vec4(8.9, -5.2, 14.2, -6.7)
};
const vec2 ALONG[PIECES] = {
	vec2(0.0, 5.2), vec2(5.2, 10.4), vec2(10.4, 14.3), vec2(10.4, 15.6), vec2(0.0, 4.9), vec2(4.9, 9.8), vec2(0.0, 5.6), vec2(5.6, 11.3),
	vec2(11.3, 15.6), vec2(11.3, 16.9), vec2(0.0, 4.5), vec2(4.5, 9.0), vec2(0.0, 5.4), vec2(5.4, 10.8), vec2(10.8, 15.0), vec2(10.8, 16.3),
	vec2(0.0, 5.0), vec2(5.0, 10.1), vec2(0.0, 5.5), vec2(5.5, 11.1), vec2(11.1, 16.2), vec2(11.1, 16.6), vec2(0.0, 4.6), vec2(4.6, 9.2),
	vec2(0.0, 5.5), vec2(5.5, 11.0), vec2(11.0, 16.1), vec2(11.0, 16.4)
};
const float LONG = 17.5;
varying vec2 at;    // px from its middle
varying vec2 map;

float h1(float x) { return fract(sin(x * 12.9898) * 43758.5453); }

void vertex() {
	at = UV;
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(w.xyz);
	// drawn as if it lay a little nearer, as our_ring.gdshader
	vec4 v = VIEW_MATRIX * w;
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.38, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

vec3 heat(float h) {    // from white to what is left when it is cold
	return h >= 0.85 ? vec3(1.0, 0.95, 0.80) : h >= 0.62 ? vec3(1.0, 0.74, 0.28) : h >= 0.42 ? vec3(0.78, 0.36, 0.09) : h >= 0.22 ? vec3(0.34, 0.14, 0.06) : vec3(0.13, 0.08, 0.06);
}

void fragment() {
	mat2 dot_ = mat2(dFdx(at), dFdy(at));    // the px of the map from this dot to the next
	mat2 to_dots = inverse(dot_);
	float age = own.z;
	bool slam = kind == 7;
	float out_ = own.y * (1.0 - pow(1.0 - min(age, 1.0), 2.2));    // the front's way, as Burst3D.out_at
	float late = clamp((age - 0.167) / 0.833, 0.0, 1.0);    // the heavy blow's is not there before its star is

	// the cracks: how many dots off the nearest this one is, less how wide that is there, and how far along it; and the dot over this one
	float large = own.y / 24.0 * (slam ? 1.1 : 1.0);
	float grown = slam ? out_ / large : LONG * min(1.0, 0.55 + late * 2.6);
	float turn = slam ? own.x * TAU : 0.0;
	mat2 set = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * large;
	vec2 here = to_dots * at;
	float near = 1e9;
	float over_it = 1e9;
	float along = 0.0;
	for (int i = 0; i < PIECES; i++) {
		if (ALONG[i].x < grown) {
			float part = min(1.0, (grown - ALONG[i].x) / (ALONG[i].y - ALONG[i].x));
			vec2 a = to_dots * (set * CRACK[i].xy);
			vec2 way = to_dots * (set * mix(CRACK[i].xy, CRACK[i].zw, part)) - a;
			float long2 = max(dot(way, way), 1e-6);
			for (int k = 0; k < (slam ? 2 : 1); k++) {
				vec2 p = here - a - vec2(0.0, float(k));
				float t = clamp(dot(p, way) / long2, 0.0, 1.0);
				float s = mix(ALONG[i].x, ALONG[i].y, t * part);
				float d = length(p - way * t) - (slam ? max(0.55, 2.2 - s * 0.16) : max(0.6, 2.6 - s * 0.19));
				if (k == 1) {
					over_it = min(over_it, d);
				} else if (d < near) {
					near = d;
					along = s;
				}
			}
		}
	}
	vec3 hue = vec3(0.0);
	float there = 0.0;
	if (slam) {
		float fades = 1.0 - max(0.0, (age - 0.55) / 0.45) * 0.75;
		if (near <= 0.0) {
			hue = vec3(0.10, 0.07, 0.05);
			there = 0.85 * fades;
		} else if (over_it <= 0.0) {    // the lip of it that the light falls on
			hue = vec3(0.55, 0.43, 0.30);
			there = 0.75 * fades;
		}
		// the front: clods, no line drawn with a compass. And a lower one after it, while it runs
		float r = length(at);
		float one = max(length(vec2(dFdx(r), dFdy(r))), 1e-4);
		float clod = floor(fract(atan(at.y, at.x) / TAU) * 72.0);
		float torn = (h1(clod + own.x * 37.0) - 0.5) * 3.0;
		float swell = (r - out_ * 0.8) / one + torn * 0.7;
		if (age < 0.62 && swell > -1.5 && swell <= 0.0 && h1(clod + own.x * 19.0) > 0.3) {
			hue = vec3(0.58, 0.44, 0.28);
			there = 0.8;
		}
		float past = (r - out_) / one + torn;
		float thick = age < 0.3 ? 4.0 : age < 0.6 ? 3.0 : 2.0;
		if (h1(clod + own.x * 53.0) > 0.06 && past > -thick - 1.0 && past <= 1.0) {
			bool lit = past > -thick && past <= 0.0;
			hue = !lit ? vec3(0.10, 0.06, 0.04) : (age < 0.3 ? vec3(0.93, 0.74, 0.48) : age < 0.65 ? vec3(0.80, 0.56, 0.31) : vec3(0.70, 0.46, 0.24)) * (1.0 - 0.22 * step(0.5, h1(clod + own.x * 71.0)));
			there = lit ? 1.0 : max(there, 0.6);
		}
		there *= 1.0 - clamp((age - 0.85) / 0.15, 0.0, 1.0) * 0.4;
	} else if (age >= 0.167) {
		if (near <= 0.0) {
			hue = heat(1.2 - late * 0.95 - along / LONG * (0.34 + late * 0.45));
			there = 1.0;
		} else if (near <= 1.0) {
			hue = vec3(0.07, 0.04, 0.03);
			there = 0.6;
		}
		there *= 1.0 - clamp((late - 0.8) / 0.2, 0.0, 1.0) * 0.5;
	}
	ALBEDO = hue;
	ALPHA = there * own.w * (1.0 - step(0.4, warned(map)));
}
