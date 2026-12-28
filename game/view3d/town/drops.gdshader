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
varying float spark;
void vertex() {
	vec4 o = INSTANCE_CUSTOM; float life = 0.55 + 0.4 * o.x, w = town_clock / life + o.y * 9.0, s = fract(w) * life, k = floor(w);
	spark = step(0.90, o.w) * step(0.55, 1.0 - day) * step(-0.25, sin(town_clock * (0.7 + o.x) + o.y * 40.0)); if (spark > 0.5) { s = 0.18 * life; k = 3.0; }
	float show = spark > 0.5 ? 2.4 : step(hash(vec2(k, o.z * 91.0)), 0.55);
	vec3 at = vec3((hash(vec2(k, o.w * 57.0)) - 0.5) * 0.5 + (o.z - 0.5) * 0.35 * s, (0.55 + 0.5 * o.w) * s * 1.35 - 1.25 * s * s, 0.12 * s);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), MODEL_MATRIX[3]);
	VERTEX = VERTEX * length(MODEL_MATRIX[0].xyz) * show + at;
}
void fragment() { ALBEDO = hex(0xf4faf0); ALBEDO = daywhite(ALBEDO, day); EMISSION = moonlit(ALBEDO) * cool * 1.15; ALBEDO *= 1.0 - 0.92 * cool; lift = lifted(ALBEDO, day); ALBEDO *= lift * mix(shade * vec3(0.80, 1.12, 1.0), vec3(1.0), day); if (spark > 0.5) { EMISSION = vec3(1.0, 0.50, 0.14) * 1.9; if (abs(UV.x - 0.5) > 0.2 && abs(UV.y - 0.5) > 0.2) { discard; } } NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	{ float y_ = 1.0; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
// foam in the air: no shadow of a stone lies on it
void light() {
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (d + 1.0) * 0.25 * smoothstep(-0.10, 0.05, d) * mix(ATTENUATION, 1.0, 0.85 * day) * LIGHT_COLOR / PI / lift;
}
