shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform sampler2D map : filter_nearest, repeat_disable;
uniform vec3 dark = vec3(0.17, 0.18, 0.33);
uniform float much = 1.0;
void fragment() {
	ALBEDO = mix(vec3(1.0), dark, textureLod(map, UV, 0.0).r * much);
}
