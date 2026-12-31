shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shape : filter_linear, repeat_disable;    // lean x, z; grass in the joint; 1 on a stone, less in the joint
uniform sampler2D each : filter_nearest, repeat_disable;
uniform sampler2D contact : filter_linear_mipmap, repeat_disable, hint_default_white;    // land's soft dark foot of what stands here
uniform vec4 area = vec4(-46.0, -38.0, 93.0, 68.0);
uniform float low = 0.0;    // 1 under a low sun: a third of the stones stays cool, a third catches it
uniform vec3 cool = vec3(1.0);
uniform vec3 rims = vec3(0.0);    // warm light of the village on the upper left rims of some stones (dusk, night)
uniform vec3 gold = vec3(1.0);
uniform float bright = 1.0;
uniform float roof = 0.55;
#include "cam.gdshaderinc"
varying vec3 wp;
varying vec3 wn;
varying float open;
varying float mine;
varying float calm;
vec2 crisp(vec2 uv, vec2 size) {
	vec2 px = uv * size;
	vec2 w = fwidth(px);
	vec2 seam = floor(px + 0.5);
	return (seam + clamp((px - seam) / max(w, vec2(1e-5)), -0.5, 0.5)) / size;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 size = vec2(textureSize(paint, 0));
	vec2 w = fwidth(UV * size);
	vec2 uv = crisp(UV, size);
	vec4 c = textureLod(paint, uv, max(log2(max(w.x, w.y)) - 0.5, 0.0));
	vec4 s = textureLod(shape, uv, 0.0);
	mine = textureLod(each, UV, 0.0).r;
	open = s.a;
	calm = smoothstep(1.5, 0.6, length((by_look(wp.xz - FEET.xz) - vec2(0.1, -0.35)) / vec2(1.25, 1.0)));
	vec2 g = (s.rg - 0.5) * 2.0;
	wn = normalize(vec3(g.x, 1.0, g.y));
	float cold = low * (1.0 - smoothstep(0.30, 0.42, mine));
	c.rgb *= mix(vec3(1.0), cool, max(cold, low * 0.6 * (1.0 - smoothstep(0.62, 0.74, mine))) * (1.0 - 0.7 * s.b));
	float foot = 1.0 - texture(contact, (wp.xz - area.xy) / area.zw).r;
	c.rgb *= mix(vec3(1.0), vec3(0.16, 0.24, 0.36), foot) * bright;
	c.rgb *= mix(vec3(1.0), gold, smoothstep(1.15, 0.35, length((wp.xz - vec2(11.1, 1.9)) / vec2(4.2, 2.7))));
	ALBEDO = c.rgb;
	float lean = dot(g, vec2(-0.5, -0.866));
	float some = smoothstep(0.50, 0.75, fract(mine * 9.7));    // every second stone, more or less of it
	EMISSION = c.rgb * rims * some * (0.10 + smoothstep(0.12, 0.45, lean)) * s.a;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(wn.x, wn.y * roof, wn.z + 0.4 * wn.y));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float d = dot(normalize(mat3(VIEW_MATRIX) * wn), LIGHT);
	float flat_ = dot(normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0)), LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		float edge = clamp(1.0 + 1.5 * (d - flat_), 0.35, 1.7);    // rims toward the sun flash, rims away from it go dark
		float rim = smoothstep(0.10, 0.32, d - flat_);
		float take = mix(0.10, 0.36, smoothstep(0.30, 0.38, mine)) + (0.62 * smoothstep(0.66, 0.78, mine) + rim * (0.20 + 0.70 * smoothstep(0.60, 0.72, mine))) * (1.0 - 0.75 * calm);
		DIFFUSE_LIGHT += (d + 1.0) * 0.25 * smoothstep(-0.10, 0.05, d) * mix(edge, take, low) * mix(open, 1.0, smoothstep(0.55, 0.95, flat_)) * ATTENUATION * LIGHT_COLOR / PI;
	} else {    // a lamp: soft pool as on land's sand, stronger on the rims that look at it, and on some stones
		float edge = clamp(1.0 + 1.2 * (d - flat_), 0.40, 1.5) * mix(0.95, mix(1.38, 1.12, calm), smoothstep(0.35, 0.75, fract(mine * 6.1)));
		vec3 q = (max(d, 0.0) + 1.0) * 0.25 * edge * mix(open, 1.0, 0.3) * ATTENUATION * LIGHT_COLOR / PI;
		float most = max(q.r, max(q.g, q.b));
		DIFFUSE_LIGHT += q / (1.0 + max(most - 0.55, 0.0) * 1.6);    // right under a low lantern no stone burns out
	}
}
