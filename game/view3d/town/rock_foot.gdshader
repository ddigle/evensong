shader_type spatial;
render_mode blend_mul, unshaded, shadows_disabled, fog_disabled, depth_draw_never, cull_disabled;
// Contact shade of a stone on the lawn: an oval in three steps of figure dots. COLOR.rg * 2 = half its size in units, .b = how dark
varying flat vec3 k;
void vertex() { k = COLOR.rgb; }
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
void fragment() {
	vec2 half_ = k.rg * 2.0;
	vec2 p = (floor(UV * half_ * 64.0) + 0.5) / (half_ * 64.0) * 2.0 - 1.0;
	float d = 1.0 - length(p) + 0.10 * (h1(floor(UV * half_ * 32.0)) - 0.5);
	float s = floor(clamp(d * 1.5, 0.0, 1.0) * 4.0 + 0.5) / 4.0;
	ALBEDO = mix(vec3(1.0), vec3(0.42, 0.56, 0.66), s * k.b);
}
