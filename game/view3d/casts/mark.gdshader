shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://view3d/casts/ceiling.gdshaderinc"
#include "res://view3d/zone.gdshaderinc"
#include "res://view3d/by_look.gdshaderinc"
// Casts3D: light drawn on the ground in the ground's own px. Its reach is measured as the rules do, in the flat map's px, so a circle's edge is
// where the skill's is. mid: the middle in the world (units).
instance uniform vec3 mid;
instance uniform vec3 hue = vec3(1.0);
instance uniform float reach = 3.0;    // units (16 px)
instance uniform float grow = 1.0;     // 0..1; of the place a skill is aimed at: how much of its light the inside keeps
instance uniform float there = 1.0;
instance uniform float turn = 0.0;
instance uniform float points = 9.0;   // of the star; of a shock ring, the shards it breaks into (0: it is whole)
instance uniform int kind = 0;         // 0 a magic circle, 1 a shock ring, 2 cracks, 3 a pool of light, 4 a sun wheel, 5 the place a skill is aimed at
instance uniform vec2 along = vec2(0.0);    // from its one end to the other (units of the flat map): a strip as wide as its reach, round `mid`
instance uniform float cut = 1000.0;    // of a strip: how far past `mid` it goes, along that
instance uniform float hot = 0.0;    // of a whole shock ring: as white as the picture gets, so far out (CastFx.lands)
varying vec3 at;

float bayer_of(ivec2 b) {
	return bayer[b.y * 4 + b.x];
}
float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
vec2 hash22(vec2 p) {
	return vec2(hash2(p), hash2(p + 17.3));
}
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float line(float d, float w) {
	return step(abs(d), w);
}
float star(vec2 p, float n, float skip, float r, float w) {
	float best = 0.0;
	for (float i = 0.0; i < n; i += 1.0) {
		float a = 6.28318 * i / n + turn;
		float b = 6.28318 * (i + skip) / n + turn;
		vec2 u = vec2(cos(a), sin(a)) * r;
		vec2 v = vec2(cos(b), sin(b)) * r;
		vec2 d = v - u;
		float t = clamp(dot(p - u, d) / dot(d, d), 0.0, 1.0);
		best = max(best, line(length(p - u - d * t), w) * step(t, grow * 1.6));
	}
	return best;
}
void fragment() {
	vec2 px = (floor(flat_px(at) * look_dots) + 0.5) / look_dots;
	vec2 p = (px - flat_px(mid)) / 16.0;
	float len = length(along);
	float ahead = len > 0.0 ? dot(p, along) / len : 0.0;
	float r = length(p - (len > 0.0 ? along / len * clamp(ahead, -len * 0.5, len * 0.5) : vec2(0.0))) / reach;
	float ang = atan(p.y, p.x);
	float thin = look_dots > 1.0 ? 0.6 : 1.0;    // a line two px wide is eight dots
	float one = 0.045 / reach * thin;
	float a = 0.0;
	float dim = 1.0;    // after the dots are set, or a faint light were fewer of them, as bright
	if (kind == 0 || kind == 4) {
		float sweep = step(fract(ang / 6.28318 + 0.25), grow * 1.02);
		a = max(a, line(r - 0.97, one * 1.3) * sweep);
		a = max(a, line(r - 0.76, one * 0.8) * sweep);
		a = max(a, 0.7 * line(r - 0.36, one * 0.8) * step(0.4, grow));
		float n = 27.0;    // letters between the rings
		float c = fract((ang - turn * 0.5) / 6.28318) * n;
		vec2 g = vec2(floor(fract(c) * 7.0), floor((r - 0.79) / 0.15 * 6.0));
		float mirrored = min(g.x, 6.0 - g.x);
		float ink = step(0.5, hash2(vec2(mirrored, g.y) + floor(c) * 7.7)) * step(1.0, mirrored) * step(0.0, g.y) * step(g.y, 5.0);
		a = max(a, ink * step(floor(c) / n, grow));
		if (kind == 0) {
			a = max(a, star(p, points, floor(points / 2.0), reach * 0.75, 0.05 * thin));
		} else {
			float rays = step(0.5, fract(ang / 6.28318 * 18.0 + turn)) * step(0.4, r) * step(r, 0.4 + 0.33 * grow * (0.6 + 0.4 * step(0.5, fract(ang / 6.28318 * 9.0 + turn * 0.5))));
			a = max(a, rays * 0.8);
		}
		a = max(a, 0.16 * step(r, 0.97) * grow);
	} else if (kind == 1 && points > 0.5) {
		// Spearheads flying outward, no two alike and none touching the next: even teeth, or a whole ring torn at its edge, were a flower.
		float k = ang / 6.28318 * points;
		float c = floor(k);
		float beside = abs(k - c - 0.5 - 0.3 * (hash2(vec2(c, 2.0)) - 0.5)) * 2.0;
		float size = (0.22 + 0.42 * pow(hash2(vec2(c, 5.0)), 1.5)) * (0.6 + 0.4 * grow) * grow;
		float tip = grow * (1.0 - 0.14 * hash2(vec2(c, 8.0)) * mod(c, 2.0));    // every other one goes all the way
		float t = (tip - r) / max(size, 0.001);
		float wide = 0.78 * (t < 0.62 ? t / 0.62 : (1.0 - t) / 0.38);
		a = step(0.0, t) * step(t, 1.0) * step(beside, wide) * (1.15 - 0.55 * clamp(t, 0.0, 1.0));
	} else if (kind == 1) {
		float n = hash2(vec2(floor(ang * 14.0), 3.0)) * 0.5 + hash2(vec2(floor(ang * 41.0), 9.0)) * 0.5;
		float edge = grow;
		float back = 0.16 + 0.22 * n;
		a = step(r, edge) * smoothstep(edge - back, edge, r);
	} else if (kind == 2) {
		vec2 q = p * max(1.15, 2.6 / reach);    // a small one has cracks too
		vec2 cell = floor(q);
		float f1 = 9.0;
		float f2 = 9.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 o = cell + vec2(float(x), float(y));
				float d = length(o + hash22(o + floor(mid.xz)) - q);
				if (d < f1) { f2 = f1; f1 = d; } else if (d < f2) { f2 = d; }
			}
		}
		float rough = hash2(floor(vec2(ang * 5.0, 1.0)));
		float far = grow * (0.55 + 0.45 * rough);
		a = step(f2 - f1, 0.085 * (1.15 - r)) * step(r, far) * (1.25 - r);
		a += 0.10 * smoothstep(far, 0.0, r);
	} else if (kind == 5) {
		a = max(line(r - 0.97, one * 1.3), 0.7 * line(ahead - cut + 0.04, 0.045) * step(r, 0.97));
		dim = a > 0.5 ? 1.0 : grow;
		a = max(a, 0.2 * step(r, 0.97)) * step(ahead, cut);
	} else {
		a = pow(max(1.0 - r, 0.0), 1.6) * grow;
	}
	ivec2 b = ivec2(abs(px) * look_grains()) % 4;
	a = floor(clamp(a, 0.0, 1.6) * 6.0 + (bayer_of(b) + 0.5) / 16.0) / 6.0 * dim;
	ALBEDO = held(hue * a * there * step(r, 1.02));
	ALPHA = gives_way(ALBEDO);
	if (hot > 0.0 && r + (bayer_of(b) / 16.0 - 0.5) * 0.12 < min(hot, grow)) {
		ALBEDO = vec3(1.0);
		ALPHA = 1.0;
	}
}
