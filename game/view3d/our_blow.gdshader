shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
stencil_mode read, compare_not_equal, 2;    // not over the folk (Cards3D.marking): past_roof would draw it before them all
#include "zone.gdshaderinc"
#include "warned.gdshaderinc"
global uniform float past_roof;    // > 0: so much nearer (units) is drawn what warns while this machine's player is behind a roof (Roofs)
// OurRings3D: what a blow of our own leaves on the ground for as long as it is seen (Config.SKILL_BURST_TICKS), in the picture's own dots: lines of one to four of them, where
// the flat game's strips (SkillVfx.GROUND) had eight to twenty. Each goes as its strip went, as far and as fast. No line is less than a dot, however small the blow (the third
// of a sword has the slam's, 14 px wide). A foe's warning is over it. PROVISIONAL (by eye), all of it.
instance uniform vec4 own;    // phase, how far it reaches (px), its age (0 .. 1), how much of it is there
instance uniform int kind = 7;    // OurRings3D.Kind: 7 the ground slammed, 8 the heavy blow, 9 the light broke, 10 the arrows came down, 11 the rocks, 12 the oath, 13 the taunt, 14 an animal is
                                   // caught, 15 a snare can take this one (no blow: for as long as it can; the third counts half seconds).
                                   // And the foes': 16 the corrupted saint's slam, 17 where what he threw landed, 18 a bloated one burst, 19 a beam of his
                                   // cross (UV: px along it and off its middle; own: phase, its length, its age, half its width), 20 the fire the leader's staff leaves
                                   // (own: which way its fan lies, its reach, its age, half the fan; below 0: it goes round the other way), 21 what burns under his circle's flames
instance uniform bool fiery = false;    // 16, 17 and 19 are the demon's (BossSim.DEMON): of fire, not of what is in the corrupted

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
const vec3 WHITE = vec3(1.0, 0.97, 0.88);
const vec3 IVORY = vec3(0.93, 0.86, 0.68);
const vec3 GOLD = vec3(0.88, 0.66, 0.28);
const vec3 CREAM = vec3(0.86, 0.77, 0.60);
const vec3 HEMP = vec3(0.61, 0.48, 0.32);
varying vec2 at;    // px from its middle
varying vec2 map;

// What is in the corrupted, and the violet of what it does to the stone: as one picks them (LINEAR at the end).
const vec3 PALE = vec3(0.96, 0.97, 0.78);
const vec3 LIME = vec3(0.886, 0.910, 0.502);
const vec3 LEAF = vec3(0.690, 0.769, 0.282);
const vec3 MOSS = vec3(0.471, 0.573, 0.196);
const vec3 VIOLET = vec3(0.58, 0.38, 0.76);
const vec3 PLUM = vec3(0.30, 0.17, 0.42);
const vec3 BLAZE[5] = { vec3(1.000, 0.863, 0.541), vec3(1.000, 0.627, 0.243), vec3(0.957, 0.439, 0.110), vec3(0.808, 0.227, 0.102), vec3(0.478, 0.102, 0.086) };    // fine_tail.gdshaderinc's

float h1(float x) { return fract(sin(x * 12.9898) * 43758.5453); }

