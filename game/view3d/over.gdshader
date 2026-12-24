shader_type spatial;
render_mode cull_disabled, unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// What the game draws over everything that stands (numbers, sparks): Flat3D's second picture, lying in the ground's plane, where it looks as drawn.
uniform sampler2D view : source_color, filter_nearest, repeat_disable;

void fragment() {
	vec4 c = textureLod(view, UV, 0.0);
	if (c.a < 0.02) {
		discard;
	}
	ALBEDO = c.rgb / c.a;
	ALPHA = c.a;
}
