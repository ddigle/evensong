shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "cam.gdshaderinc"
uniform vec3 tint = vec3(1.0, 0.36, 0.05);
uniform float much = 0.2;
uniform float up = 1.0;
uniform float phase = 0.0;
uniform vec2 gone = vec2(0.0);
#include "veil.gdshaderinc"    // a building the player stands behind is not drawn: nor are its flames and halos
varying flat float left_;
void vertex() {
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 veil_q = house_veil(MODEL_MATRIX, vec3(0.0)); veil_k = house_gone(c, CAMERA_POSITION_WORLD, veil_q.x, veil_q.y);
	left_ = veil_k > 0.5 ? 0.0 : gone.x < 0.0 ? 1.0 - gate_gone(FEET, gone.x > -1.5) : gone.y > 0.0 ? 1.0 - PLAY_BLUR * smoothstep(gone.x, gone.y, dot(LOOK_FROM, c - FEET)) : 1.0;
	c += normalize(CAMERA_POSITION_WORLD - c) * 0.16;
	vec3 w = c + INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float f = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	float beat = 1.0 + 0.045 * sin(town_clock * 5.1 + phase) + 0.03 * sin(town_clock * 9.7 + phase * 2.0);
	ALBEDO = tint * much * beat * left_ * (0.60 * f * f + 0.55 * pow(f, 5.0));
}