void vertex() {
	at = UV;
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(w.xyz);
	// drawn as if it lay a little nearer, as our_ring.gdshader
	vec4 v = VIEW_MATRIX * w;
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.38 + past_roof, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

vec3 heat(float h) {    // from white to what is left when it is cold
	return h >= 0.92 ? vec3(1.0, 0.95, 0.80) : h >= 0.56 ? vec3(1.0, 0.78, 0.32) : h >= 0.44 ? vec3(1.0, 0.54, 0.14) : h >= 0.34 ? vec3(0.72, 0.31, 0.08)
			: h >= 0.2 ? vec3(0.34, 0.14, 0.06) : vec3(0.13, 0.08, 0.06);
}

vec3 tone(float age, float first, float second) {
	return age < first ? WHITE : age < second ? IVORY : GOLD;
}

float fade(float age, float from, float to) {
	return 1.0 - clamp((age - from) / (1.0 - from), 0.0, 1.0) * (1.0 - to);
}

void put(inout vec4 on, bool here, vec3 hue, float there) {
	on = here ? vec4(hue, max(on.a, there)) : on;
}

// A line `thick` dots wide whose outer edge is `past` dots in from here, dark beside it.
void ring(inout vec4 on, float past, float thick, vec3 hue, bool whole, float dark, float there) {
	bool lit = past > -thick && past <= 0.0;
	if (whole && past > -thick - 1.0 && past <= 1.0 && (lit || dark > 0.0)) {
		on = lit ? vec4(hue, there) : vec4(0.10, 0.07, 0.04, max(on.a, dark));
	}
}

// How many dots `p` is off the line from `a` along `way`, and how far along it (0 .. 1).
vec2 off_line(vec2 p, vec2 a, vec2 way) {
	float t = clamp(dot(p - a, way) / max(dot(way, way), 1e-6), 0.0, 1.0);
	return vec2(length(p - a - way * t), t);
}

// The cracks, as far as `grown` along them, `large` times as large and turned by `turn`: how many dots off the nearest this one is, less how wide (half) that is there, which is
// `wide` in the middle; how far along it; and the first of the dot over this one.
vec3 cracks(vec2 here, mat2 to_dots, float large, float turn, float grown, vec2 wide, bool lips) {
	mat2 set = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * large;
	vec3 out_ = vec3(1e9, 0.0, 1e9);
	for (int i = 0; i < PIECES; i++) {
		if (ALONG[i].x < grown) {
			float part = min(1.0, (grown - ALONG[i].x) / (ALONG[i].y - ALONG[i].x));
			vec2 a = to_dots * (set * CRACK[i].xy);
			vec2 way = to_dots * (set * mix(CRACK[i].xy, CRACK[i].zw, part)) - a;
			vec2 d = off_line(here, a, way);
			float s = mix(ALONG[i].x, ALONG[i].y, d.y * part);
			d.x -= max(0.55, wide.x - s * wide.y);
			out_.xy = d.x < out_.x ? vec2(d.x, s) : out_.xy;
			if (lips) {
				vec2 up = off_line(here - vec2(0.0, 1.0), a, way);
				out_.z = min(out_.z, up.x - max(0.55, wide.x - mix(ALONG[i].x, ALONG[i].y, up.y * part) * wide.y));
			}
		}
	}
	return out_;
}

void fragment() {
	mat2 dot_ = mat2(dFdx(at), dFdy(at));    // the px of the map from this dot to the next
	mat2 to_dots = inverse(dot_);
	vec2 here = to_dots * at;
	float age = own.z;
	float reach = own.y;
	float r = length(at);
	float one = max(length(vec2(dFdx(r), dFdy(r))), 1e-4);
	float round_ = fract(atan(at.y, at.x) / TAU);
	float late = clamp((age - 0.167) / 0.833, 0.0, 1.0);    // the heavy blow's and the light's are not there before what stands on them is
	vec3 pale = fiery ? BLAZE[0] : PALE;
	vec3 lime = fiery ? BLAZE[1] : LIME;
	vec3 leaf = fiery ? BLAZE[2] : LEAF;
	vec3 moss = fiery ? BLAZE[3] : MOSS;
	vec3 violet = fiery ? BLAZE[3] : VIOLET;
	vec3 plum = fiery ? BLAZE[4] : PLUM;
	vec4 on = vec4(0.0);

	if (kind == 7) {
		float front = reach * (1.0 - pow(1.0 - min(age, 1.0), 2.2));    // as Burst3D.out_at
		float large = reach / 24.0 * 1.1;
		vec3 c = cracks(here, to_dots, large, own.x * TAU, front / large, vec2(2.2, 0.16), true);
		float stays = 1.0 - max(0.0, (age - 0.55) / 0.45) * 0.75;
		put(on, c.x > 0.0 && c.z <= 0.0, vec3(0.55, 0.43, 0.30), 0.75 * stays);    // the lip of it that the light falls on
		put(on, c.x <= 0.0, vec3(0.10, 0.07, 0.05), 0.85 * stays);
		// the front: clods, no line drawn with a compass. And a lower one after it, while it runs
		float clod = floor(round_ * 72.0);
		float torn = (h1(clod + own.x * 37.0) - 0.5) * 3.0;
		ring(on, (r - front * 0.8) / one + torn * 0.7, 1.5, vec3(0.58, 0.44, 0.28), age < 0.62 && h1(clod + own.x * 19.0) > 0.3, 0.0, 0.8);
		vec3 hue = (age < 0.3 ? vec3(0.93, 0.74, 0.48) : vec3(0.80, 0.56, 0.31)) * (1.0 - 0.22 * step(0.5, h1(clod + own.x * 71.0)));
		ring(on, (r - front) / one + torn, age < 0.3 ? 4.0 : age < 0.6 ? 3.0 : 2.0, hue, h1(clod + own.x * 53.0) > 0.06, 0.6, 1.0);
		on.a *= 1.0 - clamp((age - 0.8) / 0.15, 0.0, 1.0) * 0.8;
	} else if (kind == 8 && age >= 0.167) {
		vec3 c = cracks(here, to_dots, reach / 24.0, 0.0, LONG * min(1.0, 0.55 + late * 2.6), vec2(2.6, 0.19), false);
		put(on, c.x > 0.0 && c.x <= 1.0, vec3(0.07, 0.04, 0.03), 0.6);
		put(on, c.x <= 0.0, heat(1.33 - 1.6 * late + 0.5 * late * late - c.y / LONG * 0.45), 1.0);
		on.a *= fade(late, 0.8, 0.5);
	} else if (kind == 9 && age >= 0.167) {
		float front = reach * (0.45 + 0.55 * (1.0 - pow(1.0 - late, 2.4)));
		ring(on, (r - front * 0.86 + 1.0) / one, 1.0, GOLD, fract(round_ * 48.0) < 0.55, 0.0, late < 0.75 ? 0.9 : 0.5);
		ring(on, (r - front) / one, late < 0.2 ? 4.0 : late < 0.45 ? 3.0 : 2.0, tone(late, 0.3, 0.7), true, 0.6, 1.0);
		on.a *= fade(age, 0.8, 0.45);
	} else if (kind == 10 || kind == 11) {
		bool rocks = kind == 11;
		for (int k = 0; k < (reach < 16.0 ? 1 : 7); k++) {    // where each came down (CombatView.fall_spots)
			float far = reach < 16.0 ? 0.0 : reach * 0.8 * sqrt((float(k) + 0.5) / 7.0);
			float way = float(k) * 2.399963;
			vec2 off = at - vec2(cos(way), sin(way)) * far;
			if (rocks) {
				for (int j = 0; j < 5; j++) {
					float g = (float(j) + h1(float(k * 7 + j)) * 0.7) * TAU / 5.0;
					vec2 d = off_line(to_dots * off, vec2(0.0), vec2(cos(g), sin(g) * 0.5) * (7.0 + 5.0 * h1(float(k * 3 + j * 5))));
					put(on, d.x <= max(0.55, 1.5 - d.y * 1.2), vec3(0.09, 0.07, 0.06), 0.85);
				}
			} else {
				vec2 d = floor(FRAGCOORD.xy) - floor(FRAGCOORD.xy - to_dots * off + 0.01);
				put(on, abs(d.x) <= 2.0 && d.y == 2.0, vec3(0.52, 0.44, 0.32), 0.8);
				put(on, abs(d.x) + abs(d.y) <= 3.0 && abs(d.y) <= 1.0, vec3(0.10, 0.07, 0.05), 0.85);
			}
		}
		float goes = max(0.0, age - 0.7);    // it breaks up
		if (rocks) {
			float clod = floor(round_ * 56.0);
			ring(on, (r - reach * (0.89 + 0.14 * min(1.0, age * 2.0))) / one + (h1(clod + own.x * 37.0) - 0.5) * 3.5, age < 0.35 ? 3.0 : 2.0,
					age < 0.3 ? vec3(0.84, 0.72, 0.54) : vec3(0.68, 0.55, 0.39), h1(clod + own.x * 53.0) > 0.08 + goes * 1.5, 0.55, 1.0);
		} else {
			float piece = round_ * 10.0 - own.x;
			ring(on, (r - reach * (0.88 + 0.12 * min(1.0, age * 2.4))) / one, age < 0.3 ? 3.0 : 2.0, age < 0.3 ? vec3(1.0, 0.90, 0.62) : vec3(0.84, 0.70, 0.44),
					abs(piece - floor(piece + 0.5)) > 0.10 && h1(floor(round_ * 60.0) + own.x * 41.0) >= goes * 2.0, 0.5, 1.0);
		}
		on.a *= fade(age, 0.78, 0.2);
	} else if (kind == 12) {    // whole at once; what it keeps is drawn in
		float in_ = reach * (1.0 - 0.62 * pow(clamp((age - 0.1) / 0.75, 0.0, 1.0), 1.3));
		ring(on, (r - in_) / one, 1.0, age > 0.6 ? GOLD : IVORY, age > 0.2 && age < 0.88 && fract(round_ * 72.0) < 0.6, 0.0, 0.9);
		ring(on, (r - reach) / one, age < 0.12 ? 2.0 : age < 0.35 ? 4.0 : age < 0.6 ? 3.0 : 2.0, tone(age, 0.3, 0.75), true, 0.6, 1.0);
		float way = (floor(round_ * 8.0) + 0.5) / 8.0 * TAU;    // a small cross at each eighth
		vec2 d = abs(floor(FRAGCOORD.xy) - floor(FRAGCOORD.xy - to_dots * (at - vec2(cos(way), sin(way)) * reach) + 0.01));
		float arm = age < 0.5 ? 5.0 : 4.0;
		put(on, age > 0.1 && min(d.x, d.y) <= 1.0 && d.x + d.y <= arm + 1.0 && on.a < 1.0, vec3(0.10, 0.07, 0.04), 0.6);
		put(on, age > 0.1 && min(d.x, d.y) < 0.5 && d.x + d.y <= arm, age < 0.6 ? WHITE : IVORY, 1.0);
		on.a *= fade(age, 0.8, 0.45);
	} else if (kind == 13) {    // it goes out from him, and its points show back to him: they come
		float front = reach * (1.0 - pow(1.0 - min(age, 1.0), 2.0));
		float n = reach < 90.0 ? 12.0 : 18.0;
		float gap = 0.5 - abs(fract(round_ * n) - 0.5);    // 0 at a point
		ring(on, (r - min(reach * max(0.0, age - 0.17) * 1.15, front * 0.8)) / one, 1.0, GOLD, age > 0.2 && age < 0.7 && fract(round_ * n * 4.0) < 0.6, 0.0, 0.9);
		vec3 hue = tone(age, 0.3, 0.65);
		ring(on, (r - front) / one, age < 0.3 ? 4.0 : age < 0.65 ? 3.0 : 2.0, hue, gap > 0.06, 0.6, 1.0);
		float aside = gap / n * TAU * r / one;
		float in_ = front - r;    // px
		bool head = in_ > -1.0 && in_ < 4.5 && aside < max(0.6, (4.5 - in_) * 0.75);
		put(on, !head && in_ > -1.8 && in_ < 5.3 && aside < max(1.6, (5.4 - in_) * 0.95) && on.a < 1.0, vec3(0.10, 0.07, 0.04), 0.55);
		put(on, head, hue, 1.0);
		on.a *= fade(age, 0.8, 0.45);
	} else if (kind == 14) {    // the rope is drawn shut, and what was in it goes up in gold
		float loop_ = reach * (1.0 - 0.8 * pow(min(1.0, age / 0.7), 1.5));
		vec3 strand = mod(floor(round_ * 64.0), 2.0) < 0.5 ? HEMP : age > 0.15 ? CREAM : WHITE;
		ring(on, (r - loop_) / one, age < 0.25 ? 3.0 : 2.0, strand, age < 0.75, 0.6, 1.0);
		float flies = max(0.0, (age - 0.35) / 0.65);
		float way = (floor(round_ * 8.0) + 0.5) / 8.0 * TAU;
		vec2 d = abs(floor(FRAGCOORD.xy) - floor(FRAGCOORD.xy - to_dots * (at - vec2(cos(way), sin(way)) * reach * (0.25 + 0.75 * flies)) + 0.01));
		put(on, flies > 0.0 && min(d.x, d.y) < 0.5 && d.x + d.y <= (flies < 0.5 ? 3.0 : 2.0), vec3(0.96, 0.79, 0.36), 1.0);
		on.a *= fade(age, 0.8, 0.3);
	} else if (kind == 15) {    // pieces that take turns
		float piece = round_ * 12.0;
		bool lit = mod(floor(piece) + floor(own.z), 2.0) < 0.5;
		ring(on, (r - reach) / one, lit ? 3.0 : 2.0, lit ? vec3(0.98, 0.82, 0.40) : vec3(0.66, 0.47, 0.19), abs(fract(piece) - 0.5) < 0.34, 0.6, 1.0);
	} else if (kind == 16) {    // it hurt all within at once: the front is out in nine ticks (Burst3D.slam_out), the cracks are lit by what came down, and go cold
		float front = reach * (0.42 + 0.58 * (1.0 - pow(1.0 - min(age * 24.0 / 9.0, 1.0), 2.2)));
		float large = reach / 24.0 * 1.28;
		vec3 c = cracks(here, to_dots, large, own.x * TAU, front / large, vec2(5.2, 0.27), false);
		float stays = 1.0 - max(0.0, (age - 0.6) / 0.4) * 0.8;
		put(on, c.x > 0.0 && c.x <= 1.6, vec3(0.07, 0.05, 0.08), 0.75 * stays);
		float mid = clamp(1.0 - age * 3.2, 0.0, 1.0);
		float glow = r / reach + 0.05 * sin(round_ * TAU * 11.0 + own.x * 9.0);
		put(on, glow < 0.34 * mid, glow < 0.14 * mid ? pale : glow < 0.24 * mid ? lime : leaf, 1.0);
		float hot = 1.3 - 1.25 * age - c.y / LONG * 0.5 - c.x * 0.05;
		put(on, c.x <= 0.0, hot > 0.8 ? pale : hot > 0.5 ? lime : hot > 0.2 ? violet : plum, stays);
		float clod = floor(round_ * 96.0);
		float torn = (h1(clod + own.x * 37.0) - 0.5) * 3.0;
		ring(on, (r - front * 0.82) / one + torn * 0.7, 1.5, moss, age < 0.5 && h1(clod + own.x * 19.0) > 0.3, 0.0, 0.8);
		vec3 hue = h1(clod + own.x * 71.0) > 0.5 ? (age < 0.3 ? lime : leaf) : age < 0.2 ? pale : age < 0.5 ? lime : moss;
		ring(on, (r - front) / one + torn, (age < 0.2 ? 7.0 : age < 0.4 ? 5.0 : age < 0.7 ? 3.0 : 2.0) * (0.7 + 0.6 * h1(floor(round_ * 24.0) + own.x * 11.0)), hue,
				h1(clod + own.x * 53.0) > 0.03 + max(0.0, age - 0.6) * 1.6, 0.6, 1.0);
		on.a *= 1.0 - clamp((age - 0.8) / 0.2, 0.0, 1.0) * 0.7;
	} else if (kind == 17) {    // it runs out, and drops fly off it; bare in the middle: the pool lies there from the same tick on
		float front = reach * (0.3 + 0.7 * (1.0 - pow(1.0 - min(age * 24.0 / 9.0, 1.0), 2.0)));
		float lobe = 0.5 + 0.5 * sin(round_ * TAU * 9.0 + own.x * 40.0) * sin(round_ * TAU * 4.0 + own.x * 17.0 + 1.0);
		float wet = mix(20.0, 2.6, min(age * 1.9, 1.0)) * (0.5 + 0.8 * lobe);
		float past = (r - front * (0.84 + 0.16 * lobe)) / one;
		float in_ = -past / max(wet, 1.0);
		ring(on, past, wet, in_ < 0.3 ? (age < 0.55 ? lime : leaf) : in_ < 0.7 ? (age < 0.2 ? pale : leaf) : moss, h1(floor(round_ * 44.0) + own.x * 13.0) >= max(0.0, age - 0.5) * 1.7, 0.6, 1.0);
		for (int i = 0; i < 11; i++) {
			float n = float(i);
			float way = (n + h1(n + own.x * 9.0) * 0.7) / 11.0 * TAU;
			float gone = min(age * 24.0 / (9.0 + 7.0 * h1(n * 3.1)), 1.0);
			float far = reach * (0.25 + 0.68 * (1.0 - (1.0 - gone) * (1.0 - gone))) * (0.8 + 0.2 * h1(n * 1.7));
			vec2 off = here - to_dots * (vec2(cos(way), sin(way)) * far) + vec2(0.0, 18.0 * sin(gone * PI));
			float size = (5.0 - 2.2 * gone) * (0.7 + 0.5 * h1(n * 5.3)) * (age < 0.7 ? 1.0 : 0.6);
			float d = length(off * vec2(1.0, gone < 1.0 ? 1.0 : 1.7));
			put(on, d > size && d <= size + 1.0, fiery ? BLAZE[4] * 0.5 : vec3(0.118, 0.165, 0.078), 0.8);
			put(on, d <= size, off.x + off.y < -size * 0.3 ? lime : leaf, 1.0);
		}
		on.a *= 1.0 - clamp((age - 0.7) / 0.3, 0.0, 1.0) * 0.7;
	} else if (kind == 18) {    // the front of what filled him (Burst3D "sack" is the rest)
		float front = reach * (0.35 + 0.65 * (1.0 - pow(1.0 - min(age * 1.7, 1.0), 2.0)));
		float bit = floor(round_ * 80.0);
		float torn = (h1(bit + own.x * 37.0) - 0.5) * 2.4 + 1.6 * sin(round_ * TAU * 7.0 + own.x * 9.0);
		ring(on, (r - front) / one + torn + 1.6, (age < 0.3 ? 6.0 : age < 0.6 ? 4.0 : 2.0) * (0.7 + 0.6 * h1(floor(round_ * 30.0) + own.x * 11.0)),
				h1(bit + own.x * 71.0) > 0.55 || age >= 0.6 ? LEAF : LIME, h1(bit + own.x * 53.0) > 0.06 + max(0.0, age - 0.55) * 1.5, 0.55, 1.0);
		on.a *= 1.0 - clamp((age - 0.75) / 0.25, 0.0, 1.0) * 0.6;
	} else if (kind == 19) {    // as wide as it hurts when it strikes; then it thins, and a scorched line is left
		float u = at.x;
		float off = at.y;
		float px = max(length(vec2(dFdx(off), dFdy(off))), 1e-4);
		float thins = clamp((age - 0.14) / 0.72, 0.0, 1.0);
		float wide = own.w * (1.0 - pow(thins, 0.8) * 0.93);
		wide *= 1.0 - 0.16 * min(thins * 4.0, 1.0) * (1.0 + sin(u * 0.41 - age * 23.0 + own.x * 9.0) * sin(u * 0.17 + age * 9.0));
		wide *= sqrt(clamp((reach - u) / 5.0, 0.0, 1.0));
		bool on_it = u >= 0.0 && u <= reach;
		float q = abs(off) / max(wide, 0.01);
		float past = (abs(off) - wide) / px;
		float crawl = 0.9 * sin(u * 0.33 + own.x * 31.0) + 0.7 * sin(u * 0.87 + own.x * 5.0);
		put(on, on_it && abs(off - crawl) / px < (age < 0.8 ? 1.6 : 0.8) && h1(floor(u / 3.0) + own.x * 7.0) > 0.12 + max(0.0, age - 0.7), plum, 0.9);
		put(on, on_it && past > 0.0 && past <= 1.0, vec3(0.10, 0.07, 0.10), 0.75);
		bool live = on_it && past <= 0.0 && h1(floor(u / 4.0) + own.x * 29.0) >= max(0.0, age - 0.6) * 2.4;    // (>=: one in some hundreds is 0)
		put(on, live, q < 0.30 ? pale : q < 0.56 ? lime : q < 0.82 ? leaf : moss, 1.0);
		for (int i = 0; i < 2; i++) {    // the corruption winds round it
			float turn = u * (i == 0 ? 0.21 : 0.27) + own.x * 20.0 + float(i) * 2.4 + age * (i == 0 ? 11.0 : -9.0);
			put(on, live && age > 0.1 && cos(turn) > -0.35 && abs(off - wide * 0.78 * sin(turn)) / px < 1.5, violet, 1.0);
		}
		float line = floor(off / px);
		put(on, live && past <= -2.0 && q > 0.3 && mod(line, 3.0) < 0.5 && fract(u / 23.0 - age * 2.1 + floor(line / 3.0) * 0.37) < 0.16, pale, 1.0);
		on.a *= 1.0 - clamp((age - 0.8) / 0.2, 0.0, 1.0) * 0.5;
	} else if (kind == 20) {
		float half_ = abs(own.w);
		float turn = mod(atan(at.y, at.x) - own.x + PI, TAU) - PI;
		float k = (sign(own.w) * turn + half_) / (2.0 * half_);    // 0 where it began
		bool there = k >= 0.0 && k <= min(1.0, (age * 18.0 + 1.5) / 5.0) && r <= reach;
		float old = clamp(age - k * 0.2, 0.0, 1.0);
		float wave = sin(k * 21.0 + own.x * 3.0 - age * 5.0) * 0.5 + sin(k * 47.0 + own.x * 7.0 + age * 9.0) * 0.3 + sin(k * 90.0 + own.x * 5.0) * 0.2;
		float thick = max(reach * (0.46 - 0.40 * pow(old, 0.8)) * pow(clamp(k * 5.0 + 0.15, 0.0, 1.0), 0.6) * (1.0 + 0.34 * wave), 0.01);
		float q = (reach - r) / thick;
		float bit = h1(floor(k * 60.0) + floor(r / 1.2) * 3.7);
		float hot = q * 0.75 + old * 1.05 + 0.10 * sin(k * 60.0 + r);
		put(on, there && q <= 1.0 && bit >= clamp((old - 0.42) * 1.9, 0.0, 1.0), BLAZE[hot < 0.30 ? 0 : hot < 0.55 ? 1 : hot < 0.82 ? 2 : hot < 1.1 ? 3 : 4], 1.0);
		float past = (thick - (reach - r)) / one;
		put(on, there && past < 0.0 && past > -1.2 && old < 0.6, vec3(0.10, 0.05, 0.05), 0.7);
		put(on, there && reach - r < one * (age < 0.4 ? 1.6 : 0.8) && bit >= clamp(old - 0.3, 0.0, 1.0), BLAZE[age < 0.35 ? 1 : 3], 1.0);
		for (int i = 0; i < 14; i++) {    // embers it dropped
			float n = float(i);
			float on_way = h1(n * 2.3);
			float since = age - on_way * 0.2;
			if (on_way * 5.0 <= age * 18.0 + 1.5 && since >= 0.0 && since <= 0.9) {
				float way = own.x + (on_way * 2.0 - 1.0) * own.w;
				vec2 d = abs(here - to_dots * (vec2(cos(way), sin(way)) * reach * (0.35 + 0.5 * h1(n * 4.1))) + vec2(0.0, 14.0 * sin(min(since * 2.0, 1.0) * PI)));
				put(on, d.x + d.y <= 2.4 * (1.0 - since), BLAZE[since < 0.4 ? 1 : 3], 1.0);
			}
		}
	} else if (kind == 21) {    // all of it at once; it dies down in patches
		float edge = reach * (1.0 + 0.035 * sin(round_ * TAU * 11.0 + age * 8.0) + 0.03 * sin(round_ * TAU * 17.0 - age * 16.0));
		float hot = r / reach + 0.13 * sin(at.x * 0.76 + age * 10.0) * sin(at.y * 0.76 - age * 8.0) + 1.2 * age;
		float worn = 0.5 + 0.5 * sin(at.x * 1.2 + 2.0 * sin(at.y * 0.9)) * sin(at.y * 1.3 + 1.5 * sin(at.x * 0.7));
		put(on, r <= edge && worn >= (age - 0.42) * 1.6, BLAZE[hot < 0.5 ? 0 : hot < 0.8 ? 1 : hot < 1.05 ? 2 : hot < 1.34 ? 3 : 4], 1.0);
	}
	ALBEDO = kind >= 16 ? pow((on.rgb + 0.055) / 1.055, vec3(2.4)) : on.rgb;
	ALPHA = on.a * (kind == 19 || kind == 20 ? 1.0 : own.w) * (1.0 - step(0.4, warned(map)));
}
