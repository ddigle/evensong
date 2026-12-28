shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Casts3D, the herd of spirits: one of the game's pictures as a spirit of light.
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
instance uniform vec4 cell;
instance uniform vec3 hue = vec3(0.6, 1.0, 0.8);
instance uniform float there = 1.0;
instance uniform float flip = 0.0;    // 1: mirrored (the sheet looks east)
const float bay[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

void fragment() {
	vec2 px = floor(clamp(vec2(flip > 0.5 ? 1.0 - UV.x : UV.x, UV.y) * cell.zw, vec2(0.0), cell.zw - 0.01));
	vec2 one = vec2(textureSize(sheet, 0));
	vec4 c = textureLod(sheet, (px + cell.xy + 0.5) / one, 0.0);
	if (c.a < 0.5) {
		discard;
	}
	float up = 1.0 - px.y / cell.w;
	ivec2 b = ivec2(px) % 4;
	if ((bay[b.y * 4 + b.x] + 0.5) / 16.0 > there * (0.35 + up * 1.5)) {
		discard;
	}
	float l = dot(c.rgb, vec3(0.3, 0.6, 0.1));
	float rim = step(textureLod(sheet, (px + cell.xy + vec2(0.5, -0.5)) / one, 0.0).a, 0.5);
	ALBEDO = hue * (0.1 + 1.05 * l * l) * vec3(0.75, 1.0, 1.0) + hue * rim * 1.5 + vec3(0.2) * step(0.72, l);
}
