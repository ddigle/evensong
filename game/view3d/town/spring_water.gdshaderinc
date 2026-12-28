#ifndef TOWN_SPRING_WATER
#define TOWN_SPRING_WATER
// What the yard's waters share: clock, colours (finished day colours), hash and noise, the way they take light (after water/river)
// never TIME
uniform float day = 1.0;
uniform float night = 0.0;    // 1 = moonlight only: no lift, no tint, the water lies in the scene's dark
vec3 hex(int h) { vec3 c = vec3(float((h >> 16) & 255), float((h >> 8) & 255), float(h & 255)) / 255.0; return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))); }
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
varying float lift;
float lifted(vec3 c) { float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); return 1.0 + (1.0 - day) * (1.0 - night) * (0.25 * smoothstep(0.2, 0.5, l) + 0.55 * smoothstep(0.6, 0.92, l)); }    // low hours: foam glows out of the shade
vec3 hour_tint() { return mix(mix(vec3(0.62, 0.88, 1.25), vec3(1.0), day), vec3(0.42, 0.62, 0.36), night); }    // the night sky is almost pure blue: white water must not become its lamp
#endif
