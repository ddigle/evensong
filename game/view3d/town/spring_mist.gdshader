shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled, shadows_disabled, depth_draw_never;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

#include "spring_water.gdshaderinc"
// Spray cloud over the foot of the fall: soft cards. COLOR.r = how thick, COLOR.g = number
void fragment() {
	vec2 q = UV * vec2(3.0, 2.0) + vec2(COLOR.g * 31.0, -town_clock * 0.5);
	float n = 0.6 * vn(q * 1.3) + 0.4 * vn(q * 3.1 + vec2(0.0, -town_clock * 0.4));
	ALBEDO = mix(vec3(0.55, 0.62, 0.72), vec3(0.66, 0.70, 0.72), day) * mix(vec3(1.0), vec3(0.30, 0.40, 0.14), night);
	ALPHA = COLOR.r * 0.62 * smoothstep(1.0, 0.1, length(UV)) * smoothstep(0.22, 0.72, n);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.3, 0.0)).xyz);
	lift = 1.0;
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() { DIFFUSE_LIGHT += (dot(NORMAL, LIGHT) + 1.0) * 0.28 * mix(ATTENUATION, 1.0, 0.7) * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? mix(vec3(0.35, 0.6, 1.4), vec3(1.0), max(day, night)) : vec3(0.7)) / PI; }
