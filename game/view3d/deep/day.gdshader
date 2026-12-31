shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The day at the top of a wide dungeon's stairs.
#include "res://view3d/deep/gate.gdshaderinc"
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (arch_open(at, CAMERA_POSITION_WORLD)) { discard; }
	vec2 d = floor(UV * vec2(64.0, 48.0));
	float r = fract(sin(dot(d, vec2(12.9898, 78.233))) * 43758.5453);
	float f = 1.15 - length((d - vec2(31.5, 44.0)) / vec2(36.0, 46.0)) + (r - 0.5) * 0.10;
	f = floor(clamp(f, 0.0, 1.0) * 12.0 + 0.5) / 12.0;
	ALBEDO = mix(mix(vec3(0.10, 0.035, 0.015), vec3(0.75, 0.36, 0.11), smoothstep(0.0, 0.5, f)), vec3(1.25, 1.02, 0.66), smoothstep(0.35, 0.95, f));
}
