// What one in the air leaves behind it (Stuck3D.Trail), by rule and dot for dot, with no picture of its own: a piercing arrow's flame and sparks, the holy
// light's gold, the streaks over what falls out of the sky, the root's slime, and the wisp of an arrow whose bow has an element on it. `d`: dots from its middle; `way`: which way it goes in the picture (radians); `flown`: how far it
// has come (dots). What it lets go of on its way stays where it was let go. Numbers PROVISIONAL (by eye).
const vec3 FLAME[5] = { vec3(1.000, 0.945, 0.769), vec3(0.984, 0.839, 0.369), vec3(0.973, 0.631, 0.008), vec3(0.894, 0.412, 0.110), vec3(0.659, 0.259, 0.047) };
const vec3 GOLD[5] = { vec3(1.000, 0.973, 0.894), vec3(0.984, 0.882, 0.475), vec3(0.965, 0.741, 0.075), vec3(0.800, 0.525, 0.188), vec3(0.569, 0.259, 0.027) };
const vec3 DUST[4] = { vec3(0.659, 0.643, 0.659), vec3(0.541, 0.525, 0.549), vec3(0.431, 0.416, 0.447), vec3(0.369, 0.357, 0.392) };

const vec3 SLIME[5] = { vec3(0.886, 0.910, 0.502), vec3(0.690, 0.769, 0.282), vec3(0.471, 0.573, 0.196), vec3(0.290, 0.384, 0.149), vec3(0.118, 0.165, 0.078) };

const float CLOT = 1.4;

// The leader's fire, which is the heretics' own red (Stuck3D.BLAZES: as if it were a fourth of what a weapon may have on it).
const vec3 BLAZE[5] = { vec3(1.000, 0.863, 0.541), vec3(1.000, 0.627, 0.243), vec3(0.957, 0.439, 0.110), vec3(0.808, 0.227, 0.102), vec3(0.478, 0.102, 0.086) };
const int BLAZES = 3;

// What is on the weapon that let it go, by Element.ALL (fire, ice, earth): the palest, its colour (Feel.SPARK_ELEMENT), the dark of it. The fire's dark is no
// red: that is the foes'.
const vec3 CHARMS[9] = {
	vec3(1.000, 0.840, 0.550), vec3(1.000, 0.500, 0.180), vec3(0.830, 0.380, 0.100),
	vec3(0.900, 0.980, 1.000), vec3(0.500, 0.820, 1.000), vec3(0.220, 0.470, 0.780),
	vec3(0.920, 0.970, 0.660), vec3(0.720, 0.860, 0.360), vec3(0.420, 0.550, 0.180) };
const float CHARMED_FROM = 0.42;    // of the holy light's tail: nearer to it, it is its own gold

float by_chance(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// As light, of a colour as one picks it: less than all of it, or by day the pale of it and the gold would be one white.
vec4 lit(vec3 c) {
	return vec4(pow((c + 0.055) / 1.055, vec3(2.4)) * 0.72, 1.0);
}

// `charm`: which of CHARMS has the far part of it (-1: none).
vec4 burning(bool flame, int charm, float u, float v, float flown) {
	float start = charm == BLAZES ? 6.0 : flame ? 16.0 : 4.0;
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
			if (charm == BLAZES) {
				return lit(BLAZE[tone]);
			}
			if (charm >= 0 && k > CHARMED_FROM) {
				return lit(CHARMS[charm * 3 + (tone > 2 ? 2 : 1)]);
			}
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
			int pale = along + across < size * 0.5 ? 1 : 2;
			return lit(charm == BLAZES ? BLAZE[pale] : FLAME[pale]);
		}
		if (!flame && min(along + across * 3.0, across + along * 3.0) <= size) {
			return lit(charm >= 0 ? CHARMS[charm * 3 + (along + across < 1.2 ? 0 : 1)] : GOLD[along + across < 1.2 ? 0 : 1]);
		}
	}
	return vec4(0.0);
}

