shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// A spark on ore: a cross of whole dots. INSTANCE_CUSTOM = phase, light of the wall lamps there, rhythm.
global uniform vec3 hero;
varying flat float open;
varying flat vec3 tone;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float far = length(at.xz - hero.xz);
	float lit = clamp(INSTANCE_CUSTOM.y + 1.0 - smoothstep(3.0, 6.5, far), 0.0, 1.0);
	float t = fract(TIME / (2.6 + 2.4 * INSTANCE_CUSTOM.z) + INSTANCE_CUSTOM.x);
	open = t < 0.16 ? sin(t / 0.16 * PI) : 0.0;
	open *= step(0.12, lit) * (0.45 + 0.55 * lit);
	tone = COLOR.rgb * (0.35 + 0.65 * lit);
	if (open <= 0.0) { VERTEX = vec3(0.0); }
}
void fragment() {
	vec2 q = abs(floor(UV * 7.0) - 3.0);    // 7 x 7 dots
	float far = q.x + q.y;
	float arm = min(q.x, q.y);
	float size = floor(open * 3.4 + 0.5);
	float on = arm < 0.5 && far <= size ? 1.0 - 0.28 * far : (far <= 2.0 && size >= 3.0 ? 0.35 : 0.0);
	ALBEDO = tone * on;
}
