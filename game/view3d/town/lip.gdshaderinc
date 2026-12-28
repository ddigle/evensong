#ifndef TOWN_LIP
#define TOWN_LIP
uniform sampler2D lipflow : filter_nearest, repeat_disable;    // R G which line of the stream (1/64 dot), B how fast (64 = as upstream), A 0 = stone, else 1 + 3 x the time left to the edge
vec3 lip_flow(ivec2 i) { vec4 v = texelFetch(lipflow, clamp(i, ivec2(0), textureSize(lipflow, 0) - 1), 0); return vec3((floor(v.r * 255.0 + 0.5) * 256.0 + floor(v.g * 255.0 + 0.5)) / 64.0, v.b * 255.0 / 64.0, (v.a * 255.0 - 1.0) / 3.0); }
// the dark smooth water at the edge itself, the same on both sides of it, so that no step shows there
vec3 lip_glass(vec3 f, float t) { return mix(hex(0x30759a), hex(0x3a88aa), smoothstep(0.30, 0.80, nz(vec2(f.x * 1.5 + 20.0, 260.0 + t * 0.7)).r)); }
// how white: f = lip_flow; to = dots still to go to the edge, less than 0 = already over it. 0 dark glass .. 1 cream
float lip_white(vec3 f, float to, float t) {
	float group = nz(vec2(f.x * 0.95 + 77.0, 220.0 + t * 0.4)).r;    // where a group stands and where the water goes over dark and smooth
	float own = nz(vec2(f.x * 3.1 + 11.0, 40.0 + t * 0.9)).r, second = nz(vec2(f.x * 6.4 + 90.0, 140.0 + t * 1.3)).g, wide = nz(vec2(f.x * 1.1 + 160.0, 200.0 + t * 0.5)).r;    // broad strands and slim ones in them, some places livelier
	float s = own * 0.44 + second * 0.54 + wide * 0.16 + 0.10 * smoothstep(1.05, 1.6, f.y) + 0.46 * (group - 0.55);    // squeezed water breaks first
	float run = nz(vec2(f.x * 3.1 + 50.0, -to * 0.55 - t * 21.0)).b, fine = nz(vec2(f.x * 6.0 + 7.0, -to * 0.8 - t * 30.0)).g;    // pieces that run toward the edge
	float arch = 0.70 * nz(vec2(f.x * 1.15 + 120.0, 300.0 + t * 0.45)).g + 0.42 * nz(vec2(f.x * 0.50 + 20.0, 330.0 + t * 0.3)).r, crown = smoothstep(0.24, 0.98, arch + 0.12 * smoothstep(1.05, 1.6, f.y));
	float first = mix(-22.0, 6.5, pow(crown, 0.72)) + 1.6 * (second - 0.5), gone = first - to;    // dots since it broke
	if (gone < 0.0 && to < 0.0) { return 0.0; }
	float body = (1.0 - smoothstep(0.35, 1.0, gone / (9.0 + 9.0 * second + 40.0 * smoothstep(0.52, 0.95, s)))) * step(0.0, gone);
	float strandy = smoothstep(2.0, 11.0, gone);    // whole at the shoulder, it parts into strands farther down
	float w = body * mix(0.43 + 0.66 * (own - 0.5) + 0.34 * (second - 0.5), 0.04 + 0.98 * smoothstep(0.33, 0.60, s), strandy) + (0.42 * (run - 0.5) + 0.26 * (fine - 0.5)) * smoothstep(0.02, 0.30, body) * (0.35 + 0.65 * strandy);
	float lane = f.x / 5.0 + 0.55 * sin(f.x * 0.43) + 0.30 * sin(f.x * 0.17 + 2.0), id = floor(lane), u = lane - id, most = fract(sin(id * 12.99 + 4.0) * 437.6);
	float slab = smoothstep(1.0, 7.0, gone) * smoothstep(0.42, 0.62, w), cap = most < 0.30 ? 0.36 : most < 0.62 ? 0.56 : most < 0.86 ? 0.76 : 1.0;
	cap = min(cap + 0.30 * (run - 0.5), u > 0.78 ? 0.30 : u < 0.16 ? 0.58 : 1.0);
	w = mix(w, min(w, cap), slab);
	w = clamp(min(w, gone < 1.0 ? 0.50 : 1.0), 0.0, 1.0);    // its rim is aqua, then mint and cream
	if (to <= 0.0) { return w; }
	w = min(w, to > 1.5 ? 0.56 : 0.80);
// the stream's level strokes, drawn down into the gaps because the water runs quicker there: slim bowed lines that ride toward the edge
	float bow = nz(vec2(f.x * 0.80 + 33.0, f.z * 2.3 + t * 26.0)).a + 0.34 * (nz(vec2(f.x * 1.3 + 200.0, f.z * 0.55 + t * 6.0)).g - 0.5);
	bow -= 0.10 * smoothstep(16.0, 44.0, f.z);
	if (to > 1.5) { w = max(w, bow > 0.99 ? 0.52 : bow > 0.90 ? 0.32 : 0.0); }
	return clamp(w, 0.0, 1.0);
}
vec3 lip_paint(vec3 c, float w) { return w > 0.82 ? hex(0xf6f9ee) : w > 0.60 ? hex(0xdcf6ee) : w > 0.42 ? hex(0xa6e2e4) : w > 0.25 ? mix(c, hex(0x6cc0d2), 0.80) : c; }
#endif
