shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A glitter: one hot dot with a small halo, swelling and fading in twelfths of a second.  INSTANCE_CUSTOM = seed, seed, size, 1 = a big glint
#include "cam.gdshaderinc"
uniform vec3 tone : source_color = vec3(1.0, 0.965, 0.9);
uniform float hot = 6.0;
uniform float share = 0.22;    // of its time a sparkle is lit
uniform float left = 0.0;    // the same for the two stars on the stones left of the pool (evening)
uniform float glint = 1.0;    // the big one: strength in this hour
varying flat float lit;
varying flat float big;
varying flat float far;
varying flat float c_;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	big = c.w;
	c_ = c.x;
	float tick = town_clock * 12.0;
	float cycle = big > 0.5 ? 61.0 : 52.0 + floor(c.y * 30.0);
	float n = floor((tick + c.x * 97.0) / cycle);
	float at = mod(tick + c.x * 97.0, cycle);
	float len = big > 0.5 ? 48.0 : 18.0 + 10.0 * h(vec2(c.y, n));
	float go = clamp(at / len, 0.0, 1.0);
	lit = sin(go * 3.14159) * step(h(vec2(n, c.x)), share * cycle / len + big);    // a slow swell, no blinking
	if (big > 0.5) { lit = (big > 1.5 ? left : glint) * (0.45 + 0.55 * lit); }
	vec3 o = MODEL_MATRIX[3].xyz + (big > 0.5 ? vec3(0.0) : vec3(h(vec2(n, c.y)) - 0.5, 0.0, h(vec2(c.y, n + 3.0)) - 0.5) * 0.35);
	float s = (big > 0.5 ? 2.3 * c.z : mix(0.27, 0.27, smoothstep((PLAY_DEEP + -0.82 * PLAY_SLOPE), (PLAY_DEEP + 7.18 * PLAY_SLOPE), distance(o, CAMERA_POSITION_WORLD))) * mix(c.z, 1.0, smoothstep((PLAY_DEEP + -0.82 * PLAY_SLOPE), (PLAY_DEEP + 7.18 * PLAY_SLOPE), distance(o, CAMERA_POSITION_WORLD)))) * step(0.001, lit);
	VERTEX = o + (INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) + INV_VIEW_MATRIX[1].xyz * (0.5 - UV.y)) * s;
	far = smoothstep((PLAY_DEEP + -0.82 * PLAY_SLOPE), (PLAY_DEEP + 7.18 * PLAY_SLOPE), distance(o, CAMERA_POSITION_WORLD));    // out of focus it must carry a whole disc
	if (big < 0.5) { lit *= 1.0 - smoothstep((PLAY_DEEP + 3.78 * PLAY_SLOPE), (PLAY_DEEP + 5.98 * PLAY_SLOPE), distance(o, CAMERA_POSITION_WORLD)); if (lit <= 0.001) { VERTEX = o; } }
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
	if (big > 0.5) { POSITION.z += 0.004 * POSITION.w; }    // a glint lies on its stone, not in it
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float a;
	if (big > 0.5) {    // glint on wet stone: a hot heart, a soft glow and long thin rays
		vec2 q = vec2(p.x + p.y, p.x - p.y) * 0.7071;
		float ray = exp(-abs(p.y) * 60.0) * exp(-abs(p.x) * 5.0) + exp(-abs(p.x) * 60.0) * exp(-abs(p.y) * 6.5) + 0.35 * (exp(-abs(q.y) * 70.0) * exp(-abs(q.x) * 9.0) + exp(-abs(q.x) * 70.0) * exp(-abs(q.y) * 9.0));
		a = 0.30 * exp(-d * d * 14.0) + 1.6 * exp(-d * d * 420.0) + 0.55 * ray;
		ALBEDO = tone * a * lit * smoothstep(1.0, 0.6, d);
	} else {
		float core = mix(exp(-d * d * 52.0), smoothstep(0.26, 0.16, d), far);    // a soft star near by, a disc's worth of light far away
		a = hot * 0.2 * core * (1.0 + 2.0 * far * (0.4 + 0.6 * h(vec2(c_, 5.0))));
		ALBEDO = (mix(tone, vec3(1.0, 0.74, 0.26), far * 0.8) * a + vec3(1.0, 0.42, 0.22) * 0.45 * exp(-d * d * 9.0) * smoothstep(1.0, 0.7, d) * (1.0 - far)) * lit;
	}
}
