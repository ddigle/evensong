shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled, shadows_disabled;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

#include "river.gdshaderinc"
#include "moon.gdshaderinc"
#include "well_half.gdshaderinc"
// The spring's sheet: nine strands of unlike width leave the cleft side by side; on their way down they part, dark gaps open between them, and at the foot they fan out. UV = dots across, along; UV2 = half width, whole length
uniform vec3 shade = vec3(1.0);
uniform float day = 1.0;
uniform float night = 0.0;
uniform float glow = 1.0;
const float SEAM[11] = {-1.02, -0.86, -0.50, -0.38, -0.02, 0.12, 0.20, 0.52, 0.64, 0.90, 1.02};    // where one strand ends and the next begins, as shares of the half width
const float OPEN[11] = {0.0, 1.0, 10.0, 0.6, 9.0, 0.6, 6.5, 1.0, 9.5, 1.6, 0.0};    // dots the gap has at the foot
varying vec3 lp;
void vertex() { lp = VERTEX; }
float way(float h) { return 74.0 * (sqrt(0.10 + h) - sqrt(0.10)); }
void fragment() {
	float x = floor(UV.x) + 0.5, y = floor(UV.y), full = UV2.y, half_ = half_at(y + 0.5), h = clamp(y / full, 0.0, 1.0), t = town_clock;
	float run = way(max(y, 0.0) / full) + min(y, 0.0) * 1.1 - t * 23.0;    // faster as it falls
	float sway = (1.6 * (nz(vec2(x * 0.5 + 13.0, run * 0.55)).r - 0.5) + 0.7 * (nz(vec2(x * 1.7 + 90.0, run * 0.6)).b - 0.5)) * smoothstep(0.05, 0.5, h);
	float u = (x + sway) / half_, id = 0.0, l = SEAM[0], r = SEAM[10], ol = 0.0, or_ = 0.0;
	for (int i = 1; i < 10; i++) { float s = SEAM[i] + 0.035 * sin(h * 5.0 + float(i) * 2.3) * h; if (u > s) { id += 1.0; l = s; ol = OPEN[i]; } else { r = s; or_ = OPEN[i]; break; } }
	float own = hash(vec2(id, 5.0)), own2 = hash(vec2(id, 17.0));
	float live = 0.75 + 0.5 * nz(vec2(id * 37.0 + 5.0, run * 0.35 + 40.0)).r;    // the gaps breathe
	float a = (u - l) * half_ - 0.5 * ol * live * smoothstep(0.02, 0.80, h), b = (r - u) * half_ - 0.5 * or_ * live * smoothstep(0.02, 0.80, h), wide = max((r - l) * half_, 1.0), in_ = min(a, b);    // dots inside the strand, less than 0 = in a gap
	float round_ = clamp(1.0 - abs(a - 0.36 * wide) / (0.62 * wide), 0.0, 1.0), brush = 0.62 * nz(vec2(x * 2.1 + id * 31.0, run * 0.42)).g + 0.38 * nz(vec2(x * 5.0 + 60.0, run * 0.8)).b;
	float tone = 0.16 + 0.44 * round_ + 0.80 * (brush - 0.5) + 0.22 * (own - 0.5) - 0.10 * h;
	tone += 0.20 * (1.0 - smoothstep(0.0, 4.0 + 12.0 * own2 + 3.0 * hash(vec2(x, 2.0)), y)) * (0.35 + 0.65 * round_);    // over the bend it takes the sky
	tone += 0.55 * smoothstep(0.55 - 0.2 * own, 1.0, h) * (0.4 + 0.9 * brush);    // white water toward the foot
	tone += 0.50 * (0.25 + 1.1 * brush) * smoothstep(0.30, 0.75, nz(vec2(x * 0.8 + 33.0, 60.0 + t * 0.5)).r + 0.25 * (own - 0.3)) * smoothstep(1.0, 0.0, abs(y - 1.0 - 9.0 * own2 - 5.0 * nz(vec2(x * 1.1, 15.0 + t * 0.6)).g) / (3.0 + 5.0 * own));
	vec3 c = tone < 0.14 ? hex(0x2a6a90) : tone < 0.34 ? hex(0x357fa6) : tone < 0.54 ? hex(0x4a9dbf) : tone < 0.74 ? hex(0x74c6d6) : tone < 0.96 ? hex(0xaee6e6) : hex(0xe8f8f0);
// slim threads: along the strands' edges and, fewer, on them
	float edge = smoothstep(2.6, 0.3, in_) * smoothstep(6.0, 18.0, y);
	float th = hash(vec2(x, floor(run / 13.0 + hash(vec2(x, 7.0)) * 9.0)));
	if (th < 0.05 + 0.55 * edge * (0.35 + 0.65 * own2) + 0.25 * smoothstep(0.6, 1.0, h)) { c = hash(vec2(x + 9.0, floor(run / 13.0))) < 0.5 ? hex(0xe8f8f0) : hex(0x9fe0ea); }
	bool gap = in_ < 0.0 && y > 1.0;
	if (gap) { c = in_ < -0.9 ? hex(0x0f2c40) : hex(0x1d4f6e); if (hash(vec2(x + 31.0, floor(run / 5.0))) < 0.07 + 0.16 * h) { c = hex(0x9fe0ea); } }    // the wet rock behind, single drops in it
	float rim = half_ - abs(x + sway) - 1.5 * hash(vec2(floor(run / 7.0), 3.0 + step(0.0, x))) - 3.0 * smoothstep(0.35, 1.0, h) * nz(vec2(run * 1.3, 20.0 + 60.0 * step(0.0, x))).r;
	float x2 = floor(x / 2.0), foot = full - 1.0 - 9.0 * own2 * own2 - 5.0 * hash(vec2(x2, floor(t * 6.0 + hash(vec2(x2, 1.0)) * 5.0))) * (0.4 + 0.6 * own);    // no two strands strike the foam in the same row
	if (y < -3.0 - 9.0 * nz(vec2(x * 1.6, 30.0)).r) { discard; }    // farther in the cleft is only dark
	if (rim < 0.0 || y > foot) { discard; }
	float own_ = cool * whiteness(c); ALBEDO = c * (1.0 - 0.92 * own_);
	lift = lifted(c, day);
	ALBEDO *= lift * mix(vec3(0.85, 0.90, 1.55), vec3(1.0), max(day, night)) * mix(vec3(1.0), vec3(0.55, 0.62, 1.25), night);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	EMISSION = moonlit(c) * own_ + c * vec3(0.02, 0.07, 0.08) * day + c * vec3(1.0, 0.50, 0.17) * 0.22 * (1.0 - day) * pow(max(0.0, 1.0 - length(lp - vec3(-1.37, 0.72, 1.22)) / 2.1), 2.0);    // candles on the stone to the left
	{ float y_ = 1.0; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (max(d, -1.0) + 1.0) / 4.0 * smoothstep(0.0, 0.2, d) * mix(ATTENUATION, 1.0, 0.75 * day) * LIGHT_COLOR / PI / lift * (LIGHT_IS_DIRECTIONAL ? mix(vec3(0.16, 0.30, 0.50), vec3(1.0), max(day, night)) : vec3(1.0));
}
