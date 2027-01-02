shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
stencil_mode read, compare_not_equal, 2;    // not over the folk (Cards3D.marking): past_roof would draw it before them all
#include "zone.gdshaderinc"
#define LIES_UNDER
#include "warned.gdshaderinc"
global uniform float past_roof;    // > 0: so much nearer (units) is drawn what warns while this machine's player is behind a roof (Roofs)
// BurningGround3D: what lies where a firebomb burns. Its cloth follows the ground (BurningGround3D.cloth).
const float PAST = 6.0;    // BurningGround3D.LIGHT_PX
instance uniform vec4 own;    // phase, how far it hurts (px), how hot (0..1), whether the player stands in it
instance uniform float hole = 0.0;    // so far from its middle (px) lies the lava it came out of (BurningGround3D.lava_in): nothing burnt there
varying vec2 at;    // px from its middle
varying vec2 map;

float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	at = (UV - 0.5) * 2.0 * (own.y + PAST);
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(w.xyz);
	// drawn as if it lay a little nearer, as aim_mark.gdshaderinc does
	vec4 v = VIEW_MATRIX * w;
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.2 + past_roof, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	float r = length(at);
	float far = own.y;
	float seed = own.x * 50.0;
	float t = floor(TIME * 12.0) / 12.0;
	float breath = 0.75 + 0.25 * sin(t * 2.6 + seed) * sin(t * 1.1 + seed * 2.0);
	float in_ = step(r, far);
	float grit = h1(floor(at * 2.0) + seed);
	float n = noise(at * 0.30 + seed);
	float crack = 1.0 - abs(2.0 * noise(at * 0.20 + seed + 9.0) - 1.0);
	float ember = smoothstep(0.90, 0.98, crack) * smoothstep(0.42, 0.72, noise(at * 0.16 - vec2(t * 0.35, seed)));
	vec3 earth = mix(vec3(0.012, 0.008, 0.008), vec3(0.055, 0.038, 0.034), step(0.62, n * 0.7 + grit * 0.3));
	float black = in_ * (0.86 + 0.10 * step(0.4, n));
	vec3 light = in_ * ember * mix(vec3(0.75, 0.07, 0.01), vec3(1.5, 0.48, 0.07), smoothstep(0.93, 1.0, crack)) * breath * own.z;
	light += in_ * vec3(0.075, 0.011, 0.003) * breath * own.z;
	float rim = in_ * step(far - 1.3, r);
	float whole = step(0.24, noise(at * 0.45 + vec2(seed, -t * 0.5)));
	light = mix(light, mix(vec3(0.62, 0.07, 0.01), vec3(1.35, 0.42, 0.06), step(far - 0.7, r)) * mix(0.55, 1.0, whole), rim);
	light += (1.0 - in_) * vec3(0.55, 0.09, 0.015) * exp(-(r - far) / 2.2) * breath * 0.55 * own.z * smoothstep(far + PAST, far + PAST - 2.0, r);
	light = mix(light, r > far - 0.75 ? vec3(1.9, 0.95, 0.35) : vec3(1.2, 0.10, 0.02), own.w * in_ * step(far - 1.5, r));    // step out: as HereticKindsView's ring
	float shown = (1.0 - warned(map)) * step(hole, r);
	ALBEDO = (earth * black * (1.0 - rim) + light) * shown;
	ALPHA = max(black, rim) * shown;
}
