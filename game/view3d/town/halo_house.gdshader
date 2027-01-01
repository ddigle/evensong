shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 tint = vec3(1.0, 0.33, 0.035);    // linear
uniform float much = 0.3;
uniform float heart = 1.3;
uniform float up = 1.0;
#define HOUSE_BESIDE (look_dots > 1.5 ? 0.30 : 0.10)    // a lamp hangs so far before its wall: its light was left in the air where the house had gone
#include "veil.gdshaderinc"
void vertex() {
	vec2 veil_q = house_veil(MODEL_MATRIX, vec3(0.0)); veil_k = house_gone(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD, veil_q.x, veil_q.y);
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	c += normalize(CAMERA_POSITION_WORLD - c) * 0.16;
	vec3 w = c + INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float f = max(0.0, 1.0 - r);
	ALBEDO = tint * much * (0.55 * f * f + heart * pow(f, 6.0)) * (1.0 - veil_k);
}
