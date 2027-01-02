#include "zone.gdshaderinc"
#include "warned.gdshaderinc"
#include "by_look.gdshaderinc"
global uniform float past_roof;    // > 0: so much nearer (units) is drawn what warns while this machine's player is behind a roof (Roofs)
// OurRings3D: the rings of our own skills on the ground, in the picture's own dots. No line of theirs is as thick as a foe's warning (three dots) nor as bright
// (162 of 255 as it is seen). PROVISIONAL (by eye), all of it.
#ifdef BEHIND
const float SHOWS = 0.20;    // PROVISIONAL (by eye): so much of a line is seen where a rock hides it, and nothing of the dark beside it
const vec2 NEAR = vec2(-0.45, -0.05);    // PROVISIONAL (by eye): and only on the camera's side of its middle (-1 .. 1), for beyond it a back wall's face is what hides it, and there it hung in the air
#endif
instance uniform vec4 own;    // phase, how far it reaches (px), how soon it lands (0 .. 1), how much of it is there
instance uniform int kind = 0;    // OurRings3D.Kind: 0 blessing, 1 mist, 2 arrow rain, 3 rockfall, 4 a prayer's circle (of `own` the third is how far it has crept, dashes), 5 the
                                   // edge of the light an altar would give (the third: 1 where it may not stand), 6 a kept shrine's
uniform vec3 ivory : source_color = vec3(0.60, 0.56, 0.44);
uniform vec3 gold : source_color = vec3(0.62, 0.46, 0.18);
uniform vec3 candle : source_color = vec3(0.68, 0.53, 0.24);
uniform vec3 refused : source_color = vec3(0.55, 0.13, 0.10);
uniform vec3 leaf : source_color = vec3(0.42, 0.65, 0.30);
uniform vec3 bone : source_color = vec3(0.58, 0.54, 0.46);
uniform vec3 sand : source_color = vec3(0.60, 0.49, 0.35);
uniform vec3 violet : source_color = vec3(0.50, 0.37, 0.64);
uniform bool open_air = false;    // on grass in the sun they were lost
const float LIGHTER = 1.3;    // so much are they there
const vec2 EDGE = vec2(0.45, 0.65);    // how dark the ground is right beside a line, below ground and there
varying vec2 at;    // px from its middle
varying vec2 map;

float h1(float x) { return fract(sin(x * 12.9898) * 43758.5453); }

