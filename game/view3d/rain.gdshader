shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "by_look.gdshaderinc"
// Weather3D's falling rain: every instance a streak that falls again and again somewhere in a box round the look, each time elsewhere. All of it goes by
// TIME (whole falls in the 3600 s after which that begins again: no jump). INSTANCE_CUSTOM: four chances. UV: the streak's corner.
// In a picture of whole dots one is a dot wide, brighter toward its lower end: as wide as a px it was a bar.
const vec3 BOX = vec3(44.0, 16.0, 40.0);    // units
const float FALLS = 1.25;    // a second; PROVISIONAL (by eye), as all here
uniform float much = 0.0;    // 0..1 of the streaks are there
uniform vec3 look = vec3(0.0);
uniform vec3 tone : source_color = vec3(0.7, 0.8, 0.95);
uniform float clear = 0.3;
global uniform float gale;
varying float low;    // how far down the streak (0..1)

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float t = TIME * FALLS + own.z;
	float turn = floor(t);
	vec2 base = vec2(hash(own.xy + turn * 0.137), hash(own.yx + turn * 0.219)) * BOX.xz;
	vec2 on = look.xz + (fract((base - look.xz) / BOX.xz + 0.5) - 0.5) * BOX.xz;
	float high = (1.0 - fract(t)) * BOX.y;
	float lean = 0.1 + 0.3 * gale;    // to the right as it falls, with the wind
	vec3 up = normalize(vec3(-lean, 1.0, 0.0));
	float there = step(own.w, much);
	vec3 at = vec3(on.x - lean * high, look.y - 1.0 + high, on.y);
	vec3 side = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
	float wide = look_dots > 1.5 ? (own.x > 0.8 ? 2.1 : 1.15) / (16.0 * look_dots) : 1.0 / 16.0;    // a little over a dot: no gap where it leans
	low = 0.5 - UV.y;
	VERTEX = at + (side * UV.x * wide + up * UV.y * (0.5 + 0.5 * own.x)) * there;    // an instance never turns
}

void fragment() {
	ALBEDO = tone;
	ALPHA = look_dots > 1.5 ? clear * mix(0.4, 2.1, low * low) : clear;
}
