shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
#include "air.gdshaderinc"
uniform vec3 beam_warm = vec3(1.0, 0.70, 0.30);
void vertex() {
	#include "air_vertex.gdshaderinc"
	at_ = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = here > 0.002 && kind < 0.15 ? PROJECTION_MATRIX * vec4(at_, 1.0) : vec4(3.0, 3.0, 3.0, 1.0);
}
void fragment() {
	if (kind > 0.05) { vec3 w_ = there(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX); ALBEDO = vec3(1.0) + mix(beam_warm, vec3(1.0, 0.72, 0.62), wet21(w_)) * beam_gain * here * hit21(UV, w_) * open_(SCREEN_UV, INV_PROJECTION_MATRIX, at_.z, -0.1, 0.9); }
	else ALBEDO = vec3(1.0) + vec3(1.0, 0.82, 0.55) * gain * here * beam(UV) * open_(SCREEN_UV, INV_PROJECTION_MATRIX, at_.z, -0.1, 0.9);
}
