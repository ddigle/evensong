#ifndef FOG
#define FOG
#include "zone.gdshaderinc"
// Weather3D's fog: sheets that lie over the ground and drift, over its heights too, in whole px of the game, thinner round the player. PROVISIONAL (by eye), all of it.
// With DOTS (a picture of whole dots: Weather3D has fog_dots.gdshader there) as fine as the dots are, and it thickens from where a sheet passes through somebody down to
// his feet: a sheet that is as thick at once cut him in two.
#ifdef DOTS
uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform float lies = 1.0;    // how high over the ground the sheet does (Weather3D.SHEETS)
#endif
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
#ifdef DOTS
	vec2 px = flat_px(at);
	float steps = 14.0;
	float grain = bayer[(int(FRAGCOORD.y) & 3) * 4 + (int(FRAGCOORD.x) & 3)] / 16.0;
#else
	vec2 px = floor(flat_px(at) / 2.0) * 2.0;
	float steps = 6.0;
	float grain = 0.5;
#endif
	float n = textureLod(cloud_noise, px / 520.0 + turn * 0.37 + TIME * vec2(40.0, 9.0 - 18.0 * turn) / 3600.0, 0.0).r * 0.7
			+ textureLod(cloud_noise, px / 170.0 + turn * 0.61 + TIME * vec2(90.0, 0.0) / 3600.0, 0.0).r * 0.3;
	float thick = floor(smoothstep(0.3, 0.66, n) * steps + grain) / steps;
#ifdef DOTS
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texelFetch(depth, ivec2(FRAGCOORD.xy), 0).r, 1.0);
	thick *= smoothstep(0.0, lies * 2.0 - 0.5, VERTEX.z - back.z / back.w);    // the ground under it is two of its heights behind it, and where he stands so far less a half: card.gdshader draws him that much nearer
#endif
	float near = smoothstep(1.0, 5.5, distance(at.xz * vec2(1.0, ground_depth), hero.xz * vec2(1.0, ground_depth)));
	ALBEDO = tone;
	ALPHA = thick * 0.36 * much * mix(0.35, 1.0, near);
}
#endif
