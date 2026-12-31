shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://view3d/casts/ceiling.gdshaderinc"
#include "res://view3d/by_look.gdshaderinc"
// CastScenes: a dome of light with a honeycomb; `hit` (xyz a direction from its middle, w how fresh): a blow it took.
instance uniform vec3 hue = vec3(1.0);
instance uniform float there = 1.0;
instance uniform vec4 hit = vec4(0.0);
varying vec3 dir;

float hexed(vec2 p) {
	vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	return 0.5 - max(dot(g, normalize(s)), g.x);
}
void vertex() {
	dir = normalize(VERTEX);
}
void fragment() {
	vec3 d = normalize(floor(normalize(dir) * 40.0 * look_grains()) + 0.5);
	vec2 uv = vec2(atan(d.z, d.x) * 3.0, d.y * 5.0);
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float comb = step(hexed(uv * 1.4), 0.07);
	float wave = 0.0;
	if (hit.w > 0.0) {
		float far = length(d - normalize(hit.xyz));
		wave = smoothstep(0.25, 0.0, abs(far - (1.0 - hit.w) * 1.4)) * hit.w * 2.0;
	}
	float a = floor((edge * 0.9 + comb * (0.14 + edge * 0.5 + wave)+ wave * 0.4) * 5.0 + 0.4) / 5.0;
	ALBEDO = held(hue * a * there * step(0.0, dir.y));
	ALPHA = gives_way(ALBEDO);
}
