shader_type spatial;
render_mode cull_disabled, unshaded, depth_test_inverted, depth_draw_never, shadows_disabled;
// The part of a figure that something hides, as a flat shape over it: drawn only where the picture so far is nearer than the figure.
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform vec4 tone : source_color = vec4(0.98, 0.86, 0.62, 0.55);
instance uniform vec4 cell;

void vertex() {
	// a little nearer in depth only, so that its own card and the grass at its feet do not count
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.45, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	vec4 c = textureLod(sheet, (clamp(UV * cell.zw, vec2(0.01), cell.zw - 0.01) + cell.xy) / vec2(textureSize(sheet, 0)), 0.0);
	ALBEDO = tone.rgb;
	ALPHA = tone.a * step(0.5, c.a);
}
