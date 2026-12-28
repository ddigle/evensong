shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
// Soft air round every flame (DeepAir). UV2 = size, phase; COLOR = tint, its strength in a.
uniform float much = 1.0;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w += normalize(CAMERA_POSITION_WORLD - w) * 0.12;
	w += (INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) + INV_VIEW_MATRIX[1].xyz * (0.5 - UV.y)) * UV2.x;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	COLOR.a *= 1.0 + 0.10 * sin(TIME * 6.0 + UV2.y * 40.0) * sin(TIME * 2.3 + UV2.y * 17.0);
}
void fragment() {
	float f = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	ALBEDO = COLOR.rgb * COLOR.a * much * (0.5 * f * f + 0.9 * f * f * f * f * f);
}
