shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled;
#include "cam.gdshaderinc"
#include "res://view3d/gale.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

// Ripe wheat: upright cards of dots, one atlas of 6 clumps and 3 pictures of single stalks. INSTANCE_CUSTOM.x = which, y = tone, z = how far it leans, w = how dark its foot is. Waves of wind run over the field.
uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform vec3 own = vec3(0.1);
uniform vec3 gold = vec3(1.0);    // what the sun is multiplied by
uniform float late = 0.0;    // 1 in the low hours: violet shade between the stalks
varying flat vec3 what;
varying float wave;
void vertex() {
	what = INSTANCE_CUSTOM.xyw;
	vec3 at = MODEL_MATRIX[3].xyz;
	float up = VERTEX.y;
	float w = sin(town_clock * 1.35 - at.x * 0.85 - at.z * 0.5) + 0.35 * sin(town_clock * 3.1 - at.x * 2.1 + at.z);
	wave = w;    // the gloss that runs over it: no brighter for being bent
	w += 2.0 * windy() * bent(at.xz, TIME);
	VERTEX.x += w * 0.075 * up * up + INSTANCE_CUSTOM.z * up * up * 0.8;
	VERTEX.y -= abs(INSTANCE_CUSTOM.z) * 0.22 * up * up;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec2 p = floor(UV * vec2(22.0, 32.0));
	vec4 c = texelFetch(atlas, ivec2(int(what.x) * 24 + 1 + int(clamp(p.x, 0.0, 21.0)), 1 + int(clamp(p.y, 0.0, 31.0))), 0);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float h = 1.0 - UV.y;
	ALBEDO = c.rgb * what.y * (1.0 + 0.10 * floor(wave * 1.6 + 0.5) * smoothstep(0.5, 0.8, h)) * mix(0.72, 1.0, smoothstep(0.0, 0.5, h));
	ALBEDO *= mix(vec3(1.0), mix(vec3(0.40, 0.34, 1.15), vec3(1.0), smoothstep(0.34, 0.74, h)), late);
	ALBEDO *= mix(vec3(1.0), mix(vec3(0.20, 0.15, 0.15), vec3(1.0), smoothstep(0.42, 0.84, h)), what.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	EMISSION = ALBEDO * own * smoothstep(-0.2, 0.8, h);
	AO = mix(0.6, 1.0, smoothstep(0.0, 0.5, h));
	{ float y_ = 1.0; EMISSION += ALBEDO * AO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (d + 1.0) * 0.25 * smoothstep(-0.10, 0.05, d) * ATTENUATION * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? gold : vec3(1.0)) / PI;
}
