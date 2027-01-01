shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "zone.gdshaderinc"
#include "warned.gdshaderinc"
global uniform float past_roof;    // > 0: so much nearer (units) is drawn what warns while this machine's player is behind a roof (Roofs)
// BurningGround3D: a flame that stands on the ground, in the drawn picture's own dots, the like of a wide dungeon's (deep/flame.gdshader). INSTANCE_CUSTOM: its
// phase, how high it is (dots).
const float FULL = 17.0;    // as high as that one's shape is told for
const vec2 ROOM = vec2(11.0, 30.0);    // to each side, and up
uniform vec3 hot = vec3(1.3);
varying flat vec2 foot;    // the dot it stands on
varying flat vec2 own;
varying vec2 behind;    // px of the floor one sees it before

float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	own = INSTANCE_CUSTOM.xy;
	float big = own.y / FULL;
	vec4 m = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	foot = floor((m.xy / m.w * 0.5 + 0.5) * VIEWPORT_SIZE);
	vec2 off = vec2((UV.x - 0.5) * 2.0 * ROOM.x, (1.0 - UV.y) * ROOM.y - 1.0) * big;
	// as deep as if it stood upright, a little nearer than its foot
	vec3 w = MODEL_MATRIX[3].xyz + vec3(0.0, max(off.y, 0.0) / 64.0 / INV_VIEW_MATRIX[1].y, 0.0);
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.12 + past_roof, 1.0);
	POSITION = vec4((foot + off * vec2(1.0, -1.0)) / VIEWPORT_SIZE * 2.0 - 1.0, q.z / q.w, 1.0);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 seen = w + INV_VIEW_MATRIX[0].xyz * off.x / 64.0;
	vec3 to = seen - eye;
	behind = flat_px(eye + to * (MODEL_MATRIX[3].y - eye.y) / to.y);
}

void fragment() {
	float big = own.y / FULL;
	vec2 p = (floor(FRAGCOORD.xy) + 0.5 - foot) / big * vec2(1.0, -1.0);    // up is less of both FRAGCOORD's y and POSITION's
	float t = floor(TIME * 12.0) / 12.0 + own.x * 31.0;
	float tall = 17.0 + 2.0 * sin(t * 5.1) + 1.4 * sin(t * 8.7 + 1.0);
	float y = p.y / tall;
	float x = p.x + 2.2 * y * sin(t * 2.3 - y * 3.0) + 3.9 * (noise(vec2(p.y * 0.21 - t * 7.0, own.x * 9.0)) - 0.5) * y;
	float wide = 6.2 * (y < 0.22 ? sqrt(clamp(y / 0.22, 0.0, 1.0) * 0.9 + 0.1) : pow(max(1.0 - (y - 0.22) / 0.86, 0.0), 0.8));
	float lick = noise(vec2(p.x * 0.30, p.y * 0.17 - t * 5.5) + own.x * 20.0);
	float v = 1.0 - abs(x) / max(wide, 0.01) + (lick - 0.5) * (0.5 + 1.1 * y) - 0.30 * y * y;
	if (p.y < 0.0 || y > 1.15) {
		v = 0.0;
	}
	float life = fract(t * 0.55 + own.x);    // a spark
	vec2 s = vec2((h1(vec2(own.x, floor(t * 0.55 + own.x))) - 0.5) * 9.0 + 2.5 * sin(life * 7.0), tall * 0.55 + life * 14.0);
	if (all(lessThan(abs(p - s), vec2(0.9 / big))) && life < 0.8) {
		v = max(v, 0.34 - 0.2 * life);
	}
	if (v < 0.10 || warned(behind) > 0.4) {
		discard;
	}
	vec3 c = v < 0.27 ? vec3(0.66, 0.085, 0.012) : v < 0.50 ? vec3(1.0, 0.24, 0.025) : v < 0.74 ? vec3(1.0, 0.50, 0.11) : vec3(1.0, 0.80, 0.40);
	ALBEDO = c * hot * (v < 0.27 ? 0.8 : 1.0);
	ALPHA = 1.0;
}
