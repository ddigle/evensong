shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// The dark along the foot of a wide dungeon's walls (DeepRock), in whole dots. UV.x = 0 at the wall, 1 at its end.
uniform vec4 tone : source_color = vec4(0.035, 0.022, 0.02, 0.72);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = floor(wp.xz * 32.0);
	float r = fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
	float f = 1.0 - UV.x + (r - 0.5) * 0.10;
	ALBEDO = tone.rgb;
	ALPHA = tone.a * clamp(floor(f * f * 6.0 + 0.5) / 6.0, 0.0, 1.0) * COLOR.a;
}
