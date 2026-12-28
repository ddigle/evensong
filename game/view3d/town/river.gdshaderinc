#ifndef TOWN_RIVER
#define TOWN_RIVER
// never TIME
const float DOT = 35.0;
const float TICK = 12.0;    // the stream moves in steps, the fall does not
uniform sampler2D noise : filter_linear, repeat_enable;    // R G 16-dot cells, B 8-dot, A brushed along x: each spread evenly 0..1
vec3 hex(int h) { vec3 c = vec3(float((h >> 16) & 255), float((h >> 8) & 255), float(h & 255)) / 255.0; return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))); }
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec4 nz(vec2 dots) { return textureLod(noise, dots / 256.0, 0.0); }    // at the texel's own scale: 256 dots
vec3 foam_tone(float n) { vec3 c = mix(hex(0x8ed6da), hex(0xaee8dd), smoothstep(0.10, 0.22, n)); c = mix(c, hex(0xd4f5e4), smoothstep(0.33, 0.47, n)); return mix(c, hex(0xf7f8ea), smoothstep(0.53, 0.68, n)); }
uniform sampler2D foam_map : filter_linear, repeat_enable;    // puffs, painted: spread evenly 0..1
// the cloud: broad soft strokes of mint in cream, not dots. Two paintings swell in turn, so that it boils and never slides as a picture
float foam_at(vec2 p, float t) {
	float w = smoothstep(0.25, 0.75, 0.5 + 0.5 * sin(t * 1.9 + p.x * 0.05));
	p.y += 3.0 * (nz(vec2(p.x * 0.9, t * 6.0)).r - 0.5);
	float a = nz(p * vec2(0.80, 2.0) + vec2(0.0, -t * 9.0)).r, b = nz(p * vec2(0.95, 2.3) + vec2(101.0, 57.0 - t * 12.0)).g;
	return mix(a, b, w) * 0.72 + 0.28 * textureLod(foam_map, (p + vec2(0.0, -t * 6.0)) / 256.0, 0.0).r;
}
// low sun: foam and strokes glow blue out of the shade, almost twice what plain shade would give (measured); sunlit foam stays as it is
varying float lift;
float lifted(vec3 c, float day) { return 1.0 + (1.0 - day) * (0.25 * smoothstep(0.25, 0.5, dot(c, vec3(0.2126, 0.7152, 0.0722))) + 1.0 * smoothstep(0.62, 0.92, dot(c, vec3(0.2126, 0.7152, 0.0722)))); }
#endif
