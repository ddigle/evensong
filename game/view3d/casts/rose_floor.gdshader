shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://view3d/casts/ceiling.gdshaderinc"
#include "res://view3d/zone.gdshaderinc"
#include "rose.gdshaderinc"
#include "res://view3d/by_look.gdshaderinc"
// CastScenes: the window's light on the ground, in the ground's own px and as wide as the rules' circle. It runs down from the window's foot.
instance uniform vec3 mid;
instance uniform float reach = 2.5;    // units (16 px)
instance uniform float fall = 0.0;    // 0..1
instance uniform float there = 1.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 px = (floor(flat_px(at) * look_dots) + 0.5) / look_dots;
	vec2 p = (px - flat_px(mid)) / 16.0 / reach;
	float r = length(p);
	vec4 g = rose_glass(p, 9.0);
	float a = g.a * step(r, 0.99) + 0.25 * step(abs(r - 0.98), 0.02);
	a *= step(p.y * 0.5 + 0.5, fall) * (0.72 + 0.16 * sin(TIME * 4.0 + p.x * 5.0));
	vec3 c = g.a > 0.5 ? g.rgb : vec3(1.4, 1.0, 0.4);
	c += vec3(1.4, 1.1, 0.6) * step(fall - 0.05, p.y * 0.5 + 0.5) * step(fall, 0.99) * step(r, 0.99);
	ALBEDO = held(c * a * 0.62 * there * step(r, 1.0));
	ALPHA = gives_way(ALBEDO);
}
