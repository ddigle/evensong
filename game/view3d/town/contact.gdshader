shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec3 dark = vec3(0.16, 0.18, 0.34);
varying vec2 at;
void vertex() {
	at = VERTEX.xz * 32.0;
}
void fragment() {
	vec2 cell = 0.5 + floor(at);
	float wob = 0.09 * sin(cell.x * 0.43 + cell.y * 0.21) + 0.06 * sin(cell.y * 0.71 - cell.x * 0.27);
	float r = length(UV * 2.0 - 1.0) + wob;
	float f = floor(clamp(1.25 - 1.25 * r, 0.0, 1.0) * 4.0 + 0.5) / 4.0;
	ALBEDO = mix(vec3(1.0), dark, f * COLOR.a);
}
