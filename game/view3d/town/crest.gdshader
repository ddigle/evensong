shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

#include "river.gdshaderinc"
#include "moon.gdshaderinc"
uniform vec3 shade = vec3(1.0);
uniform float day = 1.0;
uniform float night = 0.0;
varying float row;
varying float high;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; row = UV2.x; high = UV2.y; }
void fragment() {
	vec2 p = vec2(floor(UV.x), floor(UV.y)) + 0.5;
	float t = town_clock;
	float a = nz(vec2(p.x * 1.15 + row * 83.0, t * (9.0 + row * 2.0))).r, c = nz(vec2(p.x * 2.7 + row * 57.0, 150.0 + t * 12.0)).g, b = nz(vec2(p.x * 4.5 + row * 41.0, 70.0 + t * 17.0)).b;
	float top = high * (0.16 + 1.05 * a * a) + 5.0 * (c - 0.5) + 1.6 * (b - 0.5);    // big heads, smaller ones on them, single dots on top
	if (p.y > top) { discard; }
	ALBEDO = foam_tone(foam_at(vec2(wp.x, wp.z) * DOT - vec2(0.0, UV.y * 1.2), t) - 0.16 * (1.0 - day) - 0.03 * day - 0.02 + 0.14 * smoothstep(4.0, 0.0, top - UV.y) - 0.10 * smoothstep(4.0, 9.0, top - UV.y));
	ALBEDO = daywhite(ALBEDO, day); float own_ = cool * whiteness(ALBEDO); vec3 moon_ = moonlit(ALBEDO) * own_; ALBEDO *= 1.0 - 0.92 * own_; lift = lifted(ALBEDO, day); ALBEDO *= lift * mix(shade * vec3(0.80, 1.12, 1.0), vec3(1.0), day);
	ALBEDO *= mix(vec3(1.0), vec3(1.0, 0.95, 0.90), night); EMISSION = moon_;
	{ float pt = hash(p + vec2(row * 19.0, floor(t * 5.0 + hash(p) * 5.0))); if (pt > 0.985 && p.y > 1.0) { EMISSION = mix(vec3(0.55, 0.66, 0.90), vec3(0.75, 0.80, 0.84), day) * max(1.0 - day, 0.0) * 1.1; } }
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	{ float y_ = 1.0; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (max(d, -1.0) + 1.0) / 4.0 * smoothstep(0.0, 0.2, d) * mix(ATTENUATION, 1.0, day) * LIGHT_COLOR / PI / lift * (LIGHT_IS_DIRECTIONAL ? mix(vec3(0.16, 0.30, 0.50), vec3(1.0), max(day, night)) : vec3(1.0));
}
