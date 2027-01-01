shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "zone.gdshaderinc"
#include "by_look.gdshaderinc"
#include "warned.gdshaderinc"
// MoreRing3D: the prints of boots that go round, left and right by turns, toes ahead, in the picture's own dots (as prints.gdshader). Pressed into the floor: dark along the side the light
// comes from and across before the heel, bright where the earth was pushed up, a dot of the edge gone here and there. PROVISIONAL (by eye), all of it: not as bright as a foe's warning.
uniform vec2 spot;    // the ring's middle on the map (px)
uniform float left = 1.0;    // how much of its time is left: the rest of them are out
uniform bool waits = false;    // stepped on: the wave is on its way
uniform float there = 1.0;
uniform vec3 bone : source_color = vec3(0.62, 0.57, 0.46);
uniform vec3 bone_dark : source_color = vec3(0.28, 0.26, 0.21);
uniform vec3 bone_bright : source_color = vec3(0.93, 0.86, 0.69);
uniform vec3 ember : source_color = vec3(0.62, 0.27, 0.12);
uniform vec3 ember_dark : source_color = vec3(0.31, 0.14, 0.06);
uniform vec3 ember_bright : source_color = vec3(1.0, 0.52, 0.2);
const float REACH = 19.5;    // px: the line they go along, well within the tiles one steps on
const float PRINTS = 12.0;
const float ASIDE = 2.1;    // px: how far off that line each is
const float HEEL = -2.35;    // px along a print: the middle of its heel, of its waist's end, of its ball
const float WAIST = -0.8;
const float BALL = 1.45;
const float KEPT = 0.84;    // of the dots along its edge
varying vec2 map;

float sq(float x) { return x * x; }
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// Dot `d` of the picture by the print it is nearest to: px along it, px across it, which of them it is.
vec3 by_print(vec2 d) {
	vec2 at = mat2(look_turn, vec2(-look_turn.y, look_turn.x)) * ((d + 0.5) / vec2(4.0, 2.0)) - spot;
	float piece = fract(atan(at.y, at.x) / TAU + 1.25) * PRINTS;
	float which = floor(piece);
	return vec3((piece - which - 0.5) * TAU * REACH / PRINTS, length(at) - REACH - (mod(which, 2.0) < 0.5 ? ASIDE : -ASIDE), which);
}

// How deep in a boot's sole that is: 1 in its middle, 0 at its edge, less outside.
float sole(vec3 p) {
	float wide = p.x < HEEL ? 1.12 * sqrt(max(1.0 - sq((HEEL - p.x) / 1.15), 0.0))
			: p.x < WAIST ? mix(1.12, 0.62, smoothstep(HEEL, WAIST, p.x))
			: p.x < BALL ? mix(0.62, 1.45, smoothstep(WAIST, BALL, p.x))
			: 1.45 * sqrt(max(1.0 - sq((p.x - BALL) / 2.15), 0.0));
	float bend = (mod(p.z, 2.0) < 0.5 ? 1.0 : -1.0) * (0.2 * exp(-sq((p.x + 0.7) / 1.1)) - 0.18 * smoothstep(1.0, 3.6, p.x));
	return 1.0 - abs(p.y - bend) / max(wide, 0.001);
}

float in_sole(vec2 d) {
	return step(0.0, sole(by_print(d)));
}

void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(w.xyz);
	vec4 v = VIEW_MATRIX * w;    // drawn as if it lay a little nearer, as our_ring.gdshader is
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.38, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	vec2 d = floor(by_look(map) * vec2(4.0, 2.0));
	vec3 p = by_print(d);
	float deep = sole(p);
	float lit_side = in_sole(d - vec2(0.0, 1.0)) * in_sole(d - vec2(1.0, 0.0));    // 0: the edge toward the light
	float far_side = in_sole(d + vec2(0.0, 1.0)) * in_sole(d + vec2(1.0, 0.0));
	float on = step(0.0, deep) * max(lit_side * far_side, step(h1(mod(d, 64.0) + p.z), KEPT));
	bool dark = lit_side < 0.5 || abs(p.x + 1.2) < 0.17;
	bool bright = !dark && far_side < 0.5;
	float lit = step((p.z + 0.5) / PRINTS, left);
	vec3 c = dark ? bone_dark : bright ? bone_bright : bone;
	float much = 1.0;
	if (waits) {    // two who walk after each other, half a round apart; each print glows as it is trodden and dies down
		float ago = mod(floor(TIME * 7.0) - p.z, PRINTS * 0.5);
		c = (dark || bright ? ember_dark : deep > 0.45 ? ember_bright : ember) * (0.35 + 0.65 * max(1.0 - ago / 3.0, 0.0));
	} else if (lit < 0.5) {    // out: the dent alone
		c = vec3(0.0);
		much = dark ? 0.56 : 0.38;
	}
	ALBEDO = c;
	ALPHA = on * much * there * (1.0 - step(0.4, warned(map)));
}
