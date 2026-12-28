shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// The dark under a pair of feet in a wide dungeon (DeepFeet), in whole dots.
uniform vec4 tone : source_color = vec4(0.02, 0.010, 0.018, 0.95);
varying vec3 wp;
varying flat vec3 mid;
varying flat vec2 big;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; mid = MODEL_MATRIX[3].xyz; big = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz)) * 0.5; }
void fragment() {
	float r = length(((floor(wp.xz * 32.0) + 0.5) / 32.0 - mid.xz) / big);
	ALBEDO = tone.rgb;
	ALPHA = tone.a * (r < 0.58 ? 1.0 : r < 0.80 ? 0.62 : r < 1.0 ? 0.28 : 0.0);
}
