shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "rose.gdshaderinc"
// Skill show: the window's light on the ground, in the ground's own px. It runs down from the window's foot toward the viewer.
instance uniform vec3 mid;
instance uniform float reach = 4.5;
instance uniform float fall = 0.0;    // 0..1
instance uniform float there = 1.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 px = floor(vec2(at.x, at.z * 0.62) * 16.0) + 0.5;
	vec2 p = (vec2(px.x / 16.0, px.y / 16.0 / 0.62) - mid.xz) / reach;
	float r = length(p);
	vec4 g = rose_glass(p, 9.0);
	float a = g.a * step(r, 0.99) + 0.25 * step(abs(r - 0.98), 0.012);
	a *= step(p.y * 0.5 + 0.5, fall) * (0.72 + 0.16 * sin(TIME * 4.0 + p.x * 5.0));
	vec3 c = g.a > 0.5 ? g.rgb : vec3(1.4, 1.0, 0.4);
	c += vec3(1.4, 1.1, 0.6) * step(fall - 0.05, p.y * 0.5 + 0.5) * step(fall, 0.99) * step(r, 0.99);
	ALBEDO = c * a * 0.62;
	ALPHA = there * step(r, 1.0);
}
