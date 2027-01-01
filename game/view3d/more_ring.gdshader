shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "zone.gdshaderinc"
#include "warned.gdshaderinc"
// MoreRing3D: footprints that go round, left and right by turns, toes ahead. PROVISIONAL (by eye), all of it: not as bright as a foe's warning.
uniform float half_ = 26.0;    // px, as far as the cloth goes to each side
uniform float left = 1.0;    // how much of its time is left: the rest of them are out
uniform bool waits = false;    // stepped on: the wave is on its way
uniform float there = 1.0;
uniform vec3 bone : source_color = vec3(0.62, 0.57, 0.46);
uniform vec3 ember : source_color = vec3(0.62, 0.27, 0.12);
const float REACH = 19.5;    // px: the line they go along, well within the tiles one steps on
const float PRINTS = 12.0;
const float ASIDE = 2.1;    // px: how far off that line each is
varying vec2 map;

// Whether `p` (px, along the way and across it) is on a print, `more` px wider all round.
float print_(vec2 p, float more) {
	float ball = length((p - vec2(1.4, 0.0)) / (vec2(2.1, 1.35) + more));
	float heel = length((p + vec2(2.3, 0.0)) / (vec2(1.15, 1.05) + more));
	return step(min(ball, heel), 1.0);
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
	vec2 at = (UV - 0.5) * 2.0 * half_;
	float piece = fract(atan(at.y, at.x) / TAU + 1.25) * PRINTS;
	float which = floor(piece);
	vec2 p = vec2((piece - which - 0.5) * TAU * REACH / PRINTS, length(at) - REACH - (mod(which, 2.0) < 0.5 ? ASIDE : -ASIDE));
	float on = print_(p, 0.0);
	float rim = print_(p, 0.4);
	float lit = step((which + 0.5) / PRINTS, left);
	if (waits) {    // two who walk after each other, half a round apart; each print glows as it is trodden and dies down
		float ago = mod(floor(TIME * 7.0) - which, PRINTS * 0.5);
		lit = 0.35 + 0.65 * max(1.0 - ago / 3.0, 0.0);
	}
	ALBEDO = (waits ? ember : bone) * lit * on;
	ALPHA = (on > 0.0 ? (lit > 0.0 ? 1.0 : 0.5) : rim * 0.45) * there * (1.0 - step(0.4, warned(map)));
}
