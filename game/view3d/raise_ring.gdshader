shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "zone.gdshaderinc"
#include "warned.gdshaderinc"
// Raise3D: the light that runs over the ground as the altar goes up a tier, in the picture's own dots: a line of two with a thin one behind it, a little light on the
// ground it has just passed, and glints that it leaves there for a moment. PROVISIONAL (by eye), all of it.
uniform float half_ = 200.0;    // px, as far as the cloth goes to each side
uniform float reach = 20.0;    // px: where the line is
uniform float there = 1.0;
uniform vec3 ivory : source_color = vec3(1.0, 0.96, 0.82);
uniform vec3 gold : source_color = vec3(0.98, 0.76, 0.32);
const float WASH = 26.0;    // px behind the line that are still lit
const float LASTS = 54.0;    // px that the line is ahead by when a glint goes out
const float APART = 13.0;    // px from one glint's place to the next
varying vec2 map;

float by_chance(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(w.xyz);
	vec4 v = VIEW_MATRIX * w;    // drawn as if it lay a little nearer, as our_ring.gdshader is
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.38, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0 * half_;
	float r = length(at);
	mat2 dot_ = mat2(dFdx(at), dFdy(at));    // the px of the map from this dot to the next
	float one = max(length(vec2(dFdx(r), dFdy(r))), 1e-4);
	float past = (r - reach) / one;    // dots past the line
	float line = step(-2.0, past) * step(past, 0.0);
	float second = step(-6.0, past) * step(past, -5.0);
	float k = clamp(1.0 - (reach - r) / WASH, 0.0, 1.0) * step(past, 0.0);
	float wash = ceil(k * 4.0) / 4.0;

	// a glint: upright in the picture, it opens as the line goes by, rises a little and closes
	vec2 cell = floor(at / APART);
	float lot = by_chance(cell);
	vec2 mid = (cell + 0.5 + (vec2(by_chance(cell + 7.1), by_chance(cell + 3.7)) - 0.5) * 0.4) * APART;
	float age = (reach - length(mid)) / LASTS;
	vec2 d = floor(FRAGCOORD.xy) - floor(FRAGCOORD.xy - inverse(dot_) * (at - mid) + 0.01);
	d.y += floor(clamp(age, 0.0, 1.0) * 7.0);
	float arm = floor(3.6 * sin(3.14159 * clamp(age, 0.0, 1.0)) * mix(0.5, 1.0, fract(lot * 9.0)) + 0.5);
	vec2 a = abs(d);
	float glint = step(lot, 0.42) * step(0.0, age) * step(age, 1.0) * step(min(a.x, a.y), 0.5) * step(a.x + a.y, arm + 0.5);

	float lit = max(line, glint);
	ALBEDO = lit > 0.0 ? ivory * 1.1 : second > 0.0 ? gold : gold;
	ALPHA = (lit > 0.0 ? 1.0 : max(second * 0.75, wash * 0.3)) * there * (1.0 - step(0.4, warned(map)));
}
