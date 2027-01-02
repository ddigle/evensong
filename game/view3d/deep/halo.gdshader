shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://view3d/by_look.gdshaderinc"
// Soft air round every flame (DeepAir). UV2 = size, phase; COLOR = tint, its strength in a.
uniform float much = 1.0;
// IMPL: in the turned look a wall comes nearer across the picture, a unit for a unit and a third: flat, the light went into the wall its torch hangs on and ended in a
// straight line on the stones. So it is a cone (DeepBag.disc), by as much nearer farther out, and looks as it did. Reading the depth would cost the dungeons a copy of it.
const float STEEP = 1.3;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w += normalize(CAMERA_POSITION_WORLD - w) * 0.12;
	w += (INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) + INV_VIEW_MATRIX[1].xyz * (0.5 - UV.y)) * UV2.x;
	vec4 v_ = VIEW_MATRIX * vec4(w, 1.0);
	POSITION = PROJECTION_MATRIX * v_;
	if (look_dots > 1.5) {
		v_.z += STEEP * UV2.x * length(UV - 0.5);
		POSITION.z = (PROJECTION_MATRIX[2][2] * v_.z + PROJECTION_MATRIX[3][2]) / -v_.z * POSITION.w;
	}
	COLOR.a *= 1.0 + 0.10 * sin(TIME * 6.0 + UV2.y * 40.0) * sin(TIME * 2.3 + UV2.y * 17.0);
}
void fragment() {
	float f = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	ALBEDO = COLOR.rgb * COLOR.a * much * (0.5 * f * f + 0.9 * f * f * f * f * f);
}
