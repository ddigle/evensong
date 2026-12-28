#ifndef TOWN_AIR
#define TOWN_AIR
#include "cam.gdshaderinc"
// UV = -1..1 across, 0..1 along (dust and lamps: the corners); UV2 = seeds; COLOR = place / 255, kind (0 shaft, .5 dust, 1 lamp), its own share
uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform vec4 spot[64];    // x, z, reach, strength at this hour
uniform vec3 tone = vec3(1.0, 0.3, 0.06);    // linear
uniform float much = 0.0;
uniform float gain = 0.0;
uniform float dust = 0.0;
varying flat float here;
#include "veil.gdshaderinc"
vec2 house_of(int i) {
	vec2 k = vec2(0.0);
	{
		float d = WZ[i] - FEET.z;
		if (d < WD[i] - 0.4) return k;
		bool his = true;
		if (his && d > WD[i]) k.x = max(k.x, smoothstep(-0.35, 0.15, d + WD[i] - PLAY_EDGE.x - PLAY_EDGE.y * (mix(WG[i], WT[i], 0.45) - FEET.y)));
		if (his && d > WD[i] && FEET.y - WG[i] > 0.9) k.x = max(k.x, smoothstep(5.0, 6.4, abs(FEET.x - WX[i])));
		float hides = WT[i] - FEET.y - d * TAN_;    // so much of the player's own height lies behind the ridge
		float before_ = (1.0 - smoothstep(WW[i] - 0.05, WW[i] + 0.60, abs(FEET.x - WX[i]))) * smoothstep(WD[i] - 0.35, WD[i] + 0.10, d);
		k.y = max(k.y, before_ * smoothstep(0.05, 0.60, hides));
		if (his) k.x = max(k.x, before_ * smoothstep(-0.25, 0.20, -hides));
	}
	return k;
}
varying flat float kind;
varying flat float own;
varying flat vec2 seed;
varying vec3 at_;
float h(float n) { return fract(sin(n * 91.345) * 43758.5453); }
float soft(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h(i), h(i + 1.0), f); }
float beam(vec2 q) {    // q: across, along
	float s = town_clock * 0.04;
	float u = q.x + 0.05 * sin(q.y * 5.0 + seed.x * 20.0);
	float body = 0.86 * smoothstep(0.62, 0.30, abs(u + 0.06)) + 0.14 * exp(-u * u / 0.25);
	float rays = 0.55 + 0.70 * soft(u * 3.6 + seed.x * 37.0 + s) * mix(1.0, soft(u * 9.0 + seed.x * 11.0 - s), 0.5);    // strands side by side, stirring slowly as twigs would make them
	float gaps = 0.80 + 0.20 * soft(q.y * 4.0 + u * 2.0 + seed.x * 53.0 + s);
	return body * rays * gaps * smoothstep(1.0, 0.7, abs(q.x)) * smoothstep(0.0, 0.30, q.y) * smoothstep(1.0, 0.74, q.y);
}
float open_(vec2 screen, mat4 inv, float z, float a, float b) {    // 1 = the air here is in front of what stands there, soft where it meets it
	vec4 p = inv * vec4(screen * 2.0 - 1.0, textureLod(depth, screen, 0.0).r, 1.0);
	return smoothstep(a, b, z - p.z / p.w);
}
uniform float beam_gain = 0.0;    // how much what lies in it is multiplied up
uniform float beam_add = 0.0;    // light in the air
uniform float glow_add = 0.0;    // the warm air at its source
float hw(float n) { uint x = uint(int(n) + 32768); x = (x << 13u) ^ x; x = x * (x * x * 15731u + 789221u) + 1376312589u; return float(x & 0xffffffu) / 16777215.0; }
float sw(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(hw(i), hw(i + 1.0), f); }
float h2(vec2 p) { return hw(mod(p.x, 97.0) + 101.0 * mod(p.y, 89.0)); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float across21(vec2 q) {    // both long edges run out over a third of the width; two or three brighter cores of unlike width inside
	float u = q.x + 0.05 * (sw(q.y * 3.0 + seed.x * 31.0) - 0.5), body = smoothstep(0.92, 0.18, abs(u + 0.04)), s = town_clock * 0.05;
	float k1 = u + 0.20 + 0.05 * sin(seed.x * 40.0), k2 = u - 0.13, k3 = u - 0.42;
	float cores = exp(-k1 * k1 / 0.012) + 0.75 * exp(-k2 * k2 / 0.005) + 0.42 * exp(-k3 * k3 / 0.004);
	return body * (0.62 + 0.52 * cores * (0.65 + 0.35 * sin(s * 3.0 + seed.x * 9.0)));
}
float dusty21(vec2 q) { float s = town_clock * 0.03; return 0.62 + 0.62 * smoothstep(0.22, 0.78, n2(vec2(q.x * 1.6 + seed.x * 40.0, q.y * 5.0 - s)) * 0.65 + n2(vec2(q.x * 4.2 + 17.0, q.y * 13.0 + s + seed.x * 60.0)) * 0.35); }
float air21(vec2 q) { return across21(q) * dusty21(q) * smoothstep(0.0, 0.16, q.y) * mix(1.0, 0.50, smoothstep(0.24, 0.66, q.y)) * smoothstep(0.97, 0.60, q.y); }
float hit21(vec2 q, vec3 at) {
	vec2 g = floor(at.xz * 16.0 + 0.5) / 16.0; float leaf = smoothstep(0.34, 0.62, n2(vec2(g.x * 0.9 + g.y * 0.5, g.y * 1.5) + seed.x * 50.0) * 0.6 + n2(g * vec2(2.4, 3.1) + 9.0) * 0.4);
	return across21(q) * mix(1.0, 0.45 + 0.75 * leaf, smoothstep(0.35, 0.7, q.y)) * smoothstep(0.02, 0.22, q.y) * smoothstep(1.0, 0.72, q.y);
}
vec3 there(vec2 screen, mat4 inv, mat4 cam) { vec4 p = inv * vec4(screen * 2.0 - 1.0, textureLod(depth, screen, 0.0).r, 1.0); return (cam * vec4(p.xyz / p.w, 1.0)).xyz; }
float wet21(vec3 w) { return max(smoothstep(-0.05, -0.08, w.y) , smoothstep(0.98, 1.02, w.y) * smoothstep(1.13, 1.10, w.y) * step(abs(w.x + 7.0), 2.6) * step(w.z, -5.4)); }    // the two levels of the river
#endif
