shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

#include "spring_water.gdshaderinc"
#include "spring_stones.gdshaderinc"
// Water out of the rock: one sheet over the lip, laid in five full bundles that stay closed down to the pool. It opens only under the wedges and closes again. UV = dots: across from the middle, along from the lip (minus = still lying). COLOR.g * 64 = dots from the lip to the foot.
const float SEAM[4] = {-11.5, -3.0, 5.5, 12.5};    // where one bundle lies against the next
uniform vec3 lamp_tone = vec3(0.0);    // candles on the stone to the left
varying vec3 wn;
varying vec3 lp;
void vertex() { wn = normalize(mat3(MODEL_MATRIX) * NORMAL); lp = VERTEX; }
float way(float drop) { return 68.0 * (sqrt(0.12 + drop) - sqrt(0.12)); }
void fragment() {
	vec2 d = UV;
	float full = COLOR.g * 64.0, x = floor(d.x), y = floor(d.y), xm = x + 0.5, t = town_clock;
	float run = way(max(y, 0.0) / 34.0) + min(y, 0.0) * 1.2 - t * 22.0;    // speeds up as it falls
	float low = clamp(y / full, 0.0, 1.0);
// a stone pushes the water aside; behind it a hole that narrows to nothing
	float hole = 99.0, push = 0.0, splash = 0.0;
	for (int i = 0; i < WEDGES; i++) {
		vec4 w = WEDGE[i];
		float u = (y - w.y) / w.w;    // 0 at its top, 1 at its point
		float open = (w.z * (u < 0.35 ? 1.05 : 1.05 - 0.55 * (u - 0.35)) - 0.8) * step(0.0, u) * (1.0 - smoothstep(1.1, 2.3, u)) + 0.9 * (h1(vec2(floor(run / 5.0), float(i))) - 0.5);
		float off = xm - w.x;
		if (u >= 0.0 && open > 0.4) { hole = min(hole, abs(off) - open); }
		push = max(push, smoothstep(w.z + 5.0, w.z, abs(off)) * smoothstep(-0.25, 0.1, u) * (1.0 - smoothstep(1.2, 3.2, u)));
		splash = max(splash, step(abs(off), w.z + 1.0) * step(abs(y - w.y + 1.0 - 0.06 * off * off), 1.0 + step(0.5, h1(vec2(x, floor(t * 5.0))))));
	}
	float half_ = 18.0 + 3.6 * smoothstep(0.0, full, y);
	float rim = half_ - abs(xm) - 1.6 * h1(vec2(floor(run / 9.0), 11.0 + step(0.0, x)));
// which bundle, and how far to its seams
	float id = 0.0, left = -half_, right = half_;
	for (int i = 0; i < 4; i++) {
		float s = SEAM[i] * (1.0 + 0.16 * low) + 1.3 * sin(y * 0.11 + float(i) * 2.1);
		if (xm > s) { id += 1.0; left = s; } else { right = min(right, s); }
	}
	float a = xm - left, b = right - xm, seam = min(a, b), wide = right - left;
	float round_ = clamp(1.0 - abs(a - 0.40 * wide) / (0.60 * wide), 0.0, 1.0);
	float own = h1(vec2(id, 4.0));
// the body: blue all the way, brushed in long flat strokes
	float brush = 0.6 * vn(vec2(x * 0.45 + id * 7.0, run * 0.045)) + 0.4 * vn(vec2(x * 0.9 + 31.0, run * 0.09));
	float tone = 0.18 + 0.50 * round_ + 0.75 * (brush - 0.5) - 0.20 * low - 0.10 * own + 0.35 * push;
	tone += 0.55 * (1.0 - smoothstep(0.0, 5.0 + 7.0 * own + 4.0 * h1(vec2(x, 2.0)), y)) * round_;    // over the bend it takes the sky, each bundle for its own length
	vec3 c = tone < 0.10 ? hex(0x23587c) : tone < 0.30 ? hex(0x2f7298) : tone < 0.50 ? hex(0x3f8fb4) : tone < 0.72 ? hex(0x58adc8) : hex(0x82cfdc);
	if (seam < 0.9 && y > 3.0) { c = hex(0x1f4f72); }
	if (y < 0.0) {    // still lying in its bed: dark in the cleft, pale lines that are already the bundles
		float line = vn(vec2(x * 0.55, (d.y - t * 10.0) * 0.075));
		vec3 lie = mix(hex(0x12334a), hex(0x3585a6), smoothstep(-26.0, -7.0, y));
		lie = mix(lie, hex(0x64b4c8), step(0.66, line) * smoothstep(-22.0, -8.0, y));
		c = mix(lie, c, step(-3.0 - 3.0 * h1(vec2(x, 9.0)), y));
	}
// white: strings along a bundle's sides, single drops on its body, more and more in the lower third
	float flank = smoothstep(3.2, 0.4, min(a, b + 0.8)), third = smoothstep(0.58, 0.98, low + 0.10 * (h1(vec2(x, 13.0)) - 0.5));
	float edge = max(flank * smoothstep(3.0, 12.0, y), max(push, smoothstep(2.5, 0.0, rim)) * smoothstep(1.0, 5.0, y));
	float share = 0.02 + 0.40 * edge + 0.62 * third * (0.45 + 0.55 * max(flank, 1.0 - round_)) + 0.10 * third;
	float x2 = floor((x + 1.0) / 2.0);
	bool two = h1(vec2(x2, floor(run / 15.0 + h1(vec2(x2, 3.0)) * 9.0))) < share * 0.85, one = h1(vec2(x + 40.0, floor(run / 10.0 + h1(vec2(x, 7.0)) * 9.0))) < share * 0.72;
	if (two) { c = hex(0x9fe0ea); }
	if (one) { c = hex(0xe6f7f0); }
	if (hole < 1.4 && y > 0.0) { c = h1(vec2(x, floor(run / 6.0))) < 0.62 ? hex(0xe6f7f0) : hex(0x82cfdc); }
	if (splash > 0.5) { c = hex(0xf2fbf4); }
	bool drops = hole < 0.0 && h1(vec2(x + 9.0, floor(run / 4.0))) < 0.10;
	float foot = full - 1.0 - 3.0 * h1(vec2(floor(x / 2.0), floor(run / 12.0)));    // ends inside the foam
	ALPHA = step(0.0, rim) * step(y, foot) * (hole < 0.0 && !drops ? 0.0 : 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = c;
	lift = lifted(c);
	ALBEDO *= lift * hour_tint();
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(wn.x, 0.35, 0.9));
	EMISSION = c * vec3(0.05, 0.14, 0.16) * day + c * lamp_tone * pow(max(0.0, 1.0 - length(lp - vec3(-1.37, 0.72, 1.22)) / 2.1), 2.0);
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() { DIFFUSE_LIGHT += (dot(NORMAL, LIGHT) + 1.0) * 0.30 * mix(ATTENUATION, 1.0, 0.6 * day) * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? mix(vec3(0.30, 0.75, 1.9), vec3(1.0), max(day, night)) : vec3(0.7)) / PI / lift; }
