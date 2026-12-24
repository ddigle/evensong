shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
// The painted floor over the meadow that runs on for ever; UV is in village px.
uniform sampler2D village : source_color, filter_linear, repeat_disable;
uniform sampler2D meadow : source_color, filter_linear, repeat_enable;
uniform vec2 size;
uniform vec2 map_at;

vec2 crisp(vec2 px) {
	vec2 seam = floor(px + 0.5);
	return seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
}

void fragment() {
	vec2 px = crisp(UV);
	vec3 c = textureLod(meadow, (px + map_at) / 512.0, 0.0).rgb;
	vec4 v = textureLod(village, px / size, 0.0);
	vec2 inside = step(vec2(0.0), UV) * step(UV, size);
	ALBEDO = mix(c, v.rgb, step(0.5, v.a) * inside.x * inside.y);
}
