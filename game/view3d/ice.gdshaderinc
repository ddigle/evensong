// The ice on the village's water (DustView), in whole px `px` of the game: floes with cracks between, broken off where the water goes on.
// PROVISIONAL (by eye): the floes' size.

float ice_hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// A slow wave (0..1) along an edge, `wide` px from one of its own numbers to the next.
float ice_wave(float along, float wide, float which) {
	float at = along / wide;
	return mix(ice_hash(vec2(floor(at), which)), ice_hash(vec2(floor(at) + 1.0, which)), smoothstep(0.0, 1.0, fract(at)));
}

// How far (px) the ice is broken off at `along` an edge (its line `which`): it winds, with crumbs of 2 px. At most 7.
float ice_bite(float along, float which) {
	return floor(4.4 * smoothstep(0.15, 0.85, ice_wave(along, 13.0, which)) + 2.0 * ice_wave(along, 5.0, which + 0.7) + 1.3 * ice_hash(vec2(floor(along / 2.0), which + 0.5)));
}

// How many px there are from `px` to where its tile's ice breaks off, per side (north, east, south, west); under 0: gone. `open` 1: water beyond that side.
vec4 ice_ends(vec2 px, vec4 open) {
	vec2 of = mod(px, 16.0);
	vec2 tile = floor(px / 16.0);
	vec4 edge = vec4(of.y, 15.0 - of.x, 15.0 - of.y, of.x) - vec4(ice_bite(px.x, tile.y), ice_bite(px.y, tile.x + 1.25), ice_bite(px.x, tile.y + 1.0), ice_bite(px.y, tile.x + 0.25));
	return mix(vec4(99.0), edge, open);
}

// x: its floe's own number (0..1), y: 1 on the crack beside it.
vec2 ice_floe(vec2 px) {
	vec2 p = px / vec2(19.0, 12.0);
	float one = 9.0;
	float two = 9.0;
	vec2 whose = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = floor(p) + vec2(float(i), float(j));
			float d = distance(p, c + 0.15 + 0.7 * vec2(ice_hash(c), ice_hash(c + 71.0)));
			if (d < one) {
				two = one;
				one = d;
				whose = c;
			} else {
				two = min(two, d);
			}
		}
	}
	return vec2(ice_hash(whose + 7.0), step(two - one, 0.055));
}
