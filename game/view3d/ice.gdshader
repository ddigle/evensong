shader_type spatial;
render_mode specular_schlick_ggx, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
// A frozen tile of the water (Ice3D), in whole px of the game: where DustView's plate lies, pale floes with cracks between, broken off where the water goes on.
// PROVISIONAL (by eye): the colours, the floes' size.
uniform sampler2D plate : filter_nearest;
uniform vec4 open = vec4(0.0);  // 1: water beyond that side (north, east, south, west)
varying vec3 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (texture(plate, UV).a < 0.5) {
		discard;
	}
	vec2 px = floor(flat_px(at));
	vec2 of = mod(px, 16.0);
	vec4 edge = vec4(of.y, 15.0 - of.x, 15.0 - of.y, of.x) - floor(vec4(hash(vec2(floor(px.x / 2.0), 1.0)), hash(vec2(2.0, floor(px.y / 2.0))), hash(vec2(floor(px.x / 2.0), 3.0)), hash(vec2(4.0, floor(px.y / 2.0)))) * 3.0);
	edge = mix(vec4(99.0), edge, open);
	float rim = min(min(edge.x, edge.y), min(edge.z, edge.w));
	if (rim < 0.0) {
		discard;
	}
	vec2 p = px / vec2(19.0, 12.0);
	float one = 9.0;
	float two = 9.0;
	vec2 whose = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = floor(p) + vec2(float(i), float(j));
			float d = distance(p, c + 0.15 + 0.7 * vec2(hash(c), hash(c + 71.0)));
			if (d < one) {
				two = one;
				one = d;
				whose = c;
			} else {
				two = min(two, d);
			}
		}
	}
	vec3 c = mix(vec3(0.24, 0.39, 0.45), vec3(0.36, 0.51, 0.55), floor(hash(whose + 7.0) * 3.0) / 2.0);
	c *= 1.0 - 0.1 * step(0.86, hash(px + 13.0));
	c = mix(c, vec3(0.6, 0.72, 0.74), max(step(two - one, 0.055), step(rim, 0.5)));
	ALBEDO = c * under_clouds(flat_px(at));
	EMISSION = c * zone_dots(px + 0.5, px);
	ROUGHNESS = 0.3;
	SPECULAR = 0.6;
}
