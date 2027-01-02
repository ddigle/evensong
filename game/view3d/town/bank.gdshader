shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled;
#include "cam.gdshaderinc"
#include "res://view3d/gale.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform vec3 amb = vec3(0.19, 0.45, 0.85);
uniform vec3 leaf = vec3(1.0);
uniform vec3 night_fill = vec3(0.0);
vec3 sky_fill(vec3 c) { float l = dot(c, vec3(0.3, 0.6, 0.1)); return l * mix(0.35, 1.35, smoothstep(0.02, 0.22, l)) * mix(normalize(c + 0.02) * 1.7, vec3(1.0), 0.6) * night_fill; }    // the tone of the leaf, most of its own colour gone; dark holes stay dark
uniform vec3 lamp_leaf = vec3(1.0);
varying flat vec4 own;
varying flat vec3 tint;
const vec3 HIGH = vec3(1.35, 1.65, 0.95);
void vertex() {
	own = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	VERTEX.y -= 0.5;
	vec3 at = MODEL_MATRIX[3].xyz;
	VERTEX.x += (sin(town_clock * 2.244 - at.x * 0.36 - at.z * 0.2 - own.w * 1.5) + 2.0 * windy() * bent(at.xz, TIME)) * 0.05 * (abs(VERTEX.y) + 0.1);
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec3 SHADE = mix(vec3(1.0), HIGH, smoothstep(0.45, 0.8, town_sun.y));
	vec2 p = vec2(own.z < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
	vec4 c = texelFetch(atlas, ivec2((own.xy + clamp(p, 0.0, 0.999)) * vec2(18.0, 18.0)), 0);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = c.rgb * tint * SHADE;
	EMISSION = sky_fill(c.rgb * tint) * 0.55;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	{ float y_ = 1.0; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	vec3 SHADE = mix(vec3(1.0), HIGH, smoothstep(0.45, 0.8, town_sun.y));
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += smoothstep(-0.10, 0.05, d) * ATTENUATION * ((d + 1.0) * 0.25 * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? leaf : lamp_leaf * vec3(0.66, 0.62, 0.9)) / PI / SHADE + (LIGHT_IS_DIRECTIONAL ? amb * (1.0 / SHADE - 1.0) : vec3(0.0)));
}
