shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;
uniform float deep = 0.86;
#include "cam.gdshaderinc"
float h1(float a) { return fract(sin(a * 91.7) * 4375.3); }
void fragment() {
	vec2 p = floor(UV) + 0.5;
	float a = mix(h1(floor(p.x / 3.0)), h1(floor(p.x / 11.0) + 7.0), 0.55);
	float reach = 13.0 + 12.0 * a;
	float k = 1.0 - smoothstep(0.55, 1.0, p.y / reach) * 0.55 - 0.45 * step(reach, p.y) - 0.55 * smoothstep(reach, reach + 7.0, p.y);
	k = clamp(k, 0.0, 1.0) * UV2.x * deep * mix(0.72, 1.0, smoothstep(0.45, 0.8, town_sun.y));    // weaker under a low sun: the wall must not sink into black
	ALBEDO = mix(vec3(1.0), vec3(0.16, 0.20, 0.30), k);
}
