shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// Weather3D's fog in a picture of whole dots, where one looks from so low that a tree stands through any sheet of it: its trunk went under and its crown hung over the white,
// as clear as on a fine day. So it is one pass over what is drawn, which asks of every dot how high over the ground it is: three layers, one on another, and a thing is
// in each as deep as the layer goes on over it, so the fog thins up a trunk, a wall and somebody's legs. As fine as the dots are. PROVISIONAL (by eye), all of it.
#include "zone.gdshaderinc"
uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform float much = 0.0;
uniform vec3 tone : source_color = vec3(0.8, 0.84, 0.88);
uniform bool thrifty = false;    // View3D.cheap: without the middle one
global uniform vec3 hero;
uniform sampler2D land : filter_linear, repeat_disable;    // how high the ground is (units), 0 at its edges
uniform vec4 land_at = vec4(0.0, 0.0, 1.0, 1.0);    // its corner and size (units, x and z)
const vec3 TOP = vec3(0.7, 2.6, 20.0);    // how high each layer goes (units): the middle one as far as a head, the last far over the trees: where it ended just above them
    // their crowns had next to none of it and hung black over the white
const vec3 THICK = vec3(0.28, 0.14, 0.30);    // how much of what lies on the ground each hides where it is thickest
const float STEPS = 40.0;
const float AT_HIM = 0.12;    // how much of it is left about the player
const float STANDS_OUT = 0.25;    // card.gdshader draws whoever stands half a unit nearer to the eye, that is so much higher

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texelFetch(depth, ivec2(FRAGCOORD.xy), 0).r, 1.0);
	vec3 at = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec3 eye = normalize(CAMERA_POSITION_WORLD - at);
	vec2 on = (flat_px(at) / vec2(16.0, 16.0 * ground_depth) - land_at.xy) / land_at.zw;
	vec4 round_it = textureGather(land, on);
	float most = max(max(round_it.x, round_it.y), max(round_it.z, round_it.w));
	float least = min(min(round_it.x, round_it.y), min(round_it.z, round_it.w));
	// half way down a terrace's edge there is no ground: what lies on top of it was as if it stood over the ground, and the fog had a hem there
	float high = mix(textureLod(land, on, 0.0).r, most, smoothstep(0.4, 0.8, most - least));
	float up = max(at.y - high - STANDS_OUT, 0.0);
	float grain = bayer[(int(FRAGCOORD.y) & 3) * 4 + (int(FRAGCOORD.x) & 3)] / 16.0;
	float clear = 1.0;
	for (int i = 0; i < 3; i++) {
		if (thrifty && i == 1) {
			continue;
		}
		float turn = float(i);
		vec3 there = at + eye * (max(TOP[i] * 0.5 - up, 0.0) / eye.y);    // where the way to the eye comes through the middle of it
		vec2 px = flat_px(there);
		float n = textureLod(cloud_noise, px / 520.0 + turn * 0.37 + TIME * vec2(40.0, 9.0 - 18.0 * turn) / 3600.0, 0.0).r * 0.7
				+ textureLod(cloud_noise, px / 170.0 + turn * 0.61 + TIME * vec2(90.0, 0.0) / 3600.0, 0.0).r * 0.3;
		clear *= 1.0 - smoothstep(0.3, 0.66, n) * THICK[i] * clamp(1.0 - up / TOP[i], 0.0, 1.0);
	}
	float near = smoothstep(1.0, 5.5, distance(at.xz * vec2(1.0, ground_depth), hero.xz * vec2(1.0, ground_depth)));
	ALBEDO = tone;
	ALPHA = floor((1.0 - clear) * STEPS + grain) / STEPS * much * mix(AT_HIM, 1.0, near);
}
