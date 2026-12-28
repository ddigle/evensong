shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled, shadows_disabled, depth_draw_never;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

#include "spring_water.gdshaderinc"
const vec2 HULL = vec2(35.0, 13.0);    // half length and half width at the waterline
float hull(vec2 p) {    // about the distance to the hull in dots
	float t = clamp((p.x + HULL.x) / (2.0 * HULL.x), 0.0, 1.0);
	float w = HULL.y * pow(max(sin(3.1416 * clamp(t * 0.80, 0.0, 1.0)), 0.0), 0.62);
	float along = max(abs(p.x) - HULL.x, 0.0);
	return length(vec2(along, max(abs(p.y) - w, 0.0)));
}
uniform vec3 lamp_tone = vec3(0.0);    // a lamp near by, its light on the ripples before the near rim
void fragment() {
	float t = floor(town_clock * 8.0) / 8.0;
	vec2 p = floor(UV) + 0.5;
	float d = hull(p) + 1.2 * (vn(p * 0.13 + vec2(t * 0.3, 0.0)) - 0.5);
// the hull upside down in the water, toward the viewer: rows slip sideways, more the farther down; planks, then the painted strake, then the rim
	float slip = floor((vn(vec2(p.y * 0.55 - t * 0.7, 3.0)) - 0.5) * (1.0 + 0.42 * max(p.y - 10.0, 0.0)));
	vec2 q = vec2(p.x + slip, p.y);
	float edge = HULL.y * pow(max(sin(3.1416 * clamp((q.x + HULL.x) / (2.0 * HULL.x), 0.0, 1.0) * 0.80), 0.0), 0.62);
	float deep = q.y - edge;    // dots below the waterline
	float high = 12.0 + 4.0 * pow(clamp(-q.x / HULL.x, 0.0, 1.0), 2.0);    // the bow stands higher
	bool mirror = abs(q.x) < HULL.x && deep > 0.0 && deep < high && vn(vec2(p.x * 0.10 + 7.0, p.y * 0.9 - t * 0.8)) > 0.16 + 0.05 * max(deep - 3.0, 0.0) * 0.8;
	vec3 c = hex(0x0a1d33);
	float a = d < 2.0 ? 0.80 : 0.42 * smoothstep(9.0, 1.0, hull(p - vec2(0.0, 6.0)));
	if (mirror) { c = deep > high - 1.2 ? hex(0x4a3c30) : deep > high - 4.0 ? hex(0x12343e) : mod(deep, 3.0) < 1.0 ? hex(0x0a090e) : hex(0x1c1719); a = 0.95 - 0.02 * deep; }
	float far = d - fract(t * 0.16) * 9.0;
	bool touch = d > 2.0 && d < 3.1 && !(mirror && vn(p * vec2(0.14, 0.4)) < 0.6) && vn(p * vec2(0.22, 0.5) + vec2(t * 0.5, 0.0)) > 0.38;
	bool ring = !mirror && (abs(far - 5.0) < 0.6 || abs(far - 14.0) < 0.5) && vn(vec2(p.x * 0.09 + 20.0, p.y * 0.12 + floor(far / 9.0))) > (0.44 + 0.012 * d);
// behind it: what the high rim hides starts later, so the ripples there are counted from the line where the water shows again
	float b = hull(p + vec2(0.0, 13.0)) - fract(t * 0.16 + 0.5) * 7.0;
	bool back = p.y < -16.0 && abs(p.x + 3.0) < HULL.x - 5.0 && vn(vec2(p.x * 0.17 + t * 0.4, floor(b / 7.0) * 9.0)) > 0.50 && (abs(b - 3.0) < 0.6 || abs(b - 10.0) < 0.6) && vn(vec2(p.x * 0.10 + 3.0, floor(b / 7.0) + p.y * 0.1)) > 0.40;
	if (touch || ring || back) { c = touch ? hex(0xb4e4ea) : hex(0x86c8d8); a = touch ? 0.85 : back ? 0.70 : 0.75 * smoothstep(19.0, 9.0, d); }
	float gold = (touch || ring) && p.y > 0.0 ? 1.0 : 0.0;
	EMISSION = lamp_tone * gold * smoothstep(30.0, 0.0, abs(p.x - 6.0));
	if (a < 0.02) { discard; }
	ALBEDO = c;
	ALPHA = a;
	lift = lifted(c);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	{ float y_ = 1.0; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() { DIFFUSE_LIGHT += (dot(NORMAL, LIGHT) + 1.0) * 0.25 * ATTENUATION * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? mix(vec3(0.35, 0.75, 1.7), vec3(1.0), day) * mix(1.0, 0.55, night) : vec3(1.0)) / PI; }
