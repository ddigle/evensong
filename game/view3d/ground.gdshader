shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
#include "veins.gdshaderinc"
// The floor: what the game draws lying on the ground (Flat3D's picture), the meadow where that does not reach. UV is in world px.
uniform sampler2D flat_view : source_color, filter_linear, repeat_disable;
uniform sampler2D meadow : source_color, filter_linear, repeat_enable;
uniform sampler2D signs : source_color, filter_nearest, repeat_disable;    // Flat3D.signs, over it and without light
uniform float cave = 0.0;    // 1: past the map lies rock, no meadow
uniform float veins = 0.0;    // how much the violet lines live: 1 in the second dungeon, less in the corrupted land above
uniform sampler2D rock : source_color, filter_nearest, repeat_disable;    // the tileset: ROCK_AT is a plain 16 px piece of the rock's top
const ivec2 ROCK_AT = ivec2(0, 96);
global uniform float shine;
uniform vec2 flat_at;     // world px of the picture's corner
uniform vec2 flat_size;
uniform vec2 map_size;

vec2 crisp(vec2 px) {
	vec2 seam = floor(px + 0.5);
	return seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
}

const float LINE_SHADE = 0.75;    // PROVISIONAL (by eye on boss 1's floor)
const float bayer[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

void fragment() {
	vec2 px = crisp(UV);
	vec3 c = cave > 0.5 ? texelFetch(rock, ROCK_AT + ivec2(floor(UV - 16.0 * floor(UV / 16.0))), 0).rgb : textureLod(meadow, px / 512.0, 0.0).rgb;
	vec2 in_map = step(vec2(0.0), UV) * step(UV, map_size);
	vec2 q = (px - flat_at) / flat_size;
	vec2 in_view = step(vec2(0.0), q) * step(q, vec2(1.0));
	vec4 v = textureLod(flat_view, q, 0.0);
	float drawn = in_view.x * in_view.y * in_map.x * in_map.y;
	c = mix(c, v.rgb, drawn * step(0.5, v.a));
	vec4 s = textureLod(signs, (floor(px) + 0.5 - flat_at) / flat_size, 0.0) * drawn;
	vec2 one = 1.0 / flat_size;    // a dark px round every line drawn on the floor: a boss's warnings stay readable in the red light he stands in
	vec2 at = (floor(px) + 0.5 - flat_at) / flat_size;
	float line = max(max(textureLod(signs, at + vec2(one.x, 0.0), 0.0).a, textureLod(signs, at - vec2(one.x, 0.0), 0.0).a),
			max(textureLod(signs, at + vec2(0.0, one.y), 0.0).a, textureLod(signs, at - vec2(0.0, one.y), 0.0).a));
	c *= 1.0 - LINE_SHADE * drawn * step(0.9, line);
	vec2 cell = floor(UV);
	ALBEDO = c * (1.0 - s.a) * under_clouds(cell);
	ivec2 b = ivec2(cell) % 4;
	vec2 lit_at = cell + 0.5;
	float d = distance(lit_at, zone.xy);
	float band = clamp((zone.z - d) / 16.0, 0.0, 1.0);   // Config.SAFE_EDGE_BAND_PX: the last px in, dithered
	vec3 lit = zone_light(lit_at) * step((bayer[abs(b.y) * 4 + abs(b.x)] + 0.5) / 16.0, band);
	lit += shine * drawn * (1.0 - smoothstep(0.01, 0.04, abs(v.a - 0.9)));    // glow_mark.gdshader's
	if (veins > 0.0) {
		lit += vein_light(cell, TIME) * vein_of(v.rgb) * veins * drawn / max(dot(c, vec3(0.4)), 0.05);
	}
	EMISSION = c * lit * (1.0 - s.a) + s.rgb;
}
