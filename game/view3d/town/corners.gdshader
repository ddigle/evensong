shader_type canvas_item;
render_mode blend_mul;
// The river village's picture grows darker toward its corners, and by day at its lower edge.
uniform vec3 corner = vec3(0.6, 1.0, 0.68);    // from how far out (1: the corner) to where, and how much
uniform float foot = 0.0;

void fragment() {
	float r = length((SCREEN_UV - 0.5) * 2.0) / 1.41421;
	COLOR = vec4(vec3(pow(1.0 - corner.z * smoothstep(corner.x, corner.y, r), 1.0 / 2.2) * (1.0 - foot * smoothstep(0.88, 1.0, SCREEN_UV.y))), 1.0);
}
