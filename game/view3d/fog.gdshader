shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "zone.gdshaderinc"
// Weather3D's fog: sheets that lie over the ground and drift, over its heights too, in whole px of the game, thinner round the player. PROVISIONAL (by eye), all of it.
// Through a camera of whole dots it is another one's work: fog_dots.gdshader.
uniform float much = 0.0;
uniform vec3 tone : source_color = vec3(0.8, 0.84, 0.88);
uniform float turn = 0.0;    // each sheet another part of the noise, another way
global uniform vec3 hero;
uniform sampler2D land : filter_linear, repeat_disable;    // how high the ground is (units), 0 at its edges
uniform vec4 land_at = vec4(0.0, 0.0, 1.0, 1.0);    // its corner and size (units, x and z)
varying vec3 at;

float high(vec2 p) {
	return textureLod(land, (p - land_at.xy) / land_at.zw, 0.0).r;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// it lies over the ground, over the higher side of a bank
	float up = max(high(at.xz), max(max(high(at.xz + vec2(1.0, 0.0)), high(at.xz - vec2(1.0, 0.0))), max(high(at.xz + vec2(0.0, 1.0)), high(at.xz - vec2(0.0, 1.0)))));
	VERTEX.y += max(up, 0.0);
}

void fragment() {
	vec2 px = floor(flat_px(at) / 2.0) * 2.0;
	float n = textureLod(cloud_noise, px / 520.0 + turn * 0.37 + TIME * vec2(40.0, 9.0 - 18.0 * turn) / 3600.0, 0.0).r * 0.7
			+ textureLod(cloud_noise, px / 170.0 + turn * 0.61 + TIME * vec2(90.0, 0.0) / 3600.0, 0.0).r * 0.3;
	float thick = floor(smoothstep(0.3, 0.66, n) * 6.0 + 0.5) / 6.0;
	float near = smoothstep(1.0, 5.5, distance(at.xz * vec2(1.0, ground_depth), hero.xz * vec2(1.0, ground_depth)));
	ALBEDO = tone;
	ALPHA = thick * 0.36 * much * mix(0.35, 1.0, near);
}
