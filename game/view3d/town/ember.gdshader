shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
#include "cam.gdshaderinc"
// Sparks over the coals: COLOR.r = which one 0..1, COLOR.g = second number; they rise, drift and go out. One dot each.
uniform float much = 1.0;
uniform float up = 1.0;
varying flat float life;
void vertex() {
	float age = fract(town_clock * (0.30 + 0.25 * COLOR.g) + COLOR.r * 7.31);
	vec3 c = vec3((COLOR.r - 0.5) * 0.75 + sin(age * 5.0 + COLOR.g * 20.0) * 0.12, age * (0.7 + 0.7 * COLOR.g), (COLOR.g - 0.5) * 0.35);
	life = 1.0 - age;
	vec3 w = (MODEL_MATRIX * vec4(c, 1.0)).xyz;
	w += INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() { ALBEDO = vec3(4.0, 1.2, 0.18) * much * step(0.15, life) * mix(0.35, 1.0, life); }
