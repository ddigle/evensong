shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
#include "zone.gdshaderinc"
#include "signed.gdshaderinc"
// Flat3D's signs (warnings, targets, rings) once more over what covers the ground: the pond's water, its ice, the jetty's planks. As ground.gdshader has them.
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dark = 0.0;
	vec4 s = sign_at(flat_px(at), dark);
	float a = s.a + (1.0 - s.a) * dark;
	if (a < 0.004) {
		discard;
	}
	ALBEDO = s.rgb / a;
	ALPHA = a;
}
