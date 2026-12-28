shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Dark teeth of rock at the near edge of a wide dungeon's floors (DeepTeeth).
uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
varying flat float ph;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ph = UV2.x > 0.0 ? 1.0 + UV2.x * (0.6 * sin(TIME * 5.1 + COLOR.a * 40.0) + 0.4 * sin(TIME * 11.3 + COLOR.a * 90.0)) : 1.0;
	vec4 here = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	vec4 near = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w + normalize(CAMERA_POSITION_WORLD - w) * UV2.y, 1.0);
	here.z = near.z / near.w * here.w;
	POSITION = here;
}
void fragment() {
	vec2 size = vec2(textureSize(sheet, 0));
	vec2 px = UV * size;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	vec4 c = textureLod(sheet, px / size, 0.0);
	ALBEDO = c.rgb * COLOR.rgb * ph;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
