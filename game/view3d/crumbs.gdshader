shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never, specular_disabled, diffuse_lambert_wrap;
// Crumbs3D: dust that trickles out of a loose roof, always at the same places: a thread that never stops onto the heap below, two beside it that come and go,
// now and then a stone, and the puff where it all lands. All of it goes by TIME, in whole px. UV: the corner. UV2.x: which grain (0..1 over all of its kind),
// UV2.y: the kind, 0 the thread, 1 and 2 those beside it, 3 the puff, 4 the stone. INSTANCE_CUSTOM.x: where in its rounds a place begins.
// Where the picture is of whole dots (look_dots) a grain is one or two of those, and there are more of them (Crumbs3D.FINE): a px is four dots there, and the thread was
// a pile of bricks.
#include "by_look.gdshaderinc"
const float HIGH = 5.4;    // units
// PROVISIONAL (by eye): s from the roof to the floor, of a puff, and from stone to stone; how far off the other threads hang (units).
const float FALL = 0.85;
const float PUFF = 0.9;
const float EVERY = 3.1;
const float ASIDE = 0.62;
uniform sampler2D signs : source_color, filter_nearest, repeat_disable;    // Flat3D.signs, as drip.gdshader has it: dust never hides a warning
uniform vec2 flat_at;
uniform vec2 flat_size = vec2(1.0);
global uniform float ground_depth;    // Ground3D.A
varying vec2 behind;    // px of the floor one sees it before
varying float show;
varying flat float tone;
varying flat vec2 dots;    // how large it is in whole dots (0: it is in px)
varying vec2 on;    // where in it, in those, from its upper left

void vertex() {
	float kind = floor(UV2.y + 0.5);
	float own = INSTANCE_CUSTOM.x;
	float odd = fract(sin(UV2.x * 91.7 + kind * 17.3) * 4375.5);
	float odd2 = fract(odd * 57.31);
	float odd3 = fract(odd * 311.7);
	bool fine = look_dots > 1.5;
	vec3 mid = vec3(0.0);
	vec2 size = vec2(1.0);
	tone = 0.5 + 0.5 * odd;
	if (kind < 2.5) {
		float k = fract(TIME / (fine ? FALL * (0.9 + 0.35 * odd2) : FALL) + UV2.x + odd * 0.06);
		float side = kind < 0.5 ? 0.0 : (kind < 1.5 ? -1.0 : 1.0);
		mid = vec3(side * ASIDE * (0.8 + 0.4 * own) + (odd - 0.5) * (0.05 + 0.16 * k), HIGH * (1.0 - k * k) + 0.12, side * 0.3 * (own - 0.5) + 0.05);
		size = kind < 0.5 ? vec2(odd > 0.6 ? 3.0 : 2.0, 2.0 + floor(4.0 * k)) : vec2(odd > 0.7 ? 2.0 : 1.0, 1.0 + floor(3.0 * k));
		if (fine) {    // thickest in its middle
			mid.x = side * ASIDE * (0.8 + 0.4 * own) + (odd + odd3 - 1.0) * (0.04 + 0.15 * k);
			size = vec2(odd2 > 0.7 ? 2.0 : 1.0, 2.0 + floor((kind < 0.5 ? 6.0 : 4.0) * k));
		}
		show = smoothstep(0.12, 0.66, k) * (kind < 0.5 ? 1.0 : smoothstep(0.1, 0.4, sin(TIME * 0.8 + own * 6.283 + side * 1.9)));    // no roof is drawn: it comes out of the dark
	} else if (kind < 3.5) {
		float k = fract(TIME / PUFF + UV2.x);
		float a = odd * 6.283;
		mid = vec3(cos(a), 0.0, sin(a)) * (0.18 + 0.55 * k);
		mid.y = 0.12 + 0.3 * k;
		size = vec2(fine ? 1.0 + floor(1.8 * odd2 + k) : 2.0 + floor(2.0 * k));
		show = 0.6 * (1.0 - k) * smoothstep(0.0, 0.15, k);
	} else {
		float since = mod(TIME + own * EVERY + UV2.x * 1.3, EVERY) - 0.55;    // s since it met the floor
		float k = (since + 0.55) / 0.55;
		float b = since / 0.4;
		mid = k < 1.0 ? vec3(0.35 - 0.5 * UV2.x, HIGH * (1.0 - k * k), 0.1) : vec3(0.35 - 0.5 * UV2.x + 0.3 * b, 1.3 * b * (1.0 - b), 0.1);
		mid.y += 0.1;
		size = fine ? vec2(5.0, 4.0) : vec2(3.0, 3.0);
		tone = 0.1;
		show = (k < 1.0 ? smoothstep(0.12, 0.66, k) : 1.0) * step(0.0, k) * step(b, 1.0);
	}
	dots = vec2(0.0);
	if (fine) {    // it does not fade: there are fewer of them
		show = step(max(odd3, 0.02), show);
		dots = size;
		on = (vec2(UV.x, -UV.y) + 0.5) * size;
	}
	VERTEX = mid + (INV_VIEW_MATRIX[0].xyz * UV.x * size.x + INV_VIEW_MATRIX[1].xyz * UV.y * size.y) * step(0.01, show) / 16.0;    // an instance never turns
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	behind = (at.xz - INV_VIEW_MATRIX[2].xz * at.y / INV_VIEW_MATRIX[2].y) * vec2(16.0, 16.0 * ground_depth);
	NORMAL = vec3(0.0, 1.0, 0.0);
	if (fine) {
		vec4 p = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(mid, 1.0));
		vec2 low = floor((p.xy / p.w * 0.5 + 0.5) * VIEWPORT_SIZE);
		POSITION = vec4(((low + (vec2(UV.x, UV.y * sign(PROJECTION_MATRIX[1][1])) + 0.5) * size * show) / VIEWPORT_SIZE * 2.0 - 1.0) * p.w, p.z, p.w);
	} else {
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	}
}

void fragment() {
	ALBEDO = mix(vec3(0.5, 0.43, 0.32), vec3(1.0, 0.91, 0.7), tone);    // the rock's own, lit by the lamps alone: what shines by itself is a spark or a spell
	if (dots.x > 4.0) {    // the stone: its corners are off, its upper side is pale and its lower one dark
		vec2 d = min(floor(on), dots - 1.0 - floor(on));
		if (d.x + d.y < 1.0) {
			discard;
		}
		ALBEDO *= on.y < 1.0 ? 1.5 : on.y > 3.0 ? 0.55 : 1.0;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALPHA = show * (1.0 - textureLod(signs, (floor(behind) + 0.5 - flat_at) / flat_size, 0.0).a);
}
