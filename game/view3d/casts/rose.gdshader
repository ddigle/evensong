shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "rose.gdshaderinc"
#include "res://view3d/by_look.gdshaderinc"
// CastScenes: the window itself, standing in the air: stone tracery and glass that burns. there: how much it covers what is behind it.
instance uniform float size = 9.0;    // units across
instance uniform float lit = 0.0;
instance uniform float drawn = 0.0;    // the tracery, from the hub outward
instance uniform float flare = 0.0;
instance uniform float gone = 0.0;
instance uniform float there = 1.0;

void fragment() {
	vec2 px = floor(UV * size * 16.0 * look_dots);
	vec2 p = ((px + 0.5) / (size * 16.0 * look_dots) - 0.5) * vec2(2.0, -2.0);
	float r = length(p);
	if (r > 1.0 || r > drawn * 1.05 || rose_hash(floor(px / look_grains() / 3.0)) < gone) {
		discard;
	}
	vec4 g = rose_glass(p, lit);
	float facet = 0.72 + 0.56 * rose_hash(floor(px / look_grains() / vec2(4.0, 5.0)));
	float warm = 0.9 + 0.1 * sin(TIME * 5.0 + r * 9.0);
	vec3 stone = mix(vec3(0.07, 0.06, 0.075), vec3(0.75, 0.55, 0.25), step(0.965, r) + step(abs(r - 0.705), 0.006) + step(abs(r - 0.175), 0.008));
	vec3 c = g.a > 0.5 ? g.rgb * facet * warm * (1.0 + flare * 0.55) : stone * (1.0 + flare * 0.6);
	c += vec3(1.6, 1.2, 0.6) * step(drawn * 1.05 - 0.05, r) * step(drawn, 0.99);    // the edge as it is drawn
	ALBEDO = c;
	ALPHA = (g.a > 0.5 ? 0.9 : 0.82) * there;
}
