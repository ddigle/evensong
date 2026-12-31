shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Takes3D's things through a camera whose picture is of whole dots (MapCam.dotted): each dot of the icon is one of the picture's, wherever it flies.
uniform sampler2D icon : source_color, filter_nearest, repeat_disable;
varying flat vec2 middle;

void vertex() {
	vec4 m = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle = floor((m.xy / m.w * 0.5 + 0.5) * VIEWPORT_SIZE);
	vec2 wide = vec2(textureSize(icon, 0));
	POSITION = vec4((middle + (UV - 0.5) * wide) / VIEWPORT_SIZE * 2.0 - 1.0, m.z / m.w, 1.0);
}

void fragment() {
	vec4 c = texelFetch(icon, ivec2(floor(FRAGCOORD.xy) - middle) + textureSize(icon, 0) / 2, 0);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb * pow(COLOR.rgb, vec3(2.2));    // the sprite's own colour, as its own material reads it
}
