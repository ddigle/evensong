// The second dungeon's corruption moves: light creeps along the thin violet lines of its pictures (the corrupted floor, the roots on a pillar), the rest
// of them stays dark. PROVISIONAL (by eye): how fast, how long, how bright.
float vein_of(vec3 c) {    // how much of a vein colour `c` (linear) is: red and blue over green, the brighter the more
	return smoothstep(0.022, 0.1, min(c.r, c.b * 0.8) - c.g) * step(c.r, c.b * 1.05);
}

float vein_hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float vein_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(vein_hash(i), vein_hash(i + vec2(1.0, 0.0)), f.x), mix(vein_hash(i + vec2(0.0, 1.0)), vein_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// The light in px `px`: a front that runs on with a long tail behind it, bent so that no two patches beat together.
vec3 vein_light(vec2 px, float t) {
	float w = fract((px.x * 0.6 + px.y) * 0.011 + vein_noise(px * 0.035) * 1.7 - t * 0.2);
	float run = pow(w, 7.0) * smoothstep(1.0, 0.96, w);
	return vec3(0.62, 0.2, 0.95) * (0.05 + 1.15 * run);
}
