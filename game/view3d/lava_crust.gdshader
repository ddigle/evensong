shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
stencil_mode read, compare_not_equal, 2;    // not over the folk, as burning_ground.gdshader
#include "zone.gdshaderinc"
#include "ice.gdshaderinc"
#define LIES_UNDER
#include "warned.gdshaderinc"
global uniform float past_roof;
// Lava3D: what the ice dust froze of a pool of lava, on the pool's own cloth: floes of dark stone pale with frost, no light of its own but what still glows in a few
// cracks, broken off where the lava goes on. PROVISIONAL (by eye): the colours.
const float PAST = 6.0;    // BurningGround3D.LIGHT_PX
const vec3 STONE = vec3(0.030, 0.040, 0.052);
const vec3 PALE = vec3(0.075, 0.098, 0.120);
const vec3 FROST = vec3(0.300, 0.400, 0.470);
const vec3 SIDE = vec3(0.008, 0.010, 0.014);
const vec3 GLOW = vec3(0.420, 0.070, 0.012);
uniform sampler2D tiles : filter_nearest;    // the map, a px a tile: 0 no lava, 0.5 lava, 1 frozen (Lava3D)
uniform sampler2D ask : filter_linear, repeat_disable;    // where the floor shows the lava itself (DeepLook.melts): how far within it each place is (DeepGround.ask, its A)
uniform vec2 land = vec2(0.0);    // and how many tiles that is; none: the pool is round
instance uniform vec4 own;    // as burning_ground.gdshader has it
varying vec2 at;    // px from its middle
varying vec2 map;

void vertex() {
	at = (UV - 0.5) * 2.0 * (own.y + PAST);
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(w.xyz);
	vec4 v = VIEW_MATRIX * w;
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.2 + past_roof, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

float held(ivec2 c) {
	return texelFetch(tiles, clamp(c, ivec2(0), textureSize(tiles, 0) - 1), 0).r;
}

// 1: lava that is none of the crust.
float runs(ivec2 c) {
	float h = held(c);
	return step(0.25, h) * step(h, 0.75);
}

void fragment() {
	vec2 px = floor(map * 2.0) / 2.0;
	ivec2 c = ivec2(floor(map / 16.0));
	float shore = own.y - length(at);    // toward the floor the pool ends in
	if (land.x > 0.0) {
		shore = (textureLod(ask, px / 16.0 / land, 0.0).a - 0.5) * 32.0;
	}
	if (held(c) < 0.75 || shore < 0.0) {
		discard;
	}
	vec4 open = vec4(runs(c + ivec2(0, -1)), runs(c + ivec2(1, 0)), runs(c + ivec2(0, 1)), runs(c + ivec2(-1, 0)));
	vec4 edge = ice_ends(px, open);
	float rim = min(min(edge.x, edge.y), min(edge.z, edge.w));
	if (rim < 0.0) {
		discard;
	}
	vec2 floe = ice_floe(px);
	float tone = floor(floe.x * 3.0) / 2.0;
	vec3 look = mix(STONE, PALE, tone) * (0.85 + 0.3 * ice_hash(px + 13.0));
	float deep = step(0.72, ice_hash(floor(px / 7.0) + 5.0));    // where it has not set to the bottom
	look = mix(look, mix(SIDE, GLOW * (0.75 + 0.25 * sin(TIME * 1.7 + own.x * 50.0)), deep), floe.y);
	float frost = max(step(min(rim, shore), 1.0), step(min(rim, shore), 5.0) * step(0.35 + 0.12 * min(rim, shore), ice_hash(floor(px) + 31.0)));
	look = mix(look, FROST, 0.85 * frost * (1.0 - floe.y));
	look = mix(look, SIDE, step(edge.z, 1.5) * open.z);    // its thickness, seen from the south
	float shown = 1.0 - warned(map);
	ALBEDO = look * shown;
	ALPHA = shown;
}
