shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec3 tint = vec3(1.0, 0.27, 0.05);    // linear
uniform float much = 0.0;
uniform float grass = 0.36;
varying vec2 at;
void vertex() {
	at = VERTEX.xz * 32.0;
}
void fragment() {
	vec2 cell = floor(at);
	float wob = 0.05 * sin(cell.x * 1.9 + cell.y * 0.7) + 0.04 * sin(cell.y * 2.7 - cell.x * 1.1);
	float side = 1.0 - smoothstep(0.55, 1.0, abs(UV.x * 2.0 - 1.0) + wob);
	float f = side * (1.0 - UV.y) * (1.0 - UV.y);
// tufts: upright strokes three dots long, some catch the light, some stay dark; a few turn the grass gold
	float col = fract(sin(cell.x * 12.9898) * 43758.5453);
	float h = fract(sin(dot(vec2(cell.x, floor((cell.y + col * 5.0) / 3.0)), vec2(127.1, 311.7))) * 43758.5453);
	h = UV.y + wob < grass ? h : 0.5;
	f *= h < 0.30 ? 0.45 : h > 0.80 ? 1.75 : 1.0;
	vec3 c = h > 0.80 ? tint * vec3(0.85, 2.0, 1.3) : tint;
	ALBEDO = c * much * floor(f * 6.0 + 0.5) / 6.0;
}
