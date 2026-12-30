shader_type canvas_item;
#include "res://view3d/ice.gdshaderinc"
// A frozen tile of the river village's water, drawn flat by the game (DustView's plate) and laid on the water by town/laid.gdshader: the stream shows through it.
// PROVISIONAL (by eye): the colours, how clear it is.
uniform vec2 corner;    // world px of the plate's
uniform vec4 open = vec4(0.0);    // 1: water beyond that side (north, east, south, west)
const vec3 DEEP = vec3(0.42, 0.68, 0.86);
const vec3 PALE = vec3(0.66, 0.84, 0.94);
const vec3 WHITE = vec3(0.93, 0.97, 1.0);
const float MOST = 0.84;    // under the 0.9 that says a px glows (glow_mark.gdshader), its edges too
const vec3 SIDE = vec3(0.20, 0.40, 0.58);    // its thickness, seen from the south, and the dark under a crack

void fragment() {
	vec2 of = floor(UV / TEXTURE_PIXEL_SIZE);
	vec4 there = texelFetch(TEXTURE, ivec2(of), 0);    // red: frost along the bank
	vec2 px = of + corner;
	vec4 edge = ice_ends(px, open);
	float rim = min(min(edge.x, edge.y), min(edge.z, edge.w));
	vec2 floe = ice_floe(px);
	float tone = floor(floe.x * 3.0) / 2.0;
	vec4 c = vec4(mix(DEEP, PALE, tone), mix(0.70, 0.82, tone));
	c = mix(c, vec4(SIDE, 0.8), 0.7 * ice_floe(px - vec2(0.0, 1.0)).y);
	// a sheen: slanting strokes, on some floes
	float along = mod(px.x + px.y * 2.0 + floor(floe.x * 40.0), 29.0);
	c = mix(c, vec4(WHITE, 1.0), 0.5 * step(0.35, floe.x) * max(step(along, 2.5), step(5.0, along) * step(along, 5.5)));
	// frost: thick at the edge and the bank, in crumbs farther in
	float frost = max(max(step(rim, 1.5), step(edge.z, 3.5)), step(rim, 5.5) * step(0.25 + 0.13 * rim, ice_hash(floor(px / vec2(2.0, 1.0)) + 31.0)));
	c = mix(c, vec4(WHITE, 1.0), max(0.9 * floe.y, max(there.r, 0.85 * frost)));
	c = mix(c, vec4(SIDE, 1.0), step(edge.z, 2.5));
	COLOR = vec4(c.rgb, min(c.a, MOST) * step(0.5, there.a) * step(0.0, rim));
}
