shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// All fires of a wide dungeon (DeepAir). UV = corner, UV2 = size, phase; COLOR.r = 0 a torch, .5 a candle, 1 the shrine's red.
#include "res://view3d/by_look.gdshaderinc"
uniform float hot = 1.35;
varying flat float ph;
varying flat float big;
varying flat float sort;
varying vec2 at;
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	big = UV2.x;
	ph = UV2.y;
	sort = COLOR.r;
	vec2 half_ = sort > 0.25 && sort < 0.75 ? vec2(4.0, 10.0) : vec2(11.0, 34.0) * big;
	at = vec2((UV.x - 0.5) * 2.0 * half_.x, (1.0 - UV.y) * half_.y - 1.0);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w += vec3(at.x * look_turn.x, at.y, at.x * look_turn.y) / 32.0;    // across the picture
	// its right side goes back behind what stands along the map's row, as the shrine's bowls and candles do: by as much nearer as that
	w += normalize(CAMERA_POSITION_WORLD - w) * (0.06 + max(-at.x * look_turn.y, 0.0) * 1.7 / 32.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float t = floor(TIME * 12.0) / 12.0 + ph * 31.0;
	vec2 p = floor(at) + 0.5;
	vec3 c = vec3(0.0);
	float v = 0.0;
	if (sort > 0.25 && sort < 0.75) {    // a candle: a drop of 3 dots
		float y = p.y / (6.5 * big);
		float x = p.x - 0.8 * y * sin(t * 2.1);
		v = 1.15 - abs(x) / (1.9 * big * (y < 0.3 ? 0.8 : 1.15 - y)) * 0.9 - 0.35 * y;
		if (y > 1.0 || p.y < 0.0) { v = 0.0; }
	} else {
		float tall = big * (17.0 + 2.0 * sin(t * 5.1) + 1.4 * sin(t * 8.7 + 1.0));
		float y = p.y / tall;
		float x = p.x + 2.2 * y * sin(t * 2.3 - y * 3.0) * big + 1.3 * (noise(vec2(p.y * 0.21 - t * 7.0, ph * 9.0)) - 0.5) * 3.0 * y;
		float wide = big * 6.2 * (y < 0.22 ? sqrt(clamp(y / 0.22, 0.0, 1.0) * 0.6 + 0.4) : pow(max(1.0 - (y - 0.22) / 0.86, 0.0), 0.8));
		float lick = noise(vec2(p.x * 0.30, p.y * 0.17 - t * 5.5) + ph * 20.0);
		v = 1.0 - abs(x) / max(wide, 0.01) + (lick - 0.5) * (look_dots > 1.5 ? 0.35 + 0.75 * y : 0.5 + 1.1 * y) - 0.30 * y * y;
		float foot = look_dots > 1.5 ? 0.08 * p.x * p.x / big : 0.0;    // as the rim of its bowl goes, seen from above
		if (p.y < foot || y > 1.15) { v = 0.0; }
		for (int i = 0; i < 3; i++) {    // sparks: single dots that rise and wander
			float life = fract(t * 0.55 + float(i) * 0.37 + ph);
			vec2 s = vec2((h1(vec2(float(i), floor(t * 0.55 + float(i) * 0.37 + ph))) - 0.5) * 9.0 + 2.5 * sin(life * 7.0 + float(i)), tall * 0.55 + life * 17.0 * big);
			if (all(lessThan(abs(p - floor(s) - 0.5), vec2(0.6))) && life < 0.8) { v = max(v, 0.34 - 0.2 * life); }
		}
	}
	if (v < 0.10) { discard; }
	vec3 a1 = mix(vec3(0.66, 0.085, 0.012), vec3(0.50, 0.012, 0.012), step(0.75, sort));
	vec3 a2 = mix(vec3(1.0, 0.24, 0.025), vec3(0.95, 0.075, 0.018), step(0.75, sort));
	vec3 a3 = mix(vec3(1.0, 0.50, 0.11), vec3(1.0, 0.27, 0.05), step(0.75, sort));
	vec3 a4 = mix(vec3(1.0, 0.80, 0.40), vec3(1.0, 0.62, 0.24), step(0.75, sort));
	c = v < 0.27 ? a1 : v < 0.50 ? a2 : v < 0.74 ? a3 : a4;
	ALBEDO = c * hot * (v < 0.27 ? 0.8 : 1.0);
}
