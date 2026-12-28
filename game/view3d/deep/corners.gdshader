shader_type canvas_item;
render_mode blend_mul;
// A wide dungeon's picture grows darker toward its corners.
uniform vec4 corner = vec4(0.62, 1.05, 0.52, 1.2);    // from how far out (1: the corner) to where, how much, how suddenly

void fragment() {
	vec2 a = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float r = length((SCREEN_UV - 0.5) * a) / length(a * 0.5);
	COLOR = vec4(vec3(1.0 - pow(smoothstep(corner.x, corner.y, r), corner.w) * corner.z), 1.0);
}
