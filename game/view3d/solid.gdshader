shader_type spatial;
render_mode cull_back, specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
#include "veins.gdshaderinc"
// Solids: pixel textures kept crisp at any size, wind, shining panes, and a hole where the player stands behind.
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
global uniform vec3 hero;
global uniform float shine;    // how bright windows and flames are
instance uniform vec3 tint = vec3(1.0);    // over 1: a hit's flash
instance uniform float veils = 1.0;    // 0: too low to hide anyone, so no hole is made in it
instance uniform float risen = 1.0;    // a felled tree on its way out: how much of it is there
instance uniform float veins = 0.0;    // 1: its violet parts are the second dungeon's corruption, which lives
instance uniform float thin = 1.0;    // a tree with an enemy behind it: how much of it is drawn

vec4 crisp(sampler2D tex, vec2 uv) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 px = uv * size;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	return textureLod(tex, px / size, 0.0);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.25 - at.x * 0.35 - at.z * 0.2 - VERTEX.x * 0.5;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 - at.x * 0.06);
	VERTEX.x += UV2.x * gust * (sin(t) + 0.35 * sin(t * 2.7 + VERTEX.y));
}

const float bayer[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

void fragment() {
	vec4 c = crisp(atlas, UV);
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ALBEDO = c.rgb * COLOR.r * tint * under_clouds(flat_px(w));
	EMISSION = c.rgb * (max(tint - 1.0, 0.0) + UV2.y * shine + zone_light(flat_px(w)) * COLOR.r);
	if (veins > 0.5) {
		vec2 px = floor(flat_px(w) + vec2(0.0, w.y * 32.0));    // up along the pillar
		EMISSION += vein_light(px, TIME) * vein_of(c.rgb) * 0.22;
	}
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ivec2 b = ivec2(FRAGCOORD.xy / 2.0) % 4;
	float grain = (bayer[b.y * 4 + b.x] + 0.5) / 16.0;
	if (grain > risen) {
		discard;
	}
	if (!IN_SHADOW_PASS && grain > thin) {
		discard;
	}
	if (!IN_SHADOW_PASS && veils > 0.5) {
		vec3 ray = hero - CAMERA_POSITION_WORLD;
		float far = length(ray);
		ray /= far;
		vec3 q = w - CAMERA_POSITION_WORLD;
		float along = dot(q, ray);
		float off = length(q - ray * along);
		float k = smoothstep(1.9, 1.05, off) * step(along, far - 0.9) * step(hero.y - 0.2, w.y) * 0.82;  // nothing lower than his waist
		if (k > grain) {
			discard;
		}
	}
}
