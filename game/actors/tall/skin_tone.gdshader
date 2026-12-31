shader_type canvas_item;
// View only (TallParts): the skin of the body everybody is put together on, in the colour of the face that is on it. What is not skin (its linen, its lines)
// stays. By how far between its light and its shade a dot is, it is as far between the face's; darker than the shade, it is as much darker than that one's.
uniform vec3 light_was;
uniform vec3 shade_was;
uniform vec3 light;
uniform vec3 shade;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.r > 110.0 / 255.0 && c.r - c.g > 20.0 / 255.0 && c.r - c.b > 30.0 / 255.0) {
		vec3 one = vec3(1.0);
		float t = (dot(light_was, one) - dot(c.rgb, one)) / (dot(light_was, one) - dot(shade_was, one));
		c.rgb = clamp(t <= 1.0 ? mix(light, shade, t) : shade * c.rgb / shade_was, 0.0, 1.0);
	}
	COLOR = c * COLOR;
}
