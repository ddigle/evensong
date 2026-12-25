// What the solids' shaders share (solid, burning): pixel textures kept crisp at any size, the wind, and the holes for whoever stands behind.
global uniform vec3 hero;
instance uniform float veils = 1.0;    // 0: too low to hide anyone, so no hole is made in it
instance uniform float thin = 1.0;    // a tree with an enemy behind it: how much of it is drawn

const float bayer[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

vec4 crisp(sampler2D tex, vec2 uv) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 px = uv * size;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	return textureLod(tex, px / size, 0.0);
}

// How far the wind moves point `v` of a model that stands on `at` to the side; `give`: how much it gives (UV2.x).
float sway(vec3 v, vec3 at, float give, float now) {
	float t = now * 1.25 - at.x * 0.35 - at.z * 0.2 - v.x * 0.5;
	float gust = 0.6 + 0.4 * sin(now * 0.31 - at.x * 0.06);
	return give * gust * (sin(t) + 0.35 * sin(t * 2.7 + v.y));
}

float grain_at(vec2 frag) {
	ivec2 b = ivec2(frag / 2.0) % 4;
	return (bayer[b.y * 4 + b.x] + 0.5) / 16.0;
}

// Whether the point `w` is left out so that the player behind it shows (from `cam`).
bool holed(vec3 w, vec3 cam, float grain) {
	if (veils < 0.5) {
		return false;
	}
	vec3 ray = hero - cam;
	float far = length(ray);
	ray /= far;
	vec3 q = w - cam;
	float along = dot(q, ray);
	float off = length(q - ray * along);
	return smoothstep(1.9, 1.05, off) * step(along, far - 0.9) * step(hero.y - 0.2, w.y) * 0.82 > grain;  // nothing lower than his waist
}
