shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled;
#include "cam.gdshaderinc"
#include "res://view3d/gale.gdshaderinc"
#include "told.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

// Small grass between the outer stones: chunky dots, the foot stands still.
uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform vec3 leaf_sun = vec3(1.0);
varying flat vec4 q;
void vertex() {
	q = INSTANCE_CUSTOM;
	vec3 o = MODEL_MATRIX[3].xyz;
	float up = VERTEX.y;
	VERTEX.x += up * up * 0.22 * (sin(town_clock * 1.9 - o.x * 0.9 + q.y * 2.0) + 2.0 * windy() * bent(o.xz, TIME));
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec4 c = texture(atlas, vec2((UV.x + floor(q.x + 0.5)) / 6.0, UV.y));
	ALBEDO = c.rgb * q.z;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	if (!IN_SHADOW_PASS && c.a >= 0.5 && before_warning((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD)) {
		discard;
	}
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float d = LIGHT_IS_DIRECTIONAL ? (dot(NORMAL, LIGHT) + 1.0) * 0.25 : 0.3;
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? leaf_sun : vec3(1.0)) / PI;
}
