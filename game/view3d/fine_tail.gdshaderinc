// What one in the air leaves behind it (Stuck3D.Trail), by rule and dot for dot, with no picture of its own: a piercing arrow's flame and sparks, the holy
// light's gold, the streaks over what falls out of the sky. `d`: dots from its middle; `way`: which way it goes in the picture (radians); `flown`: how far it
// has come (dots). What it lets go of on its way stays where it was let go. Numbers PROVISIONAL (by eye).
const vec3 FLAME[5] = { vec3(1.000, 0.945, 0.769), vec3(0.984, 0.839, 0.369), vec3(0.973, 0.631, 0.008), vec3(0.894, 0.412, 0.110), vec3(0.659, 0.259, 0.047) };
const vec3 GOLD[5] = { vec3(1.000, 0.973, 0.894), vec3(0.984, 0.882, 0.475), vec3(0.965, 0.741, 0.075), vec3(0.800, 0.525, 0.188), vec3(0.569, 0.259, 0.027) };
const vec3 DUST[4] = { vec3(0.659, 0.643, 0.659), vec3(0.541, 0.525, 0.549), vec3(0.431, 0.416, 0.447), vec3(0.369, 0.357, 0.392) };

float by_chance(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// As light, of a colour as one picks it: less than all of it, or by day the pale of it and the gold would be one white.
vec4 lit(vec3 c) {
	return vec4(pow((c + 0.055) / 1.055, vec3(2.4)) * 0.72, 1.0);
}

vec4 burning(bool flame, float u, float v, float flown) {
	float start = flame ? 16.0 : 4.0;
	float far = min(flame ? 62.0 + 5.0 * sin(flown * 0.11) : 46.0 + 3.0 * sin(flown * 0.11), flown);    // no farther back than where it comes from
	float b = -u - start;
	float k = b / max(far, 1.0);
	if (k >= 0.0 && k < 1.0) {
		float half_wide = (flame ? 10.5 : 6.0) * (1.0 - pow(k, 1.5)) * min(1.0, 0.55 + b / 9.0)
				+ (flame ? 2.4 : 1.0) * k * sin(b * 0.42 - flown * 0.31 + (v > 0.0 ? 1.7 : 0.0));
		float off = abs(v - (flame ? 5.0 : 2.0) * k * sin(b * 0.13 - flown * 0.12));
		if (off <= half_wide) {
			float q = off / max(half_wide, 0.1) * 0.62 + k * 0.86;
			int tone = off > half_wide - 1.2 ? 4 : q < 0.24 ? 0 : q < 0.5 ? 1 : q < 0.92 ? 2 : 3;
			return lit(flame ? FLAME[tone] : GOLD[tone]);
		}
	}
	float step_far = flame ? 18.0 : 13.0;
	float n = floor((flown + u) / step_far);
	float at = (n + 0.25 + 0.5 * by_chance(n)) * step_far;
	float age = (flown - at) / (flame ? 88.0 : 76.0);
	if (at > 0.0 && age > 0.25 && age < 1.0) {
		float along = abs(flown + u - at);
		float across = abs(v - (by_chance(n + 7.3) - 0.5) * (flame ? 20.0 : 12.0) * (0.4 + age));
		float size = (flame ? 3.4 : 4.6) * (1.0 - age) + 0.4;
		if (flame && along + across <= size) {
			return lit(FLAME[along + across < size * 0.5 ? 1 : 2]);
		}
		if (!flame && min(along + across * 3.0, across + along * 3.0) <= size) {
			return lit(GOLD[along + across < 1.2 ? 0 : 1]);
		}
	}
	return vec4(0.0);
}

vec4 tail(int trail, vec2 d, float way, float flown) {
	vec2 to = vec2(cos(way), sin(way));
	float u = dot(d, to);
	float v = dot(d, vec2(-to.y, to.x));
	if (trail == 1 || trail == 2) {
		return burning(trail == 1, u, v, flown);
	}
	if (trail == 3) {    // an arrow's, from its feathers up
		float b = -u - 28.0;
		if (b >= 0.0 && b < 46.0 && abs(v) <= 1.9 - b / 29.0) {
			return lit(GOLD[b < 12.0 ? 0 : b < 26.0 ? 1 : 2]);
		}
		if (b >= 6.0 && b < 34.0 && abs(abs(v) - 5.0) <= 0.6) {
			return lit(GOLD[b < 20.0 ? 2 : 3]);
		}
	}
	if (trail == 4) {    // a rock's
		float b = -u - 19.0;
		if (b >= 0.0 && b < 17.0 && abs(abs(v) - 8.0) <= 0.9) {
			return lit(DUST[b < 9.0 ? 1 : 3]);
		}
		if (b >= 3.0 && b < 24.0 && abs(v) <= 0.9) {
			return lit(DUST[b < 13.0 ? 0 : 2]);
		}
	}
	return vec4(0.0);
}
