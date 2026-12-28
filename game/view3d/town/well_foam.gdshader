shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled, shadows_disabled;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

#include "spring_water.gdshaderinc"
#include "moon.gdshaderinc"
#include "spring_stones.gdshaderinc"
// Foam of the spring. COLOR.r: 0 = lying on the pool (UV in dots), .5 = standing at the foot (UV dots, COLOR.g row, COLOR.b height in H), 1 = a drop (COLOR.g, .b its numbers)
varying flat float kind;
varying flat vec2 seed;
varying vec3 lp;
uniform vec3 lamp_tone = vec3(0.0);    // candles on the stone to the left
vec3 tone(float n) { vec3 c = mix(hex(0x8ed6da), hex(0xb8dbcb), smoothstep(0.10, 0.22, n)); c = mix(c, hex(0xcef0de), smoothstep(0.30, 0.42, n)); c = mix(c, hex(0xe4f6e6), smoothstep(0.48, 0.58, n)); return mix(c, hex(0xf6faee), smoothstep(0.66, 0.76, n)); }
void vertex() {
	kind = COLOR.r;
	seed = COLOR.gb;
	lp = VERTEX;
	if (COLOR.r > 0.75) {
		float life = 0.45 + 0.35 * COLOR.g;
		float w = town_clock / life + COLOR.b * 9.0;
		float s = fract(w) * life;
		float show = step(h1(vec2(floor(w), COLOR.g * 91.0)), 0.6);
		vec3 at = vec3((h1(vec2(floor(w), COLOR.b * 57.0)) - 0.5) * 0.9 * s, (0.7 + 0.9 * COLOR.b) * s - 2.6 * s * s, 0.35 * s);
		vec3 q = (MODEL_MATRIX * vec4(VERTEX + at, 1.0)).xyz + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * 0.016 * show;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(q, 1.0)).xyz;
	}
}
void fragment() {
	float t = town_clock;
	vec2 p = floor(UV) + 0.5;
	vec3 c = hex(0xf6faee);
	if (kind < 0.25) {
		float tt = floor(t * 12.0) / 12.0;
		vec2 q = vec2(p.x, p.y - 11.0);    // the foot of the fall lies 11 dots into the picture
		float r = length(vec2(q.x / (q.x < 0.0 ? 40.0 : 37.0), q.y / (q.y > 0.0 ? 27.0 : 11.0)));
// it drifts outward: two pictures that grow in turn, so nothing slides past as a whole
		float f1 = fract(tt * 0.22), f2 = fract(tt * 0.22 + 0.5), sw = abs(f1 * 2.0 - 1.0);
		vec2 g1 = q / (1.0 + 0.55 * f1), g2 = q / (1.0 + 0.55 * f2) + 61.0;
		float big = mix(vn(g1 * vec2(0.15, 0.34)), vn(g2 * vec2(0.15, 0.34)), sw), small = mix(vn(floor(g1) * vec2(0.40, 0.85) + 17.0), vn(floor(g2) * vec2(0.40, 0.85) + 17.0), sw);
		float body = 1.0 - smoothstep(0.10, 0.60, r + 0.75 * (big - 0.5) + 0.30 * (small - 0.5));    // the dense heart
		float flake = 0.45 * big + 0.55 * small;    // outside it breaks into pieces, ever smaller and rarer
		float want = mix(0.10, 0.80, smoothstep(0.30, 1.15, r));
		float n = body > 0.5 ? 0.55 + 0.85 * (small - 0.5) + 0.75 * (big - 0.5) - 0.35 * r : flake - want + 0.18;
		float ring = 9.0;
		for (int i = 0; i < WETS; i++) { float e = length((p - WET[i].xy) * vec2(1.0, 1.35)) - WET[i].z; ring = min(ring, abs(e - 1.2 - 1.2 * vn(vec2(atan(p.y - WET[i].y, p.x - WET[i].x) * 2.0, tt * 1.5 + float(i))))); }
		bool collar = ring < 0.75 && vn(p * 0.35 + vec2(tt * 0.8, 0.0)) > 0.34;
// far out only a few bent lines, one dot thick
		float w = r * 2.7 - tt * 0.22 + 0.10 * vn(p * 0.09);
		bool line = abs(fract(w) - 0.5) < 0.028 && r > 0.85 && r < 1.75 && vn(vec2(p.x * 0.11 + 3.0 * floor(w), p.y * 0.2)) > 0.66;
		if (body <= 0.5 && flake < want && !collar && !line) { discard; }
		c = body > 0.5 || flake >= want ? tone(n) : hex(0xa6e2e2);
		if (body <= 0.5 && flake >= want && r > 0.62) { c = small > 0.70 ? hex(0xd4f2e2) : hex(0x8ed2da); }
	} else if (kind < 0.75) {
		float h = seed.y * 51.0;
		float a = vn(vec2(p.x * 0.14 + seed.x * 83.0, t * 2.4)), b = vn(vec2(p.x * 0.45 + seed.x * 57.0, t * 4.0));
		float side = smoothstep(1.0, 0.55, abs(p.x) / (27.0 + 6.0 * seed.x));
		float top = h * side * (0.30 + 0.75 * a) + 4.0 * (b - 0.5);
		if (p.y > top) { discard; }
		c = tone(0.62 * vn(vec2(p.x * 0.22 + seed.x * 31.0, p.y * 0.4 - t * 3.0)) + 0.30 * smoothstep(5.0, 0.0, top - p.y) + 0.10);
	}
	float own_ = whiteness(c); ALBEDO = c * (1.0 - 0.92 * own_);
	lift = lifted(c);
	ALBEDO *= lift * hour_tint();
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.25, 0.0)).xyz);
	EMISSION = 0.70 * moonlit(c) * own_ + c * vec3(0.05, 0.10, 0.11) * day + c * lamp_tone * pow(max(0.0, 1.0 - length(lp - vec3(-1.37, 0.72, 1.22)) / 2.1), 2.0);
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() { DIFFUSE_LIGHT += (dot(NORMAL, LIGHT) + 1.0) * 0.26 * mix(ATTENUATION, 1.0, 0.7 * day) * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? mix(vec3(0.30, 0.75, 1.9), vec3(1.0), max(day, night)) : vec3(0.7)) / PI / lift; }
