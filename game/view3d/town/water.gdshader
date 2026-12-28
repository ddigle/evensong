shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

#include "cam.gdshaderinc"
#include "river.gdshaderinc"
#include "moon.gdshaderinc"
#include "lip.gdshaderinc"
#include "fall_lip.gdshaderinc"
uniform float fall_x = -8.34;    // the fall's left end, units
uniform float edge_z = -5.52;    // the edge's own zero line
uniform sampler2D map : filter_linear, repeat_disable;    // R shore distance, G stone distance, B strokes more or less
uniform sampler2D strokes : filter_linear, repeat_enable;    // R lens, G its core, B dark ones, A soft tone
uniform sampler2D collars : filter_nearest, repeat_disable;
uniform sampler2D shallows : filter_linear, repeat_enable;    // R threads of light, G torn clouds, B sand
uniform vec4 map_box;    // x0, z0, width, depth: units
uniform sampler2D rows : filter_nearest, repeat_disable;    // a texel for each row of the map: R G the stream's middle (1/64 dot), B half its width
uniform sampler2D field : filter_linear, repeat_disable;    // R stillness (0 stream .. 1 pond), G under a bridge's near edge
uniform sampler2D mirror : filter_nearest, repeat_disable;    // what the still water mirrors, A how much
uniform float foot = -5.23;    // z where the fall lands: units
uniform float lip_z = -5.63;    // z where it leaves the upper stream
uniform ivec2 lip_at;    // where lipflow.png begins in the map
uniform float spring_z = -15.6;    // z where the spring lands
uniform vec3 shade = vec3(1.0);
uniform float night = 0.0;    // 1 = moonlight only
uniform float glow = 1.0;    // how strongly a low sun burns on the water
uniform int skip = 0;
uniform float day = 1.0;    // 1 high sun: foam and falls do not take a stone's shadow; 0 low sun: they do
uniform vec4 sky_low = vec4(0.0);    // the evening sky as it lies on calm water: its colour far from the sun, how much (0 by day and night)
uniform vec3 sky_warm = vec3(0.0);    // toward the sun
uniform vec3 far_light = vec3(0.0);    // the far points of light
uniform float far_much = 0.45;
varying vec3 wp;
float middle(float y) { vec4 v = texelFetch(rows, ivec2(clamp(int(floor(y - map_box.y * DOT)), 0, textureSize(rows, 0).x - 1), 0), 0) * 255.0; return floor((floor(v.r + 0.5) * 256.0 + floor(v.g + 0.5)) / 64.0 + map_box.x * DOT + 0.5); }
vec4 lie(vec2 p) { return textureLod(field, (p / DOT - map_box.xy) / map_box.zw, 0.0); }
vec3 evening(vec2 pw, float st, float t) {
	float drift = t * mix(9.0, 0.9, st);
	float sheet = nz(vec2(pw.x * 0.17 + 21.0, pw.y * 0.52 - drift * 0.5 + 60.0)).r + 0.30 * lie(pw).a;    // where the sheets lie together
	float slip_ = 5.0 * (nz(vec2(9.0 + t * 0.8, floor(pw.y) * 6.0 - drift)).g - 0.5), rowy = floor(pw.y + (1.0 - st) * 0.0045 * min((pw.x - middle(pw.y)) * (pw.x - middle(pw.y)), 1200.0)), l = nz(vec2((pw.x + slip_) * mix(0.80, 0.36, st) + 150.0, rowy * 1.5 - drift)).a + mix(0.42, 0.24, st) * (nz(vec2((pw.x + slip_) * 1.1 + 40.0, rowy * 3.9 - drift)).b - 0.5);
	float v = l + 0.85 * (sheet - 0.62), sunward = clamp(0.62 - (pw.x / DOT - map_box.x) / map_box.z * 0.75, 0.0, 1.0);
	vec4 mi = texelFetch(mirror, clamp(ivec2(floor(pw - map_box.xy * DOT)) + ivec2(int(slip_), 0), ivec2(0), textureSize(mirror, 0) - 1), 0);
	v -= 0.50 * mi.a * mix(0.4, 1.0, st);    // where trees hang in the water no sky shows
	v += mix(-0.22, 0.05, st);
	float band_ = floor(rowy / 3.0), cut_ = nz(vec2(pw.x * (0.22 + 0.5 * hash(vec2(band_, 3.0))) + 90.0 * hash(vec2(band_, 7.0)) + drift, band_ * 7.0)).r, few_ = nz(vec2(pw.x * 0.11 + 70.0, pw.y * 0.30 - drift * 0.3)).g;
	float on_ = step(0.9, st) * (1.0 - night); v -= on_ * (0.55 * smoothstep(0.54, 0.32, few_) + 0.42 * smoothstep(0.60, 0.44, cut_));
	float stem_ = nz(vec2((pw.x + 0.8 * slip_) * 1.9 + 11.0, pw.y * 0.12)).b * smoothstep(0.35, 0.65, nz(vec2(pw.x * 0.5 + 40.0, pw.y * 0.25)).r); v -= on_ * 0.75 * step(0.42, stem_);
	vec3 rose = mix(sky_low.rgb, sky_warm, 0.35 + 0.65 * sunward); rose = mix(mix(sky_low.rgb * vec3(1.05, 1.9, 1.25), rose, 0.22), rose, smoothstep(0.15, 0.8, st));    // running water keeps to pale blue strokes with a breath of rose, the still pond holds the whole colour
	return (v > mix(1.40, 1.17, st) ? mix(rose, sky_warm, 0.75) * 0.90 : v > 0.90 ? rose * 0.80 : v > 0.74 ? mix(sky_low.rgb, rose, 0.35) * 0.42 : v > 0.56 ? sky_low.rgb * 0.13 : vec3(0.0)) * sky_low.a * mix(0.85, 1.0, st);
}
varying vec3 sunny;    // what a low sun sees where it falls on the water, over what the shade sees
uniform vec4 lamps[14];    // where each lamp and candle beside the water hangs (world), how strong in this hour (0 = out); lights.json
varying float bare;    // how little a shadow counts here: foam, and the turf's own shadow on the shore line
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec4 place(vec2 p) {    // shore, stone: dots; strokes; -
	vec4 m = textureLod(map, (p / DOT - map_box.xy) / map_box.zw, 0.0);
	return vec4((m.r - 0.50196) * 127.5, m.g * 42.5, m.b, 0.0);
}
// a line one dot wide where a field crosses a level: its sign differs from the dot beside or below
float wave(vec2 p, float t, float mid, float fd) { float x = p.x - mid; return fd - 5.5 * (1.0 - exp(-x * x / 1100.0)) + (nz(p * vec2(0.55, 0.5) + vec2(17.0, -t * 3.0)).r - 0.5) * 17.0 - t * 9.0; }
// strokes: x how deep inside a leaf (0 rim .. 1 spine), y the same for its white heart. Cells of 34 x 12 dots ride on the stream; each may hold one leaf
vec2 leaves(vec2 p, float t, float mid, bool low, float much, float outer, float quiet, float own, float soft) {    // outer: more toward the sides, asked at the leaf's own middle, or a leaf would be cut off where the share falls
	vec2 cs = vec2(30.0, 10.0), q = vec2(p.x, p.y - t * 11.5), id0 = floor(q / cs), best = vec2(0.0);
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 id = id0 + vec2(float(i), float(j)); float a = hash(id + vec2(3.0, 71.0)), b = hash(id + vec2(41.0, 9.0)), c = hash(id + vec2(17.0, 131.0)), e = hash(id + vec2(97.0, 23.0));
		float per = 3.2 + 2.6 * b, turn = t / per + c * 7.0, k = floor(turn), f = turn - k, show = hash(id * 1.7 + vec2(k * 13.0, 5.0));
		float size = smoothstep(0.0, 0.30, f) * smoothstep(1.0, 0.45, f) * (0.80 + 0.20 * sin(t * 5.0 + a * 40.0)), big = hash(id + vec2(k * 5.0, 211.0));
		vec2 at = (id + vec2(0.15 + 0.7 * a, 0.2 + 0.6 * e)) * cs, h = q - at; float dx = at.x - mid;
		if (show > much + outer * smoothstep(9.0, 23.0, abs(dx)) - quiet * lie(vec2(at.x + own, at.y + t * 11.5)).r) { continue; }
		float half_ = (big < 0.55 ? mix(11.0, 23.0, big / 0.55) : mix(4.0, 11.0, (big - 0.55) / 0.45)) * (0.45 + 0.55 * size), thick = (big < 0.55 ? mix(3.6, 6.4, a) : mix(1.3, 2.9, a)) * (0.35 + 0.65 * size) * smoothstep(0.0, 0.25, size) * (low ? mix(0.48, 1.0, smoothstep(6.0, 20.0, abs(dx))) : 0.8);
		h.y += clamp(dx * (low ? 0.0095 : 0.0060), -0.26, 0.26) * h.x + 0.05 * (b - 0.5) * h.x - 0.010 * (c - 0.3) * h.x * h.x * 0.5;
		float u = h.x / half_, belly = c < 0.5 ? mix(-0.52, -0.15, c * 2.0) : mix(0.15, 0.52, c * 2.0 - 1.0); if (abs(u) >= 1.0) { continue; }
		float pr = u < belly ? (u + 1.0) / (1.0 + belly) : (1.0 - u) / (1.0 - belly); pr = sin(pow(pr, 0.8 + 0.45 * soft) * 1.5708) * (0.90 + 0.20 * hash(vec2(floor(p.x / 2.0) - floor(at.x), k + id.y)));
		float v = 1.0 - (abs(h.y + 0.2) + 0.28) / max(thick * pr * (h.y < 0.0 ? mix(0.55, 1.25, e) : mix(1.25, 0.55, e)), 0.01);
		if (v > 0.0) {
			best.x = max(best.x, v);
			if (b < 0.72) { float uh = (u - belly * 0.75) / mix(0.30, 0.62, a), ph = 1.0 - abs(uh); if (ph > 0.0) { best.y = max(best.y, 1.0 - (abs(h.y + mix(-0.30, 0.35, e) * thick) + 0.2) / max(thick * 0.56 * pow(ph, 0.55), 0.01)); } }
		}
	}
	return best;
}
bool cross0(float a, float b, float c) { return (a > 0.0) != (b > 0.0) || (a > 0.0) != (c > 0.0); }
float curl20(vec2 p, float fd, float t) { return 0.060 * fd + 2.7 * nz(vec2(p.x * 0.46 + 170.0, p.y * 1.00 - t * 5.0)).r + 0.22 * nz(vec2(p.x * 1.7 + 20.0, p.y * 2.6 - t * 7.0)).b; }
vec4 paint(vec2 raw, out vec3 gold) {
	float free = 0.0;
	vec2 p = floor(raw) + 0.5;
	vec4 m = place(p); vec4 fi = lie(p); vec2 pw = p; float own = middle(p.y);    // own: the stream's middle in this row; from here on x counts from it, so that everything follows the bends
	float still_ = fi.r; p.x -= own; raw.x -= own;
	float shore = m.x, stone = m.y, d = min(shore, stone + 2.0);
	float t = floor(town_clock * TICK) / TICK;
	bool low = wp.y < 0.5;
	float mid = 0.0, bow = (low ? 0.0058 : 0.0038) * min((p.x - mid) * (p.x - mid), 900.0);    // the strokes hang across the stream like a rope
	vec2 q = vec2(p.x, floor(p.y + bow) + 0.5 - t * 11.5);    // rides on the stream
	float fd = p.y - (low ? foot : spring_z) * DOT;    // dots below the fall's foot
// the body: deeper with the distance from the bank, brushed in broad soft patches
	vec4 n1 = nz(p * vec2(0.8, 1.3) + vec2(0.0, -t * 2.5)), n2 = nz(p * vec2(0.7, 2.2) + vec2(91.0, 37.0 - t * 5.0)), n3 = nz(q * vec2(0.62, 1.0) + vec2(31.0, t * 4.0));
	float deep = max(min(shore, stone * 0.8 + 9.0), 0.0) / 55.8, e = 0.62 * (1.0 - exp(-1.75 * deep * deep * 1.6 - 0.45 * deep)) + 0.05 * (nz(p * vec2(0.42, 0.30) + vec2(7.0, 90.0 - t * 2.0)).g - 0.5) * smoothstep(8.0, 26.0, d) + ((n1.r - 0.5) * 0.10 + (n2.a - 0.5) * 0.07) * (1.0 + still_) * smoothstep(0.0, 6.0, d);    // close by the edge of the deep water wanders more
	vec3 c = mix(hex(0x3f9ea8), hex(0x4aa5b2), smoothstep(0.0, 0.07, e));
	c = mix(c, hex(0x429ab1), smoothstep(0.07, 0.18, e));
	c = mix(c, hex(0x357c9c), smoothstep(0.18, 0.29, e));
	c = mix(c, mix(hex(0x337a9b), hex(0x296484), 0.6 * (1.0 - still_)), smoothstep(0.29, 0.44, e));
// the running water's own floor: a dark bed that wanders from side to side, broken level sheets of sky on it (as the pond has them, but ridden along by the stream)
	float runs = 1.0 - smoothstep(0.10, 0.60, still_), bed = 0.0;
	if (runs > 0.0) {
		float sway_ = 11.0 * (nz(vec2(9.0, p.y * 0.30 + 40.0)).r - 0.5) + 9.0 * (nz(vec2(p.x * 0.35 + 30.0, p.y * 0.55 - t * 1.5)).g - 0.5), across = abs(p.x + sway_) / max(texelFetch(rows, ivec2(clamp(int(floor(p.y - map_box.y * DOT)), 0, textureSize(rows, 0).x - 1), 0), 0).b * 255.0, 8.0);
		bed = runs * (1.0 - smoothstep(0.18, 0.72, across + 0.30 * (n1.g - 0.5) + 0.22 * (n2.a - 0.5))) * smoothstep(3.0, 14.0, stone);
		c = mix(c, hex(0x337fa8), 0.80 * smoothstep(0.10, 0.55, bed)); c = mix(c, hex(0x286d99), 0.80 * smoothstep(0.55, 0.95, bed));
		float gather = nz(vec2(p.x * 0.45 + 60.0, p.y * 0.42 - t * 3.0)).g, sk = nz(vec2(p.x * 0.40 + 13.0, (p.y + bow) * 2.7 - t * 13.0)).a + 0.22 * (nz(vec2(p.x * 1.2 + 90.0, p.y * 2.0 - t * 9.0)).b - 0.5) + 0.42 * (gather - 0.5);
		c = mix(c, sk > 0.98 ? hex(0x86cfdf) : sk > 0.86 ? hex(0x56abc8) : mix(c, hex(0x3f90b2), 0.7), runs * step(0.74, sk) * mix(0.70, 0.85, day) * smoothstep(5.0, 10.0, d));
	}
	float near = still_;
	c = mix(c, c * mix(vec3(0.48, 0.87, 0.97), vec3(0.48, 0.87, 0.94), 0.5), near);
	c = mix(c, hex(0x4f9aa4), 0.36 * near * smoothstep(20.0, 5.0, shore + 10.0 * (n1.r - 0.5)));    // the slow water at the banks close by: grey-green, lighter than the middle
// the pond: a green shallow rim, clear blue, a dark basin off its middle (field B); where nothing stands behind it the open sky lies on it in torn level sheets (field A)
	float pond = smoothstep(0.45, 0.95, still_);
	c = mix(c, c * vec3(0.52, 0.82, 0.83), still_ * (1.0 - pond));
	if (pond > 0.0) {
		float dp = fi.b + 0.16 * (n1.r - 0.5) + 0.10 * (n2.a - 0.5), sl = shore + 9.0 * (n1.g - 0.5) + 4.0 * (n2.a - 0.5);
		vec3 pc = mix(hex(0x2f86a0), hex(0x24708f), smoothstep(0.10, 0.40, dp)); pc = mix(pc, hex(0x1b5478), smoothstep(0.38, 0.62, dp)); pc = mix(pc, hex(0x164565), smoothstep(0.62, 0.88, dp));
		pc = mix(hex(0x62ab88), pc, smoothstep(3.0, 36.0, sl)); pc = mix(pc, hex(0x3c9180), 0.65 * smoothstep(42.0, 18.0, sl) * smoothstep(2.0, 12.0, sl));
		float sk = fi.a + 0.62 * (nz(vec2(pw.x * 0.42 + 13.0 + t * 0.5, pw.y * 1.5 - t * 1.0)).a - 0.5) + 0.20 * (nz(vec2(pw.x * 1.2 + 90.0, pw.y * 2.2 - t)).b - 0.5);
		pc = mix(pc, sk > 0.62 ? hex(0x8fcfdc) : sk > 0.46 ? hex(0x5fb0c8) : mix(pc, hex(0x4798b4), 0.6), step(0.34, sk) * mix(0.35, 0.80, day) * smoothstep(8.0, 16.0, sl));
		c = mix(c, pc, pond);
	}
// what stands on the bank hangs upside down in the still water: rows slip sideways, level gleams cut through it; the running stream breaks it to a tint
	ivec2 cell_ = ivec2(floor(pw - map_box.xy * DOT));
	vec2 slip = vec2(floor(mix(12.0 * (nz(vec2(pw.x * 0.22 + t * 1.6, pw.y * 3.1 - t * 2.0)).g - 0.5), 2.6 * sin(pw.y * 0.62 - t * 1.2 + 4.0 * nz(vec2(5.0, pw.y * 0.22)).r) + 3.4 * (nz(vec2(9.0 + t * 0.5, pw.y * 1.9 - t * 0.8)).g - 0.5), smoothstep(0.35, 0.8, still_)) + 0.5), 0.0);
	vec4 mi = texelFetch(mirror, clamp(cell_ + ivec2(slip), ivec2(0), textureSize(mirror, 0) - 1), 0);
	float gleam = smoothstep(0.60, 0.68, still_ > 0.5 ? nz(vec2(pw.x * 0.45 + 13.0, pw.y * 1.9 - t * 1.6)).a : nz(vec2(pw.x * 0.45 + 13.0, pw.y * 3.4 - t * 2.4)).a);
	float mir = mi.a * mix(0.42, 0.90, still_) * (1.0 - 0.75 * gleam) * step(0.0, shore); vec3 mirrored = pow(mi.rgb, vec3(2.2)) * mix(vec3(0.55, 0.75, 0.85), vec3(0.50, 0.70, 0.62), still_);
	c = mix(c, mirrored, mir);
	vec4 k = textureLod(strokes, q / vec2(256.0, 512.0), 0.0);
	float tone = textureLod(strokes, (q * vec2(1.0, 1.0) + vec2(40.0, 90.0)) / vec2(256.0, 512.0), 0.0).a;
	c *= 0.94 + 0.12 * smoothstep(0.35, 0.65, tone);
	c *= 0.97 + 0.06 * smoothstep(0.3, 0.7, nz(vec2(p.x * 2.6, p.y * 0.8 - t * 5.0) + 70.0).r);    // soft bands along the stream
	c *= 1.0 - 0.10 * step(0.25, k.b) * smoothstep(0.2, 0.36, e);
// the shallows: torn clouds of pale water with a little sand in them, and thin broken threads of light; the slow water at the bank carries them
	float near_bank = smoothstep(0.5, 2.0, d) * (1.0 - smoothstep(10.0, 25.0, d + 14.0 * (n1.g - 0.5)));
	vec4 sh = textureLod(shallows, (vec2(raw.x + 2.0 * (n1.r - 0.5), floor(raw.y) + 0.5 - t * 4.0)) / 256.0, 0.0), sn = texelFetch(shallows, ivec2(mod(floor(vec2(p.x + 40.0, p.y - t * 3.0)), 256.0)), 0);
	if ((skip & 4) != 0) { sn.r = 0.0; }
	if ((skip & 2) != 0) { sh.g = 0.0; }
	float cloud = sh.g * near_bank * smoothstep(2.0, 6.0, stone) * smoothstep(95.0, 120.0, low ? fd + 60.0 : 999.0);
	c = mix(c, mix(mix(hex(0x5cc0cc), hex(0x8fdede), smoothstep(0.45, 0.95, sh.g)), hex(0x55c4cc), 0.75 * near), mix(0.50, 0.42, day) * smoothstep(0.03, 0.45, cloud));
	c = mix(c, hex(0x9fb0a6), 0.36 * sh.b * smoothstep(0.0, 0.4, cloud) * (1.0 - 0.3 * near));
	c = mix(c, hex(0x9fdde2), mix(0.55, 0.42, day) * step(0.5, sn.r) * (1.0 - 0.7 * near) * step(1.0, d) * (1.0 - smoothstep(8.0, 17.0, d + 10.0 * (n1.b - 0.5))));
// close by, where the water lies calm: a few broad flat patches of sky
	if (near > 0.0 && (skip & 8) == 0) { float sky = leaves(p * 0.42 + vec2(300.0, 40.0), t * 0.42, mid * 0.42 + 300.0, low, 0.13, 0.0, 0.0, 0.0, 1.0).x; if (sky > 0.03 + 0.20 * nz(p * vec2(1.2, 3.0)).a) { c = mix(c, hex(0x63bccb), near * 0.46 * smoothstep(5.0, 11.0, d)); } }
// a shallow rim of sand along the slow lower stream and the pond: warm and pale at the bank, then wet and green, broad in some bays and gone at others, with a torn edge
	if (low && fd > 60.0) {
		float bay = nz(vec2(pw.x * 0.30 + 60.0, pw.y * 0.24 + 11.0)).r, rag = 5.0 * (nz(pw * vec2(1.3, 1.9) + 33.0).r - 0.5) + 2.6 * (nz(pw * vec2(3.1, 4.2) + 70.0).b - 0.5) + 0.8 * sin(t * 0.9 + pw.x * 0.09), rim = 3.5 + 17.0 * smoothstep(0.25, 0.85, bay) + rag;
		float in_ = 1.0 - smoothstep(rim * 0.55, rim, shore), deepr = 1.0 - smoothstep(rim, rim + 7.0, shore), grain = nz(pw * vec2(1.6, 2.4) + 9.0).b, come = smoothstep(60.0, 90.0, fd);
		c = mix(c, hex(0x5a9f98), 0.62 * deepr * come);
		c = mix(c, mix(hex(0x9aa07c), hex(0xc4b183), smoothstep(0.35, 0.75, grain)), 0.80 * in_ * come * step(0.3, rim));
		if (hash(floor(pw / vec2(2.0, 1.0)) + 5.0) > 0.955 && deepr > 0.5) { c = mix(c, hash(floor(pw / vec2(2.0, 1.0)) + 25.0) < 0.5 ? hex(0x5e7468) : hex(0xd9cba0), 0.65 * come); }    // pebbles on the bottom
	}
// strokes: each a leaf of its own that rides on the stream, grows, thins out and goes (leaves, above)
	float weak = smoothstep(0.32, 0.95, n3.r - (m.z - 0.5) * 2.2);
	vec2 lf = leaves(p, t, mid, low, 0.68 + 1.7 * (m.z - 0.5) + (low ? mix(0.14, -0.40, day) : mix(0.34, 0.10, day)), low ? mix(0.34, 0.52, day) : 0.0, 1.3, own, still_);
	if ((skip & 1) != 0) { lf = vec2(0.0); }
	if (!low) { float ed = lip_z * DOT - p.y; lf -= smoothstep(26.0, 8.0, ed) * 1.1; }    // they are drawn out into tongues before the edge
	if (lf.x > 0.0) { c = mix(c, mix(mix(hex(0x58b2c6), hex(0x79cbd6), step(0.30, lf.x)), hex(0x4fbac9), 0.75 * near), 0.90 - 0.15 * near); }
	if (lf.y > 0.0) { c = mix(mix(hex(0xb4e6e6), hex(0xf8fcf4), step(0.34, lf.y)), c, 0.86 * near); }
	if (still_ > 0.2) {
		float g1 = nz(vec2(pw.x * 0.55 + 71.0 + t * 0.8, pw.y * 2.9 + t * 1.1)).a, g2 = nz(vec2(pw.x * 0.35 + 5.0, pw.y * 0.5 - t * 1.0)).g;
		if (g1 > 1.02 - 0.24 * smoothstep(0.62, 0.95, g2) + 0.25 * (1.0 - still_) && d > 4.0) { c = mix(c, hex(0x7cc4d4), 0.50); }
		float grow = t * 2.4, rr = mod(stone - grow, 7.0), br1 = nz(pw * vec2(0.9, 1.3) + vec2(0.0, t * 2.0)).r;
		if (stone > 1.0 && stone < 17.0 && rr < 1.0 && br1 > 0.36 + 0.030 * stone) { c = mix(c, hex(0xa4dfe6), (0.80 - 0.035 * stone) * still_); }
	}
	if (low && still_ <= 0.45 && fd > 70.0 && stone > 1.5 && stone < 13.0) {
		vec2 e = vec2(place(pw + vec2(1.0, 0.0)).y - place(pw - vec2(1.0, 0.0)).y, place(pw + vec2(0.0, 1.0)).y - place(pw - vec2(0.0, 1.0)).y); float down = e.y / max(length(e), 0.01);    // 1 below the stone, -1 above it
		float rr = mod(stone * mix(1.25, 0.80, 0.5 + 0.5 * down) - t * 3.2, 5.0), br = nz(pw * vec2(1.1, 1.5) + vec2(20.0, -t * 4.0)).r;
		if (rr < 0.95 && br > 0.40 + 0.030 * stone - 0.12 * down) { c = mix(c, stone < 5.0 ? hex(0xc4eeee) : hex(0x9adbe0), 0.86 - 0.045 * stone); }
	}
	float lip = p.y - (low ? 1e5 : lip_z * DOT), lip_w = 0.0;
	if (!low && lip > -46.0) {
		vec3 lf = lip_flow(ivec2(cell_.x, min(cell_.y, lip_at.y + 62)) - lip_at); int cx = int(floor(pw.x - fall_x * DOT)); vec4 cb = col8(cx, 1);
		float to = edge_z * DOT + (cb.b - 128.0) / 4.0 - pw.y, th = crown8(float(cx) + 0.5, cb.a / 8.0, t);    // dots still to go to the edge
		c = mix(c, lip_glass(lf, t), smoothstep(30.0, 3.0, to) * 0.85);
		float bow = nz(vec2(lf.x * 0.80 + 33.0, lf.z * 2.3 + t * 26.0)).a + 0.34 * (nz(vec2(lf.x * 1.3 + 200.0, lf.z * 0.55 + t * 6.0)).g - 0.5) + 0.12 * smoothstep(1.05, 1.7, lf.y) - 0.10 * smoothstep(16.0, 44.0, to);
		if (to > 1.5) { c = bow > 1.00 ? hex(0xc4eeee) : bow > 0.90 ? hex(0x7cc8da) : c; }
		float rise = th * 0.55 + 2.2 * (nz(vec2(pw.x * 2.3, 40.0 + t * 2.0)).g - 0.5);    // the crown begins a few dots before the edge
		if (th > 0.5 && to < rise + 1.5) { c = to < rise ? hex(0xf6f9ee) : hex(0xb4e8ea); }
	}
// a low sun: dark water, brown in the middle, and many long bent strokes of mint with a white heart: they hang like ropes, steeper toward the sun's bank
	gold = mix(mix(hex(0x4a93b4), hex(0x3a6c9c), smoothstep(0.03, 0.20, e)), hex(0x3e5f70), smoothstep(0.18, 0.42, e));
	gold *= mix(vec3(1.0), vec3(0.62, 1.12, 1.18), smoothstep(0.55, 1.0, glow)) * (0.9 + 0.2 * smoothstep(0.35, 0.65, tone));
	if (day < 0.99) {
		float x = raw.x - mid, hang = 0.0085 * (x + 5.0) * (x + 5.0) * (1.0 - still_);
		vec2 l = vec2(raw.x, floor(raw.y + min(hang, 12.0)) + 0.5 - t * 10.0);
		vec4 g1 = textureLod(strokes, (l * vec2(0.62, 1.05) + vec2(60.0, 200.0)) / vec2(256.0, 512.0), 0.0), g2 = textureLod(strokes, (l * vec2(0.80, 1.30) + vec2(170.0, 20.0)) / vec2(256.0, 512.0), 0.0);
		float w = 0.35 * weak, u1 = g1.r - 0.03 - 0.2 * w - 0.45 * still_, u2 = g2.r - 0.08 - 0.3 * w - 0.45 * still_, u = max(u1, u2);
		gold = mix(gold, mix(vec3(0.050, 0.26, 1.15), vec3(0.085, 0.42, 1.7), smoothstep(0.10, 0.5, u)), 0.88 * smoothstep(0.0, 0.10, u));
		float heart = max(g1.g - 0.03, g2.g - 0.06) - 0.12 * w - 0.5 * still_;
		gold = mix(gold, mix(vec3(0.40, 0.78, 5.0), vec3(0.72, 0.92, 3.4), smoothstep(0.55, 1.0, glow)), smoothstep(0.0, 0.10, heart));    // more blue than white has: the shade below the stroke is dark
	}
// low sun on still water: the warm sky lies in it in long level patches; what stands on the bank stays dark in it
	if (day < 0.99 && still_ > 0.0) {
		float swell = smoothstep(0.38, 0.80, nz(vec2(pw.x * 0.40 + t * 0.6, pw.y * 0.60 - t * 0.5)).g), sky = nz(vec2(pw.x * 0.62 + 40.0, pw.y * 3.1 + t * 1.6)).a + 0.10 * (nz(vec2(pw.x * 1.9, pw.y * 4.0 - t * 3.0)).b - 0.5);
		gold = mix(gold, gold * vec3(0.60, 0.85, 1.25) + vec3(0.050, 0.055, 0.42) * swell, still_ * 0.8);
		float apart = mix(0.26, 0.34, night) * (1.0 - smoothstep(0.42, 0.80, nz(vec2(pw.x * 0.26 + 120.0, pw.y * 0.34 - t * 0.4)).r + 0.30 * fi.a * (1.0 - night)));    // the pale strokes lie together in a few places, between them the pond is dark and quiet
		gold = mix(gold, mix(vec3(0.30, 0.40, 1.60), vec3(0.14, 0.42, 1.30), night), still_ * 0.80 * step(0.95 + apart - 0.36 * swell, sky));
		gold = mix(gold, mix(vec3(0.95, 1.05, 1.90), vec3(0.30, 0.78, 1.60), night), still_ * 0.92 * step(1.10 + 0.03 * day + apart - 0.36 * swell, sky));
		gold = mix(gold, mirrored * vec3(0.9, 1.0, 1.6), mir);
	}
	vec3 was = c, open_ = c;
	float beat = nz(p * 2.6 + vec2(0.0, t * 9.0)).b;
	vec2 co = texelFetch(collars, cell_, 0).rg; float br0 = nz(p * 1.7 + vec2(31.0, t * 8.0)).g;
	if ((skip & 16) != 0) { co.r = 0.0; }
	if ((skip & 32) != 0) { co.g = 0.0; }
	if (near < 0.5 && co.g > 0.25 + 0.75 * nz(vec2(p.x * 1.2, p.y * 0.9 - t * 9.0) + 60.0).b) { c = mix(c, hex(0xa9e4e4), 0.66 - 0.36 * near); }
	if (co.r > mix(0.12 + 0.45 * br0, 0.04 + 0.16 * br0, near)) { c = mix(co.r > 0.42 + 0.50 * br0 ? hex(0xd2f4ea) : hex(0x9adbdc), hex(0x8fe6e0), 0.8 * near); }
	float dash = texelFetch(map, cell_, 0).a;
	dash *= step(0.40 + 0.12 * step(0.8, dash), nz(vec2(p.x * 0.5 + 9.0, p.y * 0.55 + t * 2.0)).g);
	float seen = (texelFetch(collars, cell_, 0).b - 0.5) * 25.0;
	if ((skip & 64) != 0 || seen < 7.0) { dash = 0.0; }
	if (dash > 0.2) { float br = step(0.35, nz(vec2(p.x * 0.8, p.y * 0.8 + t * 5.0) + 20.0).b); vec3 pale = mix(c, hex(0x9fe0e2), 0.55); c = dash > 0.8 ? mix(hex(0xc4eeee), hex(0xe4f8f2), br) : dash > 0.5 ? mix(pale, hex(0xb4e8ea), br) : pale; c = mix(c, hex(0x55bfcc), 0.7 * near); }
// below the fall: torn foam, then thin bowed lines that go downstream
	if (fd > -12.0 && fd < 90.0 && (skip & 128) == 0) {
		float w0 = wave(p, t, mid, fd), cell = 25.0, a0 = floor(w0 / cell);
		bool ln = a0 != floor(wave(p + vec2(1.0, 0.0), t, mid, fd) / cell) || a0 != floor(wave(p + vec2(0.0, 1.0), t, mid, fd + 1.0) / cell);
		if (ln && fd < 29.0 + mix(60.0, 33.0, day) * hash(vec2(a0, 3.0)) && nz(p * vec2(0.9, 0.6) + vec2(a0 * 37.0, -t * 5.0)).r > 0.42) { c = mix(c, hex(0xb4e6ea), 0.62); }
		float hangs = 0.0085 * min((p.x - mid) * (p.x - mid), 1300.0);
		vec4 f1 = nz(vec2(p.x * 0.9, p.y * 1.2 - town_clock * 7.0)), f2 = nz(vec2(p.x * 1.5 + 40.0, floor(p.y + hangs) * 2.1 - town_clock * 16.0)), f3 = nz(vec2(p.x * 0.62 + 90.0, p.y * 0.62 - town_clock * 4.0)), f4 = nz(vec2(p.x * 1.7 + 11.0, p.y * 2.2 - town_clock * 6.0));
		float side = smoothstep(62.0, 40.0, abs(p.x - mid));
		float edge = (low ? 7.0 : -46.0) + mix(1.0, 26.0 + 7.0 * day, side) + (f3.r - 0.5) * 24.0 + (f4.b - 0.5) * 12.0 - 5.0 * smoothstep(8.0, 30.0, p.x - mid) + 4.0 * smoothstep(5.0, 1.0, stone) + 15.0 * (nz(vec2(p.x * 0.85 + 60.0, floor(p.y + hangs) * 2.6 - town_clock * 10.0)).a - 0.55) + 9.0 * (nz(vec2(p.x * 2.9 + 30.0, floor(p.y + hangs) * 3.4 - town_clock * 12.0)).a - 0.5);
		float torn = smoothstep(edge + mix(24.0, 15.0, day) + (low ? 14.0 : 0.0), edge, fd), slash = f2.a + 0.45 * (f1.r - 0.5);
		if (torn > 0.02 && slash > 1.02 - torn * 0.58) { c = mix(c, hex(0x86ccd2), 0.6); }
		if (torn > 0.05 && slash > mix(1.20, 1.25, day) - torn * mix(0.58, 0.56, day)) { c = mix(c, hex(0xdcf7ed), 0.85); free = 1.0; }
		if (stone < 2.2 + 1.6 * (f4.g - 0.5) * 2.0 && torn > 0.02) { c = mix(c, hex(0xd8f6f0), 0.9); free = 0.9; }
		if (fd < edge) {
			free = 1.0; float in_ = smoothstep(edge - 17.0, edge, fd), n = 0.05 * day + 0.52 + mix(1.0, 0.80, day) * (foam_at(raw * vec2(0.8, 0.8), town_clock) - 0.5) - 0.02 - mix(0.30, 0.24, day) * in_ - 0.16 * (1.0 - day) + 0.34 * (nz(vec2(p.x * 1.25 + 70.0, floor(p.y + hangs) * 2.3 - town_clock * 12.0)).a - 0.5) * smoothstep(-2.0, 10.0, fd);
			float puff = nz(vec2(p.x * 0.95 + 140.0, floor(p.y + hangs) * 1.7 - town_clock * 8.0)).r + 0.30 * (f4.b - 0.5) + 0.22 * (f2.a - 0.5), gap = smoothstep(0.40, 0.10, puff) * smoothstep(-3.0, 9.0, fd) * (0.55 + 0.45 * in_);
			gap = max(gap, smoothstep(2.4, 3.4, stone + 1.2 * (f4.g - 0.5)) * smoothstep(8.5, 5.0, stone + 3.0 * (f1.r - 0.5)) * 0.9 * smoothstep(0.75, 0.45, f4.a));
			n -= 0.42 * gap;
			vec3 thin = mix(mix(open_, hex(0x4f9fbe), 0.55), hex(0x86ccd6), step(0.0, n + 0.06));
			c = mix(thin, foam_tone(n), step(0.10, n));
			if (fd > edge - 1.6 && f4.r > 0.36) { c = hex(0xe2f8f2); }    // the cloud's rim
			if (stone < 1.5 + f4.g && stone > 0.0) { c = f2.r > 0.35 ? hex(0xf2f8f0) : hex(0xb8ebea); }
		}
	}
	if (low && fd > -2.0 && fd < 62.0 && stone > 0.6) {
		float side = smoothstep(58.0, 34.0, abs(p.x - mid)), tk = floor(town_clock * 8.0) / 8.0;
		float v0 = curl20(p, fd, tk), v1 = curl20(p + vec2(1.0, 0.0), fd, tk), v2 = curl20(p + vec2(0.0, 1.0), fd + 1.0, tk), f_ = floor(v0);
		bool ln = f_ != floor(v1) || f_ != floor(v2); float brk = nz(p * vec2(0.8, 1.1) + vec2(230.0, -tk * 5.0)).g;
		if (free > 0.95 && fd > 2.0) {
			float hole = nz(vec2(p.x * 1.05 + 310.0, p.y * 1.9 - tk * 6.0)).r, rimh = nz(vec2((p.x + 1.0) * 1.05 + 310.0, (p.y + 1.0) * 1.9 - tk * 6.0)).r; float lim = 0.20 + 0.16 * smoothstep(2.0, 24.0, fd);
			if (hole < lim) { c = mix(c, hole < lim - 0.10 ? mix(open_, hex(0x3b86ac), 0.5) : hex(0x74c0d2), 0.85); } else if (rimh < lim || hole < lim + 0.05) { c = hex(0xf3f9f2); }
		} else if (ln && side * brk > 0.30 + 0.0055 * fd) { c = mix(c, fd < 34.0 ? hex(0xd9f5f0) : hex(0xa6e0e6), 0.88); free = max(free, 0.8); }
	}
	if (seen < 11.0 && stone > 0.5) {
		vec2 g = vec2(place(pw + vec2(2.0, 0.0)).x - place(pw - vec2(2.0, 0.0)).x, place(pw + vec2(0.0, 2.0)).x - place(pw - vec2(0.0, 2.0)).x); float off = g.y / max(length(g), 0.01);    // 1 = the land lies behind the water, -1 = before it
		float rag = 3.4 * (nz(pw * vec2(1.7, 1.3) + 12.0).r - 0.5) + 2.2 * (nz(pw * vec2(4.4, 2.0) + 51.0).b - 0.5), wide = mix(1.3, 3.4, smoothstep(-0.7, 0.6, off));
		c *= mix(vec3(0.34, 0.50, 0.56), vec3(1.0), smoothstep(wide * 0.35, wide * 1.35, seen + rag));
		float lap = 0.55 * sin(t * 0.8 + pw.x * 0.13 + pw.y * 0.17), at_ = seen - 1.0 - 0.6 * lap - 0.10 * rag, br_ = nz(vec2(pw.x * 1.5 + 15.0, pw.y * 1.5 + t * 1.2)).g, br2 = nz(vec2(pw.x * 0.55 + 90.0, pw.y * 0.55 - t * 0.5)).r;
		if (at_ > -0.55 && at_ < (br2 > 0.68 ? 1.3 : 0.5) && br_ > 0.41 && br2 > 0.36) { c = mix(c, mix(hex(0x9fe3e8), hex(0xe9fbf6), smoothstep(0.46, 0.62, br_)), mix(0.42, 0.90, day)); }
	}
// under a bridge's near edge: a dark band, a little deeper than its true shadow
	c *= mix(vec3(1.0), vec3(0.22, 0.42, 0.62), fi.g);
	gold = mix(gold, c * vec3(1.05, 0.98, 0.95), step(0.02, dot(abs(c - was), vec3(1.0))));    // foam, collars and shore lines: their own colour in the sun
	free = max(free, 0.6 * (1.0 - smoothstep(2.0, 9.0, shore)));
	free = max(free, 0.80 + 0.1 * (1.0 - smoothstep(3.0, 9.0, stone)));
	return vec4(c, free * day);
}
void fragment() {
	vec3 gold; vec4 c = paint(wp.xz * DOT, gold);
	sunny = mix(gold / max(c.rgb, vec3(0.004)) / shade * glow, vec3(1.0), day);
	bare = c.a;
	vec2 pw = floor(wp.xz * DOT) + 0.5; float tk = floor(town_clock * TICK) / TICK;
	float st = lie(pw).r, ride = tk * mix(15.0, 2.4, st), row_ = floor(6.0 * (nz(vec2(9.0 + tk * 1.5, pw.y * 5.3 - ride)).g - 0.5));
	float stroke = nz(vec2((pw.x + row_) * 1.35 + 31.0, pw.y * 3.3 - ride)).a + 0.34 * (nz(vec2(pw.x * 0.9 + 80.0, pw.y * 1.5 - ride * 0.7)).b - 0.5);
	vec2 cell2 = floor((pw - vec2(0.0, ride)) / vec2(4.0, 3.0)); float beat2 = hash(cell2 + 3.0); vec2 at2 = floor(vec2(hash(cell2 + 11.0), hash(cell2 + 29.0)) * vec2(4.0, 3.0)), in2 = floor(mod(pw - vec2(0.0, floor(ride)), vec2(4.0, 3.0)));
	float spark = in2 == at2 ? fract(beat2 * 7.0 + tk * (0.22 + 0.25 * beat2)) : 0.0;
	vec3 warm = vec3(0.0), eye = normalize(CAMERA_POSITION_WORLD - wp);
	for (int i = 0; i < 14; i++) { if (lamps[i].w > 0.0) {
		vec3 to = lamps[i].xyz - vec3((pw / DOT).x, wp.y, (pw / DOT).y); float far = length(to); if (far > 7.0) { continue; }
		vec3 h = to / far + eye; vec2 lean = h.xz / h.y; float a = exp(-lean.x * lean.x / mix(0.028, 0.0075, st) - lean.y * lean.y / mix(0.105, 0.052, st)) * smoothstep(7.0, 3.5, far) * min(lamps[i].w, 1.0); a = max(a, mix(0.46, 0.33, st) * lamps[i].w * exp(-dot(to.xz, to.xz) / 5.5)); float s = stroke - (1.10 - 0.78 * a);
		if (a > 0.05 && s > 0.0) { warm = max(warm, mix(vec3(0.42, 0.24, 0.12), vec3(0.86, 0.62, 0.34), smoothstep(0.0, 0.30, s)) * (0.12 + 0.62 * a) * lamps[i].w); }
		if (a > 0.035 && spark > mix(0.91, 0.955, st)) { warm = max(warm, vec3(0.86, 0.62, 0.36) * 0.42 * lamps[i].w); }
	} }
	if (night > 0.5 && st > 0.5 && spark > 0.955 && hash(cell2 + 61.0) < 0.05 && stroke > 0.40) { warm = max(warm, vec3(0.80, 0.58, 0.34) * 0.30 * step(0.001, lamps[0].w)); }    // far candles of the village: a few single dots on the pond
	c.rgb = daywhite(c.rgb, day);
	float zf = wp.z - (wp.y < 0.5 ? foot : spring_z), nigh = max(smoothstep(4.2, 1.6, zf) * step(-0.4, zf), wp.y > 0.5 ? smoothstep(lip_z - 1.0, lip_z - 0.2, wp.z) : 0.0);    // near a fall the water is white: it shines at night
	float own_ = cool * whiteness(c.rgb) * mix(0.95 * (1.0 - st), 1.0, nigh);
	if (sky_low.a > 0.0 && night < 0.5) { warm *= vec3(1.05, 0.82, 0.44); }    // in the evening haze a lamp's gold would turn khaki
	EMISSION = warm + moonlit(c.rgb) * own_ * 0.80;
	if (sky_low.a > 0.0 && place(pw).x > 3.0) { vec3 ev = evening(pw, st, tk); EMISSION += ev * (1.0 - own_) * (1.0 - smoothstep(0.05, 0.4, dot(warm, vec3(0.4)))) * (1.0 - 0.85 * lie(pw).g) * (1.0 - nigh); }
	float depth_ = -VERTEX.z;
	if (depth_ > (PLAY_DEEP + 12.5 * PLAY_SLOPE) && CAMERA_POSITION_WORLD.y < 21.0) {    // only for the play camera: from high up the whole stream is far and sharp

		vec2 cf = floor(pw / vec2(34.0, 46.0)), of = 4.0 + floor(vec2(hash(cf + 71.0), hash(cf + 133.0)) * vec2(26.0, 38.0)), df = abs(mod(pw, vec2(34.0, 46.0)) - of); float own2 = hash(cf + 7.0), tw = sin(town_clock * (0.7 + 0.9 * own2) + own2 * 40.0);
		if (own2 < far_much && dot(df, df) < 9.5 && place(pw).x > 5.0) { EMISSION += far_light * smoothstep(-0.2, 0.5, tw) * smoothstep((PLAY_DEEP + 12.5 * PLAY_SLOPE), (PLAY_DEEP + 16.0 * PLAY_SLOPE), depth_); }
	}
	ALBEDO = c.rgb * (1.0 - 0.92 * own_);
	ALBEDO *= 1.0 - 0.9 * smoothstep(0.03, 0.25, dot(warm, vec3(0.4)));    // a lamp's stroke keeps its gold
	lift = lifted(ALBEDO, day); ALBEDO *= lift * mix(shade * vec3(0.80, 1.12, 1.0), vec3(1.0), day);
	ALBEDO *= mix(vec3(1.0), vec3(1.05, 1.0, 0.80), night);    // the night sky is almost pure blue: water must not become its lamp
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	{ float y_ = 1.0; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (max(d, -1.0) + 1.0) / 4.0 * smoothstep(0.0, 0.2, d) * mix(ATTENUATION, 1.0, bare) * LIGHT_COLOR / PI / lift * (LIGHT_IS_DIRECTIONAL ? sunny : vec3(1.0));
}
