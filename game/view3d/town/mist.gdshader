shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, depth_draw_never;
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
varying vec4 own;
varying float a;
void vertex() {
	own = INSTANCE_CUSTOM;
	float s = fract(town_clock * (0.10 + 0.06 * own.x) + own.y);
	VERTEX.y += (s - 0.4) * 0.35; VERTEX.x += (own.z - 0.5) * 0.3 * s;
	a = smoothstep(0.0, 0.25, s) * smoothstep(1.0, 0.5, s) * (0.6 + 0.5 * own.w);
}
void fragment() {
	vec2 u = UV - 0.5; float n = nz(UV * 34.0 + own.xy * 200.0 + vec2(0.0, town_clock * 5.0)).r;
	ALBEDO = mix(hex(0xb9d2f2), hex(0xe2f2f4), day);
	ALPHA = a * mix(0.30, 0.31, day) * smoothstep(0.40, 0.0, length(u * vec2(1.0, 1.15)) + (n - 0.5) * 0.42);
	ALBEDO = daywhite(ALBEDO, day); EMISSION = moonlit(ALBEDO) * cool * 0.62; ALBEDO *= 1.0 - 0.92 * cool; lift = lifted(ALBEDO, day); ALBEDO *= lift * mix(shade * vec3(0.80, 1.12, 1.0), vec3(1.0), day);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	{ float y_ = 1.0; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
// foam in the air: no shadow of a stone lies on it
void light() {
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (d + 1.0) * 0.25 * smoothstep(-0.10, 0.05, d) * mix(ATTENUATION, 1.0, day) * LIGHT_COLOR / PI / lift;
}
