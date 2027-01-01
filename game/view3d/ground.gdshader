shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
#include "veins.gdshaderinc"
#include "signed.gdshaderinc"    // Flat3D.signs, over it and without light
#include "ash.gdshaderinc"
#include "puddle.gdshaderinc"
// The floor: what the game draws lying on the ground (Flat3D's picture), the meadow where that does not reach. UV is in world px.
uniform sampler2D flat_view : source_color, filter_linear, repeat_disable;
uniform sampler2D meadow : source_color, filter_linear, repeat_enable;
uniform sampler2D meadow_dots : filter_nearest, repeat_disable;    // the meadow where the picture is of whole dots (assets/concept/04-env/meadow/meadow_dots.py): a dot of it
// to a dot, as the corrupted land's. sRGB, as it is
uniform bool meadow_fine = false;    // then there is no meadow in the flat picture (wild_edge.gdshader)
uniform float moon = 0.0;    // 0 till the sun is down, 1 by night (View3D)
// What the meadow makes of the moon's blue light: by itself it was as blue as water beside the village's grass and its own bushes. PROVISIONAL (by eye).
const vec3 MOONLIT = vec3(1.28, 1.1, 0.68);
// And of what is left of it under a closed sky: what is as dark as that the picture's last tones turn navy (the village's air), and the field lay as blue as water round its
// own green bushes. Darker than on a clear night all the same. PROVISIONAL (by eye).
const vec3 CLOUDED = vec3(1.2, 1.5, 0.8);
global uniform float overcast;    // View3D._set_sky
uniform float cave = 0.0;    // 1: past the map lies rock, no meadow
uniform float veins = 0.0;    // how much the violet lines live: 1 in the second dungeon, less in the corrupted land above
uniform sampler2D rock : source_color, filter_nearest, repeat_disable;    // the tileset: ROCK_AT is a plain 16 px piece of the rock's top
const ivec2 ROCK_AT = ivec2(0, 96);
global uniform float shine;
uniform vec2 map_size;

vec2 crisp(vec2 px) {
	vec2 seam = floor(px + 0.5);
	return seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
}

// Rain on the ground at px `px`, where the picture is not of whole dots (there: puddle()): water in the hollows with the sky in it, and rings where drops fall while it
// rains. PROVISIONAL (by eye).
uniform float rain = 0.0;
const vec3 SKY = vec3(0.36, 0.42, 0.5);

vec3 rained(vec3 c, vec2 px) {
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

vec3 as_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

vec3 as_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// What of the meadow is to be seen under the flat picture's colour `v`, and that over it. `stands`: how light the blade is that the dot belongs to; `left`: how much of it is.
vec3 on_meadow(vec4 v, vec2 px, float stands, out float left) {
	ivec2 whole = textureSize(meadow_dots, 0);
	ivec2 at = ivec2(floor(by_look(px) * vec2(4.0, 2.0)));
	at = ((at % whole) + whole) % whole;
	left = (1.0 - v.a) * step(v.a, 0.85);    // what glows is 0.9 of itself (glow_mark.gdshader), and hides all
	return as_linear(as_srgb(v.rgb) + texelFetch(meadow_dots, at, 0).rgb * stands * left);
}

void fragment() {
	vec2 px = crisp(UV);
	vec3 c = cave > 0.5 ? texelFetch(rock, ROCK_AT + ivec2(floor(UV - 16.0 * floor(UV / 16.0))), 0).rgb : textureLod(meadow, px / 512.0, 0.0).rgb;
	vec2 in_map = step(vec2(0.0), UV) * step(UV, map_size);
	vec2 q = (px - flat_at) / flat_size;
	vec2 in_view = step(vec2(0.0), q) * step(q, vec2(1.0));
	vec4 v = signs_fine ? finer(flat_view, UV - flat_at, ivec4(ivec2(0), textureSize(flat_view, 0))) : textureLod(flat_view, q, 0.0);    // as town/laid.gdshader: a pool's rim, a field's
	float drawn = in_view.x * in_view.y * in_map.x * in_map.y;
	float ash = ash_left(v);
	bool cut = false;
	bool made = false;    // a floor's moss is the walls' (Walls3D), not the meadow's green, and no soil is green
	vec4 blade = ash > 0.0 ? ash_blade(flat_view, flat_at, UV, 2.2, cut) : vec4(0.0);
	float stands = 1.0;
	if (cut) {
		ash = 0.0;
		v = vec4(0.0);
		stands = ash_blade_light(UV);
	} else if (blade.a > 0.0) {
		ash = 0.0;
		v = blade;
	} else if (ash > 0.0) {
		made = paved_at(UV) > 0 || tilled_at(UV) > 0;
		v = vec4(as_linear(ash_under(as_srgb(v.rgb), ash, UV)), 1.0);
	}
	float grass = 0.0;
	c = meadow_fine ? on_meadow(v * drawn, UV, stands, grass) : mix(c, v.rgb, drawn * step(0.5, v.a));
	c = made ? c : leafy(c);
	float dark = 0.0;
	vec4 s = sign_at(UV, dark) * drawn;
	c *= 1.0 - dark * drawn;
	vec2 cell = floor(UV);
	if (wet > 0.0 && cave < 0.5) {
		c *= 1.0 - 0.3 * wet;
		if (look_dots < 1.5) {
			c = rained(c, cell);
		} else if (!made && (ash > 0.0 || blade.a > 0.0 || v.a * drawn < 0.5)) {    // none stands on a laid floor or a field, nor over what hurts
			vec4 water = puddle(UV, rain, moon);
			c = c * water.a + water.rgb * (1.0 - dark * drawn);
			grass *= step(0.5, water.a);
		}
	}
	ALBEDO = c * mix(vec3(1.0), MOONLIT * mix(vec3(1.0), CLOUDED, overcast), moon * grass) * (1.0 - s.a) * under_clouds(cell);
	vec3 lit = zone_dots(cell + 0.5, cell);
	lit += shine * drawn * (1.0 - smoothstep(0.01, 0.04, abs(v.a - 0.9)));    // glow_mark.gdshader's
	if (veins > 0.0) {
		lit += vein_light(ash > 0.0 ? floor(UV * 4.0) * 0.25 : cell, TIME) * vein_of(v.rgb) * veins * drawn / max(dot(c, vec3(0.4)), 0.05);
	}
	EMISSION = c * lit * (1.0 - s.a) + s.rgb;
}
