shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
// The floor: what the game draws lying on the ground (Flat3D's picture), the meadow where that does not reach. UV is in world px.
uniform sampler2D flat_view : source_color, filter_linear, repeat_disable;
uniform sampler2D meadow : source_color, filter_linear, repeat_enable;
uniform vec2 flat_at;     // world px of the picture's corner
uniform vec2 flat_size;
uniform vec2 map_size;

vec2 crisp(vec2 px) {
	vec2 seam = floor(px + 0.5);
	return seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
}

const float bayer[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

void fragment() {
	vec2 px = crisp(UV);
	vec3 c = textureLod(meadow, px / 512.0, 0.0).rgb;
	vec2 in_map = step(vec2(0.0), UV) * step(UV, map_size);
	vec2 q = (px - flat_at) / flat_size;
	vec2 in_view = step(vec2(0.0), q) * step(q, vec2(1.0));
	vec4 v = textureLod(flat_view, q, 0.0);
	c = mix(c, v.rgb, in_view.x * in_view.y * in_map.x * in_map.y * step(0.5, v.a));
	ALBEDO = c;
	vec2 cell = floor(UV);
	ivec2 b = ivec2(cell) % 4;
	vec2 lit_at = cell + 0.5;
	float d = distance(lit_at, zone.xy);
	float band = clamp((zone.z - d) / 16.0, 0.0, 1.0);   // Config.SAFE_EDGE_BAND_PX: the last px in, dithered
	EMISSION = c * zone_light(lit_at) * step((bayer[abs(b.y) * 4 + abs(b.x)] + 0.5) / 16.0, band);
}
