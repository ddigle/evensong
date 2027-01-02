// Bark, roots and the sawn top of a stump in the dots of the turned look: in the models' own picture a dot is four of those, and the roots had none at all, smooth as clay. By where a point
// is in the model (units; the stem stands round STEM). PROVISIONAL (by eye), all of it.
const vec2 STEM = vec2(0.0, -0.5);
const float STEM_WIDE = 0.42;    // beyond it are the roots
const float STEM_HIGH = 3.1;     // no higher: solid.gdshaderinc's TRUNK.w
// 0 .. 1, out of whole numbers, as town/cam.gdshaderinc's corner_: by the fraction of a great sine the same corner came out otherwise from the cell beside it, and not the same on every chip.
float bark_hash(ivec2 i) {
	uint x = uint(i.x + 32768) * 374761393u + uint(i.y + 32768) * 668265263u;
	x = (x ^ (x >> 13u)) * 1274126177u;
	return float((x ^ (x >> 16u)) & 0xffffffu) / 16777215.0;
}
float bark_soft(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(bark_hash(i), bark_hash(i + ivec2(1, 0)), f.x), mix(bark_hash(i + ivec2(0, 1)), bark_hash(i + 1), f.x), f.y);
}
// The rings of a sawn top, and three cracks from its middle.
vec3 sawn(vec3 c, vec2 q) {
	float r = length(q);
	float d = r * 64.0 + 2.2 * (bark_soft(q / max(r, 0.01) * 1.5 + 9.0) - 0.5);    // dots
	float tone = sin(d * 1.05 + 1.5 * bark_soft(q * 6.0 + 4.0)) > 0.35 ? 0.80 : 1.0;
	tone *= d < 5.0 ? 0.80 : d > 17.5 ? 1.12 : 1.0;
	tone *= 0.94 + 0.12 * bark_soft(q * 40.0);
	for (int i = 0; i < 3; i++) {
		float a = vec3(0.4, 2.5, 4.6)[i];
		vec2 way = vec2(cos(a), sin(a));
		float aside = abs(dot(q, vec2(-way.y, way.x)) * 64.0 + 1.2 * sin(r * 30.0 + a));
		tone = dot(q, way) > 0.02 && aside < 0.35 + r * 1.6 && r * 64.0 < vec3(21.0, 14.0, 17.0)[i] ? 0.42 : tone;
	}
	return mix(c, vec3(0.62, 0.36, 0.17), 0.75) * tone;
}
// Plates of bark with a furrow between each two, up the stem and out along the roots. No moss on it: a green dot there was a hole.
vec3 barked(vec3 c, vec3 at) {
	vec2 q = at.xz - STEM;
	float out_ = max(length(q) - STEM_WIDE, 0.0);
	float turn = atan(q.y, q.x) / 6.2831853 + 0.5;
	float up = (at.y + out_) * 64.0;    // dots
	float many_ = out_ > 0.0 ? 40.0 : 17.0;
	float col = turn * many_ + 0.38 * sin(up * 0.085 + 2.0 * sin(up * 0.031)) + 0.25 * bark_soft(vec2(up * 0.12, 7.0));
	int which = int(mod(floor(col), many_) + 0.5);
	float across = fract(col);
	float long_ = 24.0 + 30.0 * bark_hash(ivec2(which, 1));
	float row = up / long_ + 9.0 * bark_hash(ivec2(which, 2));
	float tone = 0.92 + 0.22 * bark_hash(ivec2(which, int(floor(row)) + 3));
	tone *= across < 0.36 ? 1.22 : across > 0.84 ? 0.80 : 1.0;
	tone *= fract(row) * long_ < 1.5 ? 0.78 : 1.0;
	tone = across < 0.17 ? 0.50 : tone;
	tone *= bark_hash(ivec2(floor(vec2(turn * 140.0, up)))) < 0.07 ? 0.80 : 1.0;
	return mix(c, vec3(0.150, 0.074, 0.044), out_ > 0.0 ? 0.8 : 0.65) * tone;
}
// What the colour `c` of a tree or its stump becomes at `at`, `n` the way it looks (both the model's own): its leaves, which may be as brown, keep theirs.
vec3 wood_of(vec3 c, vec3 at, vec3 n) {
	if (c.r < 1.2 * c.g || at.y > STEM_HIGH || at.y > 1.0 && length(at.xz - STEM) > 0.5) {
		return c;
	}
	return abs(n.y) > 0.9 && at.y > 0.5 && at.y < 0.8 ? sawn(c, at.xz - STEM) : barked(c, at);
}
