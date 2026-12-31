shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "cam.gdshaderinc"
uniform vec3 tint = vec3(1.0, 0.36, 0.05);
uniform float much = 0.2;
uniform float reach = 0.28;
varying flat float beat;
uniform vec2 gone = vec2(0.0);
#include "fade.gdshaderinc"    // a building the player stands behind is not drawn: nor are its flames and halos
varying flat float left_;
void vertex() {
	vec3 b = VERTEX;
	b.y += 0.09;
	float s = reach * UV2.x;
	beat = 0.88 + 0.08 * sin(town_clock * 5.3 + UV2.y * 40.0) + 0.05 * sin(town_clock * 11.0 + UV2.y * 90.0);
	vec3 w = (MODEL_MATRIX * vec4(b, 1.0)).xyz;
	veil_k = veil_behind(MODEL_MATRIX, VERTEX);
	left_ = veil_k > 0.5 ? 0.0 : gone.x < 0.0 ? 1.0 - gate_gone(FEET, gone.x > -1.5) : gone.y > 0.0 ? 1.0 - PLAY_BLUR * smoothstep(gone.x, gone.y, dot(LOOK_FROM, w - FEET)) : 1.0;
	w += normalize(CAMERA_POSITION_WORLD - w) * 0.12;
	w += INV_VIEW_MATRIX[0].xyz * (UV.x * 2.0 - 1.0) * s + INV_VIEW_MATRIX[1].xyz * (1.0 - UV.y * 2.0) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float f = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	ALBEDO = tint * much * beat * left_ * (0.5 * f * f + 0.9 * pow(f, 5.0));
}
