shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "zone.gdshaderinc"
#include "by_look.gdshaderinc"
// Rite3D: gold light on the ground in the ground's own px. Distances are the game's (world px), so its edge is where the cleansing's is.
// Where the picture is of whole dots (look_dots) it is of those, each on its place on the ground, and has no dither: the sheet of it lay over the land as a net.
instance uniform vec2 mid;    // world px
instance uniform float reach = 56.0;    // world px
instance uniform float grow = 0.0;    // the circle: how much of the rite is done; the wave: how far it has run
instance uniform float there = 1.0;
instance uniform float turn = 0.0;
instance uniform float wave = 0.0;    // 0 the rite's circle, 1 the wave that runs out when it is done, 2 the edge of ground taken back
instance uniform float flash = 0.0;    // the wave: how much all its ground lights up at first; the edge: how bright it is before the light comes by
instance uniform vec3 hue = vec3(1.5, 1.05, 0.42);
const float WRITTEN = 56.0;    // the letters, the rings and the space between are as wide as in a circle of this reach: a wider one has more letters, no larger ones
varying vec3 at;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 way = b - a;
	return length(p - a - way * clamp(dot(p - a, way) / max(dot(way, way), 1e-4), 0.0, 1.0));
}

// How far (px) `p` is from the strokes of letter `n`, which is `half_` large each way: a stem, one or two that come off it, now and then a bar or a point.
float letter(vec2 p, float n, vec2 half_) {
	vec4 h = fract(sin(n * vec4(12.9898, 78.233, 37.719, 53.117) + 1.3) * 43758.5453);
	float stem = (floor(h.x * 3.0) - 1.0) * half_.x;
	float side = stem > 0.0 ? -half_.x : stem < 0.0 ? half_.x : sign(h.y - 0.5) * half_.x;
	float high = (1.0 - floor(h.y * 3.0) * 0.5) * half_.y;
	float low = (floor(h.z * 3.0) * 0.5 - 1.0) * half_.y;
	float off = seg(p, vec2(stem, -half_.y), vec2(stem, half_.y));
	off = min(off, seg(p, vec2(stem, h.w < 0.5 ? half_.y : 0.0), vec2(side, high)));
	off = min(off, h.z < 0.75 ? seg(p, vec2(side, high), vec2(h.w < 0.3 ? side : stem, low)) : length(p - vec2(side, low)));
	return h.w > 0.8 ? min(off, seg(p, vec2(-half_.x, 0.0), vec2(half_.x, 0.0))) : off;
}

// As much light as there is on the dot of the picture at `p` (px from the middle).
float in_dots(vec2 p) {
	float r = length(p);
	vec2 seen = by_look(p) / max(r, 0.01);
	float one = length(seen * vec2(0.25, 0.5));    // how much r grows from a dot to the next, at the most
	float round_ = fract(atan(p.x, -p.y) / 6.28318);
	float a = 0.0;
	if (wave < 0.5) {
		float done = step(round_, grow);
		float wide = min(reach, WRITTEN);
		float band = wide * 0.19;
		a = step(reach - 2.0 * one, r) * step(r, reach) * (0.3 + 0.7 * done);
		float past = abs(r - (reach - band)) / one;
		a = max(a, step(past, 0.5) * 0.6 * done);
		float n = round(34.0 * reach / wide);
		float c = fract(round_ + turn) * n;
		vec2 q = vec2((fract(c) - 0.5) * 6.28318 * r / n, r - reach + band * 0.5 + 0.4);
		a = max(a, step(letter(q, floor(c) + 3.0, vec2(wide * 0.045, wide * 0.055)), 0.42) * 0.85 * done);
		// Rays: long ones and short ones by turns, each narrow at both ends with a bright thread in it.
		float across = 0.5 * length(seen.yx * vec2(0.25, 0.5));    // half a dot, beside its middle: a thread thinner than that breaks where it lies along the rows
		float ray = (round_ - turn) * 24.0;
		float which = floor(ray);
		float odd = mod(which, 2.0);
		float from = wide * mix(0.26, 0.34, odd);
		float upto = mix(from, (reach - band) * mix(0.93, 0.7, odd), 0.15 + 0.85 * grow);
		float k = (r - from) / max(upto - from, 1.0);
		float off = abs(fract(ray) - 0.5) * 6.28318 * r / 24.0;    // px beside its middle
		float thick = wide * mix(0.05, 0.028, odd) * min(k * 5.0, 1.0) * pow(max(1.0 - k, 0.0), 0.7) * (0.6 + 0.6 * r / reach);
		float inside = step(0.0, k) * step(k, 1.0);
		float fades = 1.0 - floor(k * 4.0) * 0.2;
		a = max(a, inside * step(off, thick) * 0.24 * fades);
		a = max(a, inside * step(off, max(thick * 0.3, across)) * step(k, 0.9) * 0.6 * fades);
		a = max(a, step(abs(r - wide * 0.2) / one, 0.5) * 0.5 * smoothstep(0.0, 0.1, grow));
		a = max(a, 0.07 * grow * step(r, reach));
	} else if (wave > 1.5) {
		vec2 q = abs(p);
		int far = int(reach / 16.0 + 0.5);
		float out_ = -99.0;
		for (int i = 0; i <= far; i++) {
			vec2 off = max(vec2(float(i), float(far - i)) * 16.0 - 8.0 - q, vec2(0.0));
			out_ = max(out_, -length(off));
		}
		float late = grow - round_;
		float lit = step(0.0, late) * (0.7 + 0.3 * smoothstep(0.16, 0.0, late) + 0.3 * step(1.0, grow));
		a = step(-0.8, out_) * max(flash, lit);
		a = max(a, (step(-2.6, out_) * 0.18 + step(-5.0, out_) * 0.1) * lit);
		a *= step(out_, -0.01);
	} else {
		float front = grow * reach;
		float n = hash2(vec2(floor(round_ * 130.0), 3.0)) * 0.6 + hash2(vec2(floor(round_ * 420.0), 9.0)) * 0.4;    // streaks that it leaves behind it
		float tail = (front - r) / (reach * (0.06 + 0.34 * n));
		a = step(0.0, tail) * max(ceil((1.0 - tail) * 4.0) * 0.115, 0.0);
		a = max(a, step(front - 2.0 * one, r) * step(r, front));
		a += floor(flash * (1.0 - grow) * (1.0 - grow) * 16.0 + 0.5) / 16.0 * step(r, reach);
	}
	return clamp(a, 0.0, 1.0);
}

void fragment() {
	if (look_dots > 1.5) {
		vec2 seen = (floor(by_look(flat_px(at)) * vec2(4.0, 2.0)) + 0.5) / vec2(4.0, 2.0);
		vec2 on = seen.x * look_turn + seen.y * vec2(-look_turn.y, look_turn.x) - mid;
		ALBEDO = hue * in_dots(on);
		ALPHA = there * step(length(on) / reach, wave > 1.5 ? 1.05 : 1.02);
	} else {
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
			a = step(-2.2, out_) * max(flash, lit);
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
}
