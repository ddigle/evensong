shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 tint = vec3(1.0, 0.33, 0.035);    // linear
uniform float much = 0.3;
void vertex() {
	vec3 b = VERTEX;
	vec3 w = (MODEL_MATRIX * vec4(b, 1.0)).xyz;
	w += normalize(CAMERA_POSITION_WORLD - w) * 0.16;
	w += INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) * UV2.x + INV_VIEW_MATRIX[1].xyz * (0.5 - UV.y) * UV2.x;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float f = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	ALBEDO = tint * much * (0.55 * f * f + 1.3 * pow(f, 6.0));
}
