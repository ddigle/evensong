shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://view3d/casts/ceiling.gdshaderinc"
#include "res://view3d/window.gdshaderinc"
// Casts3D: upright light. kind 0 a pillar, 1 shafts from the sky, 2 a falling streak (its head below), 3 a slash (a crescent), 4 a glow, 5 a star in
// the picture's own dots, with a dark edge: `size` is from point to point. In a picture of whole dots a sheet of light hides what is behind it as a wall does: there
// it is thin before this machine's player.
global uniform vec3 hero;
instance uniform vec3 hue = vec3(1.0);
instance uniform vec2 size = vec2(1.0, 8.0);    // units
instance uniform float there = 1.0;
instance uniform float grow = 1.0;
instance uniform int kind = 0;
instance uniform float clear = 0.0;    // how much of what is behind it shows through it, everywhere
uniform float before_him = 0.6;    // PROVISIONAL (by eye): and how much more before him
varying flat vec2 middle;

void vertex() {
	vec4 m = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle = floor((m.xy / m.w * 0.5 + 0.5) * VIEWPORT_SIZE);
}
bool in_star(vec2 d, float arm) {
	vec2 q = sqrt(abs(d) / arm);
	return q.x + q.y <= 1.0;
}
const float bay[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
float soft(float x, float t) {    // noise along x that slides
	float i = floor(x);
	return mix(hash2(vec2(i, t)), hash2(vec2(i + 1.0, t)), smoothstep(0.0, 1.0, x - i));
}
void fragment() {
	vec2 cells = floor(size * 16.0 * look_dots);
	vec2 px = floor(UV * cells);
	vec2 p = (px + 0.5) / cells;
	float up = 1.0 - p.y;
	float x = abs(p.x - 0.5) * 2.0;
	float a = 0.0;
	if (kind == 0) {
		float wide = there * (0.75 + 0.25 * hash2(vec2(floor(TIME * 24.0), 1.0)));
		a = smoothstep(wide, wide * 0.25, x);
		a += 0.7 * step(x, wide * 0.35);
		a *= 0.7 + 0.5 * hash2(vec2(floor(px.x / look_grains()), floor(px.y / look_grains() / 9.0 + TIME * 40.0)));
		a *= step(up, grow) * (1.0 - 0.75 * up);
	} else if (kind == 1) {
		float slant = p.x * 9.0 + up * 1.6;
		a = pow(soft(slant + TIME * 0.35, 2.0), 2.2) * 0.8 + pow(soft(slant * 2.3 - TIME * 0.5, 5.0), 3.0) * 0.5;
		a *= smoothstep(1.0, 0.45, x) * smoothstep(0.0, 0.25, up) * there;
	} else if (kind == 2) {
		a = (1.0 - x) * pow(1.0 - up, 1.8) * 1.4 + step(x, 0.35) * pow(1.0 - up, 3.0);
		a *= there;
	} else if (kind == 3) {
		vec2 q = p * 2.0 - 1.0;
		float r = length(q);
		float ang = fract(atan(q.y, q.x) / 6.28318 + 0.5);
		float along = ang / max(grow, 0.001);
		float thick = 0.34 * sin(clamp(along, 0.0, 1.0) * 3.14159) * there;
		a = step(along, 1.0) * step(r, 0.98) * smoothstep(0.98 - thick, 0.98, r) * (0.35 + 0.9 * along);
	} else {
		a = pow(max(1.0 - length(p * 2.0 - 1.0), 0.0), 2.0) * there * (kind == 5 ? 0.5 : 1.0);
	}
	ivec2 b = ivec2(px) % 4;
	a = floor(clamp(a, 0.0, 2.0) * 6.0 + (bay[b.y * 4 + b.x] + 0.5) / 16.0) / 6.0;
	float thin = clear;
	if (look_dots > 1.0 && kind != 3) {    // a slash is his own
		thin = 1.0 - (1.0 - clear) * (1.0 - before_him * window_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, hero));
	}
	ALBEDO = held(hue * a) * (1.0 - thin);
	ALPHA = gives_way(ALBEDO);
	if (kind == 5) {
		float arm = max(0.5 / fwidth(UV.x) - 1.0, 1.0);    // dots
		vec2 d = abs(floor(FRAGCOORD.xy) - middle);
		if (in_star(d, arm)) {
			ALBEDO = in_star(d, arm * 0.5) ? vec3(1.0) : hue / brightest(hue);
			ALPHA = 1.0;
		} else if (in_star(d - vec2(1.0, 0.0), arm) || in_star(d - vec2(0.0, 1.0), arm)) {
			ALBEDO = hue * 0.06;
			ALPHA = 1.0;
		}
	}
}
