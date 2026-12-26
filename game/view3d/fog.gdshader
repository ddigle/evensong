shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "zone.gdshaderinc"
// Weather3D's fog: sheets that lie over the ground and drift, in whole px of the game, thinner round the player. PROVISIONAL (by eye), all of it.
uniform float much = 0.0;
uniform vec3 tone : source_color = vec3(0.8, 0.84, 0.88);
uniform float turn = 0.0;    // each sheet another part of the noise, another way
global uniform vec3 hero;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 px = floor(flat_px(at) / 2.0) * 2.0;
	float n = textureLod(cloud_noise, px / 520.0 + turn * 0.37 + TIME * vec2(40.0, 9.0 - 18.0 * turn) / 3600.0, 0.0).r * 0.7
			+ textureLod(cloud_noise, px / 170.0 + turn * 0.61 + TIME * vec2(90.0, 0.0) / 3600.0, 0.0).r * 0.3;
	float thick = floor(smoothstep(0.3, 0.66, n) * 6.0 + 0.5) / 6.0;
	float near = smoothstep(1.0, 5.5, distance(at.xz * vec2(1.0, 0.62), hero.xz * vec2(1.0, 0.62)));
	ALBEDO = tone;
	ALPHA = thick * 0.36 * much * mix(0.35, 1.0, near);
}
