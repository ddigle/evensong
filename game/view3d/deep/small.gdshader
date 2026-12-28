shader_type spatial;
render_mode specular_disabled;
// The footing under a wide dungeon's walls and what lies about (DeepFloor). UV2.x > 0 = worked stone.
uniform sampler2D stone : filter_nearest, repeat_enable;    // RG lean, B tone
uniform sampler2D dice : filter_nearest, repeat_enable;
uniform sampler2D more : filter_linear, repeat_disable;
uniform vec2 size = vec2(64.0, 48.0);
uniform vec3 ash0 : source_color;
uniform vec3 ash1 : source_color;
varying vec3 wp;
varying vec3 vn;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 c = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, step(COLOR.rgb, vec3(0.04045)));    // written as sRGB
	wn = normalize(vn);
	if (UV2.x > 0.5) {
		bool top = vn.y > 0.6;
		vec2 d = floor((top ? wp.xz : vec2(wp.x + wp.z, -wp.y)) * 32.0 + 0.01);
		vec4 s = texelFetch(stone, ivec2(mod(d + vec2(floor(UV2.y * 97.0), floor(UV2.y * 53.0)), 256.0)), 0);
		vec4 n = texelFetch(dice, ivec2(mod(floor(wp.xz * 32.0), 512.0)), 0);
		c *= mix(0.80, 1.18, s.b);
		vec2 g = (s.rg - 0.5) * 1.6;
		wn = normalize(top ? wn + vec3(g.x, 0.0, g.y) : wn + vec3(g.x, -g.y, 0.0));
		float a = textureLod(more, wp.xz / size, 0.0).g + (n.g - 0.5) * 0.5 - 0.02;
		if (top && a > 0.42) { c = mix(ash0, ash1, step(0.58, n.g * 0.6 + n.r * 0.4)); wn = normalize(vn + vec3(n.g - 0.5, 0.0, n.r - 0.5) * 0.25); }
	}
	ALBEDO = c;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vn);
}
#include "res://view3d/deep/fire.gdshaderinc"
void light() {
	DIFFUSE_LIGHT += max(dot(normalize(mat3(VIEW_MATRIX) * wn), LIGHT), 0.0) * (LIGHT_IS_DIRECTIONAL ? ATTENUATION * LIGHT_COLOR / PI : fire(LIGHT_COLOR, ATTENUATION));
}
