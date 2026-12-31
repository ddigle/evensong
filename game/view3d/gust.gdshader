shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "by_look.gdshaderinc"
// Weather3D's gusts: thin pale lines that run with the wind over the ground and rise a little. All of it goes by TIME (whole runs in 3600 s: no jump).
// UV.x: how far back along the line, UV.y: its side. INSTANCE_CUSTOM: four chances. PROVISIONAL (by eye), all of it.
const vec2 BOX = vec2(40.0, 34.0);    // units
const float RUNS = 0.25;    // a second
const float WAY = 22.0;    // units in a run
uniform float much = 0.0;
uniform vec3 look = vec3(0.0);
uniform vec3 tone : source_color = vec3(1.0);
varying float clear;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float t = TIME * RUNS + own.z;
	float turn = floor(t);
	vec2 base = vec2(hash(own.xy + turn * 0.137), hash(own.yx + turn * 0.219)) * BOX;
	vec2 on = look.xz + (fract((base - look.xz) / BOX + 0.5) - 0.5) * BOX;
	float s = fract(t) * WAY - UV.x * (4.0 + 3.0 * own.x);    // along it
	float wave = s * 0.7 + own.y * 6.28;
	vec3 at = vec3(on.x - WAY * 0.5 + s, look.y + 0.9 + 1.6 * own.y + 0.28 * sin(wave), on.y + 0.5 * sin(wave * 0.6 + 1.0));
	VERTEX = at + INV_VIEW_MATRIX[1].xyz * UV.y * (look_dots > 1.5 ? 1.5 / look_dots : 1.3) / 16.0;    // an instance never turns
	clear = sin(3.1416 * UV.x) * smoothstep(0.0, 0.2, fract(t)) * smoothstep(1.0, 0.7, fract(t)) * (look_dots > 1.5 ? 0.6 : 0.4) * much * step(own.w, much);
}

void fragment() {
	ALBEDO = tone;
	ALPHA = clear;
}
