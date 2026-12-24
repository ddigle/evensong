shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
// A pixel figure standing upright, lit as one: its normal looks up and at the camera.
uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
instance uniform vec4 cell;    // x, y, w, h in px of the sheet
instance uniform float flash;

void vertex() {
	NORMAL = normalize(vec3(0.0, 0.75, 0.66));
}

void fragment() {
	vec2 size = vec2(textureSize(sheet, 0));
	vec2 px = clamp(UV * cell.zw, vec2(0.01), cell.zw - 0.01) + cell.xy;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	px = clamp(px, cell.xy + 0.5, cell.xy + cell.zw - 0.5);
	vec4 c = textureLod(sheet, px / size, 0.0);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = mix(c.rgb, vec3(1.0, 0.95, 0.85), flash);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