void vertex() {
	at = UV;
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(w.xyz);
	// drawn as if it lay a little nearer: a stair's steps stand over the slope the ground is (FootShade3D.NEARER)
	vec4 v = VIEW_MATRIX * w;
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.38 + past_roof, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	float r = length(at);
	mat2 dot_ = mat2(dFdx(at), dFdy(at));    // the px of the map from this dot to the next
	float one = max(length(vec2(dFdx(r), dFdy(r))), 1e-4);
	float turn = TIME * 0.012 + own.x;
	float n = kind == 0 ? 8.0 : kind == 1 ? 12.0 : kind == 2 ? 10.0 : kind == 3 ? 14.0 : kind == 4 ? 16.0 : floor(own.y * 0.4);    // how many of what is on it
	turn = kind == 4 ? -own.z / n : kind == 5 ? 0.0 : turn;
	float round_ = atan(at.y, at.x) / TAU;
	float piece = round_ * n - turn * n;
	float which = floor(piece + 0.5);    // the nearest of them
	float off = abs(piece - which);    // and how far along the ring it is, half a piece at the most
	float seed = h1(mod(which, n) + own.x * 91.0);

	float past = (r - own.y) / one;    // dots past the rules' circle
	float line = 0.0;
	float dark = 0.0;
	vec3 hue = ivory;
	float in_ = own.y;    // where what is on it stands
	if (kind == 0) {
		line = step(-2.0, past) * step(past, 0.0);
		dark = step(-3.0, past) * step(past, 1.0);
		float within = (r - own.y + 2.6) / one;    // a dotted one of gold inside it
		float beads = step(fract(round_ * 72.0 - turn * 72.0), 0.6) * step(-1.0, within) * step(within, 0.0);
		hue = mix(ivory, gold, beads);
		line = max(line, beads);
	} else if (kind == 1) {
		float whole = step(0.12, off);
		line = whole * step(-2.0, past) * step(past, 0.0);
		dark = whole * step(-3.0, past) * step(past, 1.0);
		hue = leaf;
	} else if (kind == 4) {
		float whole = step(0.13, off);    // a dash, and a bead in the gap between two
		line = whole * step(-2.0, past) * step(past, 0.0);
		dark = whole * step(-3.0, past) * step(past, 1.0);
		hue = candle;
	} else if (kind == 5) {
		float whole = step(off, 0.27);
		line = whole * step(-2.0, past) * step(past, 0.0);
		dark = step(off, 0.34) * step(-3.0, past) * step(past, 1.0);
		hue = mix(candle, refused, own.z);
	} else if (kind == 6) {
		line = step(-2.0, past) * step(past, 0.0);
		dark = step(-3.0, past) * step(past, 1.0);
		hue = violet;
	} else {
		hue = kind == 2 ? bone : sand;
		float torn = kind == 2 ? 0.0 : (h1(floor(round_ * 60.0) + own.x * 37.0) - 0.5) * 3.0;
		float whole = kind == 2 ? step(0.14, off) : step(0.12, h1(floor(round_ * 60.0) + own.x * 53.0));
		line = whole * step(-2.0, past + torn) * step(past + torn, 0.0);
		dark = whole * step(-3.0, past + torn) * step(past + torn, 1.0);
		float within = (r - own.y + 3.0) / one;    // how soon: it closes
		line = max(line, 0.7 * step(fract(round_ + 0.25), own.z) * step(-1.0, within) * step(within, 0.0));
		in_ = own.y - (kind == 2 ? 3.5 + 3.0 * own.z : 5.5);
	}

	// what is on it, upright in the picture and of whole dots
	vec2 way = vec2(cos((which / n + turn) * TAU), sin((which / n + turn) * TAU));
	mat2 to_dots = inverse(dot_);
	vec2 mid = floor(FRAGCOORD.xy - to_dots * (at - way * in_) + 0.01);
	vec2 d = floor(FRAGCOORD.xy) - mid;
	vec2 a = abs(d);
	float on = 0.0;
	if (kind == 0) {    // a star of four points
		on = step(min(a.x, a.y), 0.5) * step(a.x + a.y, 3.5);
		dark = max(dark, step(min(a.x, a.y), 1.5) * step(a.x + a.y, 4.5));
	} else if (kind == 1) {    // the cross of what heals
		on = step(min(a.x, a.y), 0.5) * step(a.x + a.y, 1.5);
		dark = max(dark, step(max(a.x, a.y), 2.5) * step(a.x + a.y, 2.5));
	} else if (kind == 2) {    // an arrow's head, toward the middle
		vec2 to = normalize(to_dots * -way);
		float u = dot(d, to);
		float v = abs(dot(d, vec2(-to.y, to.x)));
		on = step(-2.5, u) * step(v, (3.5 - u) * 0.5) * step(u, 3.5);
	} else if (kind == 4) {
		on = step(a.x + a.y, 2.5);
		dark = max(dark, step(a.x + a.y, 3.5));
	} else if (kind >= 5) {
		on = 0.0;
	} else {    // a stone that hops the higher the sooner it is
		d.y += floor(abs(sin(TIME * 14.0 + seed * 40.0)) * (1.0 + 2.5 * own.z) * seed);
		vec2 half_ = floor(vec2(1.0) + vec2(seed, fract(seed * 7.0)) * 1.6);
		on = step(abs(d.x), half_.x + 0.1) * step(abs(d.y), half_.y * 0.7 + 0.1);
		dark = max(dark, step(abs(d.x), half_.x + 1.1) * step(abs(d.y), half_.y * 0.7 + 1.1));
	}
	float lit = max(line, on);
	float shown = own.w * (1.0 - step(0.4, warned(map)));
	ALBEDO = lit > 0.0 ? mix(hue * line, (kind == 0 ? ivory * 1.25 : hue), on) * (open_air ? LIGHTER : 1.0) : vec3(0.0);
#ifdef BEHIND
	ALPHA = step(0.01, lit) * SHOWS * smoothstep(NEAR.x, NEAR.y, by_look(at).y / max(r, 1e-4)) * shown;
#else
	ALPHA = (lit > 0.0 ? 1.0 : (open_air ? EDGE.y : EDGE.x) * dark) * shown;
#endif
}
