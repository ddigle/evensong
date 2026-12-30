shader_type spatial;
render_mode specular_schlick_ggx, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
#include "ice.gdshaderinc"
// A frozen tile of the water (Ice3D), in whole px of the game: where DustView's plate lies, pale floes (ice.gdshaderinc).
// PROVISIONAL (by eye): the colours.
uniform sampler2D plate : filter_nearest;
uniform vec4 open = vec4(0.0);  // 1: water beyond that side (north, east, south, west)
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (texture(plate, UV).a < 0.5) {
		discard;
	}
	vec2 px = floor(flat_px(at));
	vec4 edge = ice_ends(px, open);
	float rim = min(min(edge.x, edge.y), min(edge.z, edge.w));
	if (rim < 0.0) {
		discard;
	}
	vec2 floe = ice_floe(px);
	vec3 c = mix(vec3(0.24, 0.39, 0.45), vec3(0.36, 0.51, 0.55), floor(floe.x * 3.0) / 2.0);
	c *= 1.0 - 0.1 * step(0.86, ice_hash(px + 13.0));
	c = mix(c, vec3(0.6, 0.72, 0.74), max(floe.y, step(rim, 0.5)));
	ALBEDO = c * under_clouds(flat_px(at));
	EMISSION = c * zone_dots(px + 0.5, px);
	ROUGHNESS = 0.3;
	SPECULAR = 0.6;
}
