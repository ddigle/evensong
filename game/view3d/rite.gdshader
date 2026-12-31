shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "zone.gdshaderinc"
// Rite3D: gold light on the ground in the ground's own px. Distances are the game's (world px), so its edge is where the cleansing's is.
instance uniform vec2 mid;    // world px
instance uniform float reach = 56.0;    // world px
instance uniform float grow = 0.0;    // the circle: how much of the rite is done; the wave: how far it has run
instance uniform float there = 1.0;
instance uniform float turn = 0.0;
instance uniform float wave = 0.0;    // 0 the rite's circle, 1 the wave that runs out when it is done, 2 the edge of ground taken back
instance uniform float flash = 0.0;    // the wave: how much all its ground lights up at first; the edge: how bright it is before the light comes by
instance uniform vec3 hue = vec3(1.5, 1.05, 0.42);
instance uniform int left = 0;    // the edge: which of its tiles have ash yet (Rite3D.ash_bits), where those are to be told from the others
instance uniform float left_lit = 0.0;    // and how bright the line is along those
const float WRITTEN = 56.0;    // the letters, the rings and the space between are as wide as in a circle of this reach: a wider one has more letters, no larger ones
varying vec3 at;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 px = floor(flat_px(at));
	vec2 p = px + 0.5 - mid;
	float r = length(p) / reach;
	float round_ = fract(atan(p.x, -p.y) / 6.28318);    // 0 in the north, clockwise
	float one = 0.7 / reach;
	float a = 0.0;
	if (wave < 0.5) {
		float done = step(round_, grow);
		float wide = min(reach, WRITTEN);
		float in_ = 1.0 - (reach - length(p)) / wide;    // r, by that measure from the edge
		one = 0.7 / wide;
		a = step(abs(in_ - 0.97), one) * (0.25 + 0.75 * done);
		a = max(a, step(abs(in_ - 0.78), one * 0.8) * 0.6 * done);
		float c = fract(round_ + turn) * round(20.0 * reach / wide);    // letters between the rings
		vec2 g = vec2(floor(fract(c) * 7.0), floor((in_ - 0.8) / 0.15 * 6.0));
		float ink = step(0.5, hash2(vec2(min(g.x, 6.0 - g.x), g.y) + floor(c) * 7.7)) * step(1.0, min(g.x, 6.0 - g.x)) * step(0.0, g.y) * step(g.y, 5.0);
		a = max(a, ink * done);
		float ray = step(0.5, fract((round_ - turn) * 12.0)) * step(0.3, r) * step(r, mix(0.3, 1.0 - 0.28 * wide / reach, grow));
		a = max(a, 0.45 * ray);
		a = max(a, 0.14 * grow * step(in_, 0.97));
	} else if (wave > 1.5) {
		// The tiles that count (Reclaimed.round_of), so many steps from the middle one at the most: the line goes round them tile by tile, for what lies past it
		// may well be ash yet. The nearest tile that does not count is one of those a step farther.
		vec2 q = abs(p);
		int far = int(reach / 16.0 + 0.5);
		float out_ = -99.0;    // px past the edge
		for (int i = 0; i <= far; i++) {
			vec2 off = max(vec2(float(i), float(far - i)) * 16.0 - 8.0 - q, vec2(0.0));
			out_ = max(out_, -length(off));
		}
		float late = grow - round_;    // how long the light has been by
		float lit = step(0.0, late) * (0.7 + 0.3 * smoothstep(0.16, 0.0, late) + 0.3 * step(1.0, grow));
		ivec2 tile = ivec2(floor((p + 8.0) / 16.0)) + far - 1;
		float ash = out_ < 0.0 ? float((left >> (tile.y * (far * 2 - 1) + tile.x)) & 1) : 0.0;
		a = step(-2.2, out_) * max(mix(flash, left_lit, ash), lit);
		a = max(a, ash * left_lit * 0.2);    // (the inner ones have no part of the line)
		a = max(a, smoothstep(-8.0, -2.0, out_) * 0.35 * lit);
		a *= step(out_, -0.01);
	} else {
		float n = hash2(vec2(floor(round_ * 90.0), 3.0)) * 0.5 + hash2(vec2(floor(round_ * 260.0), 9.0)) * 0.5;
		a = step(r, grow) * smoothstep(grow - 0.2 - 0.25 * n, grow, r);
		a += flash * (1.0 - grow) * (1.0 - grow) * step(r, 1.0);
	}
	ivec2 b = ivec2(abs(px)) % 4;
	a = floor(clamp(a, 0.0, 1.0) * 6.0 + (bayer[b.y * 4 + b.x] + 0.5) / 16.0) / 6.0;
	ALBEDO = hue * a;
	ALPHA = there * step(r, wave > 1.5 ? 1.05 : 1.02);    // (the edge is cut to its own shape)
}
