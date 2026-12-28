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
global uniform float wet;    // how much rain lies on it (Weather.damp)
uniform vec2 flat_at;     // world px of the picture's corner
uniform vec2 flat_size;
uniform vec2 map_size;

vec2 crisp(vec2 px) {
	vec2 seam = floor(px + 0.5);
	return seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
}

// Rain on the ground at px `px`: darker all over, water in the hollows with the sky in it, and rings where drops fall while it rains. PROVISIONAL (by eye).
const vec3 SKY = vec3(0.36, 0.42, 0.5);
uniform float rain = 0.0;

vec3 rained(vec3 c, vec2 px) {
	c *= 1.0 - 0.3 * wet;
	float low = textureLod(cloud_noise, px / 170.0 + vec2(0.31, 0.07), 0.0).r + 0.12 * textureLod(cloud_noise, px / 45.0, 0.0).r;
	float deep = low - mix(0.9, 0.76, wet) - 0.05 * smoothstep(0.95, 1.15, c.g / max(c.r, 0.001));
	if (deep < 0.0) {
		return c;
	}
	vec3 water = mix(c * 0.5, SKY, 0.3);
	water = mix(water, SKY * 1.4, step(0.62, textureLod(cloud_noise, px * vec2(0.012, 0.03) + TIME * vec2(20.0, 8.0) / 3600.0, 0.0).r) * 0.5);
	vec2 cell = floor(px / 13.0);
	float turn = TIME * 1.7 + 17.0 * fract(sin(dot(cell, vec2(12.99, 78.23))) * 437.5);
	vec2 mid = (cell + 0.3 + 0.4 * fract(vec2(floor(turn) * 0.37, floor(turn) * 0.71) + cell * 0.3)) * 13.0;
	float k = fract(turn);
	float ring = step(abs(length((px - mid) * vec2(1.0, 1.5)) - k * 6.0), 0.6) * (1.0 - k) * rain;
	water += ring * 0.28;
	return mix(water, c * 0.8, step(deep, 0.012));    // a dark px of bank
}

const float LINE_SHADE = 0.75;    // PROVISIONAL (by eye on boss 1's floor)

void fragment() {
	vec2 px = crisp(UV);
	vec3 c = cave > 0.5 ? texelFetch(rock, ROCK_AT + ivec2(floor(UV - 16.0 * floor(UV / 16.0))), 0).rgb : textureLod(meadow, px / 512.0, 0.0).rgb;
	vec2 in_map = step(vec2(0.0), UV) * step(UV, map_size);
	vec2 q = (px - flat_at) / flat_size;
	vec2 in_view = step(vec2(0.0), q) * step(q, vec2(1.0));
	vec4 v = textureLod(flat_view, q, 0.0);
	float drawn = in_view.x * in_view.y * in_map.x * in_map.y;
	c = mix(c, v.rgb, drawn * step(0.5, v.a));
	c = leafy(c);
	vec4 s = textureLod(signs, (floor(px) + 0.5 - flat_at) / flat_size, 0.0) * drawn;
	vec2 one = 1.0 / flat_size;    // a dark px round every line drawn on the floor: a boss's warnings stay readable in the red light he stands in
	vec2 at = (floor(px) + 0.5 - flat_at) / flat_size;
	float line = max(max(textureLod(signs, at + vec2(one.x, 0.0), 0.0).a, textureLod(signs, at - vec2(one.x, 0.0), 0.0).a),
			max(textureLod(signs, at + vec2(0.0, one.y), 0.0).a, textureLod(signs, at - vec2(0.0, one.y), 0.0).a));
	c *= 1.0 - LINE_SHADE * drawn * step(0.9, line);
	vec2 cell = floor(UV);
	if (wet > 0.0 && cave < 0.5) {
		c = rained(c, cell);
	}
	ALBEDO = c * (1.0 - s.a) * under_clouds(cell);
	vec3 lit = zone_dots(cell + 0.5, cell);
	lit += shine * drawn * (1.0 - smoothstep(0.01, 0.04, abs(v.a - 0.9)));    // glow_mark.gdshader's
	if (veins > 0.0) {
		lit += vein_light(cell, TIME) * vein_of(v.rgb) * veins * drawn / max(dot(c, vec3(0.4)), 0.05);
	}
	EMISSION = c * lit * (1.0 - s.a) + s.rgb;
}
