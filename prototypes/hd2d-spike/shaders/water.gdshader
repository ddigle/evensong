shader_type spatial;
render_mode specular_schlick_ggx, diffuse_lambert_wrap;
// The pond: ripples in whole px of the game, the bed seen near the bank.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 px = floor(at.xz * vec2(16.0, 10.0));
	float n = noise(px * vec2(0.09, 0.2) + vec2(TIME * 0.25, TIME * 0.12)) + noise(px * vec2(0.05, 0.13) - vec2(TIME * 0.18, 0.0));
	float wave = n * 0.5;
	float line = step(0.965, sin(px.y * 0.85 + noise(px * 0.07) * 8.0 + TIME * 0.8)) * step(0.55, noise(px * 0.11 + TIME * 0.1));
	vec3 deep = vec3(0.075, 0.16, 0.2);
	vec3 pale = vec3(0.21, 0.37, 0.4);
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float under = clamp((VERTEX.z - v.z / v.w) * 2.2, 0.0, 1.0);
	ALBEDO = mix(deep, pale, floor(wave * 5.0) / 5.0) + line * 0.35;
	float rim = step(under, 0.22);
	ALBEDO = mix(ALBEDO, vec3(0.75, 0.82, 0.76), rim * 0.6);
	NORMAL = normalize((VIEW_MATRIX * vec4((n - 1.0) * 0.12, 1.0, (wave - 0.5) * 0.12, 0.0)).xyz);
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
	ALPHA = mix(0.45, 0.93, under);
}