// An arrow's whose bow has `charm` on it: short and thin behind its feathers, far less than the piercing one's fire, and what comes off it: sparks, stars of ice, grains.
vec4 wisp(int charm, float u, float v, float flown) {
	float b = -u - 30.0;
	float far = min(26.0 + 3.0 * sin(flown * 0.11), flown - 30.0);
	float k = b / max(far, 1.0);
	if (k >= 0.0 && k < 1.0 && far > 1.0) {
		float half_wide = 2.3 * (1.0 - pow(k, 1.5)) + 0.35;
		float off = abs(v - 1.6 * k * sin(b * 0.16 - flown * 0.12));
		if (off <= half_wide) {
			return lit(CHARMS[charm * 3 + (k < 0.22 && off < half_wide * 0.6 ? 0 : k < 0.66 ? 1 : 2)]);
		}
	}
	float n = floor((flown + u) / 17.0);
	float at = (n + 0.25 + 0.5 * by_chance(n)) * 17.0;
	float age = (flown - at - 31.0) / 46.0;
	if (at > 0.0 && age > 0.05 && age < 1.0) {
		float along = abs(flown + u - at);
		float across = abs(v - (by_chance(n + 7.3) - 0.5) * 16.0 * (0.3 + age));
		float size = 4.8 * (1.0 - age) + 0.6;
		bool on = charm == 0 ? along + across <= size : charm == 1 ? min(along + across * 3.0, across + along * 3.0) <= size * 1.35 : max(along, across) <= size * 0.55;
		if (on) {
			return lit(CHARMS[charm * 3 + (along + across < size * 0.4 ? 0 : 1)]);
		}
	}
	return vec4(0.0);
}

// Three strings of it that run together at the clot and tear off one after another, with a dark line round them, and drops on their way down.
vec4 slime(float u, float v, float flown, vec2 d, vec2 to) {
	float b = -u - 8.0;
	int tone = -1;
	float edge = 9.0;
	for (int i = 0; i < 3; i++) {
		float far = min((i == 0 ? 36.0 : 25.0) + 5.0 * sin(flown * 0.09 + float(i) * 2.1), flown);
		float k = b / max(far, 1.0);
		if (k < 0.0 || k > 1.05) {
			continue;
		}
		float mid = float(i == 0 ? 0 : i * 2 - 3) * 6.0 * (1.0 - 0.55 * k) + 2.4 * k * sin(b * 0.21 - flown * 0.17 + float(i) * 1.9);
		float wide = (i == 0 ? 5.6 : 3.6) * (1.0 - pow(k, 1.6)) * (1.0 + 0.24 * sin(b * 0.5 - flown * 0.2 + float(i)));
		edge = min(edge, abs(v - mid) - wide);
		if (abs(v - mid) <= wide) {
			tone = max(tone, k < 0.3 && abs(v - mid) < wide * 0.4 ? 3 : abs(v - mid) < wide * 0.55 ? 2 : 1);    // 3: the palest
		}
	}
	if (tone > 0) {
		return lit(SLIME[4 - tone]);
	}
	for (int i = -2; i < 2; i++) {    // what it let go of falls where it was let go: past two more of these, where it flies down the picture
		float n = floor((flown + u) / 21.0) + float(i);
		float at = (n + 0.2 + 0.6 * by_chance(n)) * 21.0;
		float age = (flown - at - 14.0) / 60.0;
		if (at > 0.0 && age > 0.0 && age < 1.0) {
			vec2 off = d - (to * (at - flown) + vec2(0.0, 34.0 * age * age));
			float size = 2.8 * (1.0 - 0.6 * age) * (0.6 + 0.6 * by_chance(n + 3.1));
			float r = length(off * vec2(1.0, 0.8));
			if (r <= size) {
				return lit(SLIME[off.x + off.y < -size * 0.3 ? 1 : 2]);
			}
			if (r <= size + 1.0) {
				return lit(SLIME[4]);
			}
		}
	}
	return edge <= 1.0 ? lit(SLIME[4]) : vec4(0.0);
}

// `what`: Stuck3D.Trail, and CHARMED times one more than the element's place in Element.ALL.
vec4 tail(int what, vec2 d, float way, float flown) {
	int trail = what % 8;
	int charm = what / 8 - 1;
	vec2 to = vec2(cos(way), sin(way));
	float u = dot(d, to);
	float v = dot(d, vec2(-to.y, to.x));
	if (trail == 1 || trail == 2) {
		return burning(trail == 1, charm, u, v, flown);
	}
	if (trail == 6) {
		return wisp(charm, u, v, flown);
	}
	if (trail == 5) {
		return slime(u, v, flown, d, to);
	}
	if (trail == 7) {    // what the saint throws is so much larger than what a root spits, and of the same stuff
		return slime(u / CLOT, v / CLOT, flown / CLOT, d / CLOT, to);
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
