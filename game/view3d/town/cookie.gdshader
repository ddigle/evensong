shader_type spatial;
render_mode cull_disabled, unshaded;
#include "cam.gdshaderinc"
#include "far.gdshaderinc"
uniform sampler2D lit : filter_linear, repeat_disable;
uniform sampler2D ground : filter_linear, repeat_disable;
uniform vec4 box;    // x0, z0, width, depth: units
uniform vec2 slope;    // sun x / y, z / y
uniform float high = 9.0;
uniform float spread = 0.20;
uniform float hill = 1.2;
varying vec2 g;
void vertex() {
	g = box.xy + UV * box.zw;
	VERTEX = vec3(g.x + slope.x * high, high, g.y + slope.y * high);
}
void fragment() {
	vec2 p = g + slope * 0.03;
	vec2 up = g + slope * (hill + 0.03);    // the ray meets the hill first, if there is one
	if (texture(ground, (up - box.xy) / box.zw).r > 0.6) { p = up; }
	p += 0.034 * vec2(sin(town_clock * 1.1 + p.y * 1.7) + 0.5 * sin(town_clock * 2.7 + p.x * 2.3), 0.6 * sin(town_clock * 0.8 + p.x * 1.4));    // the leaves up there stir: about a dot
	vec2 dot_ = floor(p * 32.0);
	p = (dot_ + 0.5) / 32.0;
	vec2 uv = (p - box.xy) / box.zw;
	float o = texture(lit, uv).r;
	o = mix(1.0, o, on_land(p, 3.0) * grove_shade(p.y));
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { o = 1.0; }
	ALBEDO = vec3(0.0);
	float grain = fract(52.9829189 * fract(dot(mod(dot_, 1024.0), vec2(0.06711056, 0.00583715))));
	if (o > 0.50 + spread * (grain - 0.5)) { discard; }
}
