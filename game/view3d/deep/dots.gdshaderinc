// Shared by the wide dungeons' shaders (dots.gdshaderinc).
vec4 crisp(sampler2D tex, vec2 uv) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 px = uv * size;
	vec2 w = max(fwidth(px), vec2(1e-5));
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / w, -0.5, 0.5);
	return textureLod(tex, px / size, max(0.5 * (log2(max(w.x, 1.0)) + log2(max(w.y, 1.0))), 0.0));
}
// a dot's own way (x along the wall, y up or north, z out) on a face looking along n
vec3 way(vec3 d, vec3 n, float much) {
	vec3 t = abs(n.y) > 0.5 || abs(n.z) > abs(n.x) ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 b = abs(n.y) > 0.5 ? vec3(0.0, 0.0, -1.0) : vec3(0.0, 1.0, 0.0);
	return normalize(n * max(d.z, 0.2) + (t * d.x + b * d.y) * much);
}
#include "res://view3d/deep/fire.gdshaderinc"
void light() {
	float d = dot(NORMAL, LIGHT);
	vec3 l = LIGHT_IS_DIRECTIONAL ? ATTENUATION * LIGHT_COLOR / PI : fire(LIGHT_COLOR, ATTENUATION);
	DIFFUSE_LIGHT += clamp(d * 0.9 + 0.1, 0.0, 1.0) * smoothstep(-0.05, 0.1, d) * l / (1.0 + cap * max(l.r, max(l.g, l.b)));
}
