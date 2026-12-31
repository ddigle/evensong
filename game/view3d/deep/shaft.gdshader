shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// The light that falls down a wide dungeon's stairs.
#include "res://view3d/deep/gate.gdshaderinc"
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (arch_open(at, CAMERA_POSITION_WORLD)) { discard; }
	float side = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float rays = 0.72 + 0.28 * sin(UV.x * 23.0 + 1.3) * sin(UV.x * 9.0 + TIME * 0.13);
	float f = side * rays * pow(1.0 - UV.y, 1.3) * smoothstep(0.0, 0.10, UV.y);
	ALBEDO = vec3(1.0, 0.66, 0.30) * 0.17 * f;
}
