shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// The see-through px of a card (a halo, a fading bag): over the solid ones, without light.
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
instance uniform vec4 cell;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.55, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	vec4 c = textureLod(sheet, (clamp(UV * cell.zw, vec2(0.01), cell.zw - 0.01) + cell.xy) / vec2(textureSize(sheet, 0)), 0.0);
	if (c.a < 0.02 || c.a >= 0.5) {
		discard;
	}
	ALBEDO = c.rgb / c.a;
	ALPHA = c.a;
}
