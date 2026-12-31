shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled, fog_disabled;
// Ore the earth dust shows (DeepStars), seen through the rock: UV2.x = 1 a star that faces the camera, 0 the corners of its tile, on the ground.
// COLOR = the ore's; INSTANCE_CUSTOM.x = where in its beat it is, y = 1: it lies buried (half of the beat small), z = 1: a crystal.
#include "res://view3d/by_look.gdshaderinc"
global uniform vec3 hero;
uniform float left = 1.0;    // how much of it is there: it goes out at the end
const float BLOCKS = 13.0;    // the star's quad across, in the figures' px (1 / 16 tile)
const float UP = 0.12;
varying flat float star;
varying flat float arms;
varying flat float there;
varying flat vec3 tone;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz + vec3(0.0, UP, 0.0);
	star = UV2.x;
	tone = COLOR.rgb;
	arms = fract(TIME / 0.8 + INSTANCE_CUSTOM.x) < (INSTANCE_CUSTOM.y > 0.5 ? 0.5 : 0.25) ? 1.0 : 3.0 + 2.0 * INSTANCE_CUSTOM.z;
	vec2 off = abs((VIEW_MATRIX * vec4(at, 1.0)).xy - (VIEW_MATRIX * vec4(hero, 1.0)).xy);
	there = left * (by_look(at.xz - hero.xz).y < 0.0 && off.x < 0.6 && off.y < 0.8 ? 0.3 : 1.0);    // behind who plays here, not over him
	if (star > 0.5) {
		at += (INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) + INV_VIEW_MATRIX[1].xyz * (0.5 - UV.y)) * BLOCKS / 16.0;
	} else {
		at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	if (star > 0.5) {
		vec2 q = abs(floor(UV * BLOCKS) - 6.0);
		float far = q.x + q.y;
		float arm = min(q.x, q.y);
		bool lit = arm < 0.5 && far <= arms || far <= 1.0;
		bool rim = arm < 1.5 && far <= arms + 1.0;
		if (!lit && !rim) {
			discard;
		}
		ALBEDO = lit ? (far < 0.5 ? vec3(1.0, 0.98, 0.92) : tone) : vec3(0.02, 0.01, 0.015);
		ALPHA = there * (lit ? 1.0 : 0.7);
	} else {
		vec2 b = floor(UV * 32.0);
		vec2 q = min(b, 31.0 - b) - 2.0;    // from the nearest side, and clear of the next tile's
		bool lit = min(q.x, q.y) >= 0.0 && (q.x < 2.0 && q.y < 8.0 || q.y < 3.0 && q.x < 7.0);    // what runs across is seen aslant: thicker
		if (!lit) {
			discard;
		}
		ALBEDO = tone * 0.8;
		ALPHA = there * 0.5;
	}
}
