// The upper picture as it is drawn (over.gdshader, over_far.gdshader, over_near.gdshader).
uniform sampler2D view : source_color, filter_nearest, repeat_disable;

void fragment() {
	vec4 c = textureLod(view, UV, 0.0);
	if (c.a < 0.02) {
		discard;
	}
	ALBEDO = c.rgb / c.a;
	ALPHA = c.a;
}
