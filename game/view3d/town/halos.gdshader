shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://view3d/by_look.gdshaderinc"
uniform vec3 tint = vec3(1.0, 0.33, 0.035);    // linear
uniform float much = 0.3;
uniform vec4 lamps[9];    // Town3D.show_lamps: where a village lamp stands (x, y, z) and how much less than its own it burns (0: as ever, 1: out)
void vertex() {
	vec3 b = VERTEX;
	vec3 w = (MODEL_MATRIX * vec4(b, 1.0)).xyz;
	float wide = UV2.x;
	for (int i = 0; i < 9; i++) {
		if (lamps[i].w != 0.0 && distance(b.xz, lamps[i].xz) < 0.25) { wide *= max(1.0 - lamps[i].w, 0.0); }
	}
	w += normalize(CAMERA_POSITION_WORLD - w) * (look_dots > 1.5 ? -0.04 : 0.16);    // in the turned look behind the lamp, whose frame and post stand dark before it
	w += INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) * wide + INV_VIEW_MATRIX[1].xyz * (0.5 - UV.y) * wide;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float f = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	ALBEDO = tint * much * (0.55 * f * f + 1.3 * pow(f, 6.0));
}
