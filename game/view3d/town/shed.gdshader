shader_type spatial;
stencil_mode write, compare_always, 2;    // a building: who it hides shows through it (Cards3D.through)
render_mode ambient_light_disabled, cull_disabled, specular_disabled, diffuse_lambert_wrap;
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

// Built things: crisp texels, every face painted on its own. COLOR.rgb = painted shade / 2, COLOR.a = class and share of "own" light (packed), UV2.x = sway, UV2.y = glow.
#include "cam.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform vec3 own = vec3(0.0);
uniform vec3 own2 = vec3(0.0);
uniform vec3 own3 = vec3(0.0);
uniform vec3 own4 = vec3(0.0);
uniform vec3 own5 = vec3(0.0);
const int LITS = 6;
uniform vec4 lit[LITS];    // small lamps of the part itself: place (units, unstretched), w = reach. No light source: only this part's own faces take them
uniform vec3 lit_tone = vec3(0.0);    // their colour and strength, by the hour
uniform float deck_ao = 1.0;
uniform vec3 deck_sun = vec3(1.0);
uniform vec3 wood_sun = vec3(1.0);    // the sun on everything that is not deck
uniform vec3 own6 = vec3(0.0);
uniform vec3 own8 = vec3(0.0);
uniform float coal = 1.0;    // living embers (UV2.y 2..3)
uniform float breath = 1.0;    // slow swell of the coals, set each frame
uniform float glint = 1.0;    // the blue daylight on window panes: 0 in the low hours
uniform float wet = -99.0;    // units: stone below this height is wet and dark
uniform vec3 own7 = vec3(0.0);    // walked boards: a little warmth in their shade
uniform float glow = 1.0;    // how strongly lamps and panes burn (UV2.y >= 1), set by the hour
uniform float pane = 1.0;    // window panes (UV2.y = 1)
uniform float gild = 1.0;    // what golden cord and signs give back (UV2.y < 1), set by the hour
uniform vec3 tint = vec3(1.0);    // on class 0 (timber, iron)
uniform vec4 calm = vec4(0.0);
uniform float hollow = 1.0;    // 0 = an open shed (ev_forge): what stands under its roof stays
uniform vec2 calm_y = vec2(0.0, 9.0);
varying float fore;    // 0 = at or behind the figure's depth .. 1 = far before it (blurred)
uniform vec3 clears = vec3(0.0);
uniform float clears_x = 0.0;    // .. and what lies nearer to the middle than this
varying float clear_;
float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
uniform vec3 pane_warm = vec3(0.0);    // > 0: lamplight behind the panes, as in build.gdshader
uniform vec3 edge_lit = vec3(0.0);
uniform vec4 chim = vec4(0.0);
uniform vec3 chim_warm = vec3(1.0); uniform vec3 chim_dark = vec3(1.0);    // its lamp side and its far side
uniform float edge_sky = 1.0;    // what is left of the blue sky on those faces (a grey cap was one flat blue by night)
uniform vec4 crown_a = vec4(0.0);
uniform vec4 crown_b = vec4(0.0);
uniform float crown_z = 0.0;    // 1 = the ridge runs along z
uniform float eave = 0.0;    // units: under this height the walls lie in the roof's own shade, deepest right under it; 0 = off
uniform vec3 eave_dye = vec3(0.50, 0.55, 0.70);
uniform float roof_sun = 1.0;    // more sun on the slope outside that shade
varying float sun_k;
float n1_(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
float leaves_(vec3 q) {
	vec2 p = floor(vec2(crown_z > 0.5 ? q.z : q.x, q.y) * 24.0) / 24.0;
	float s = 0.0;
	float r = 0.42 * (n1_(p * 2.3) - 0.5) + 0.34 * (n1_(p * 6.5 + 7.0) - 0.5);
	if (crown_a.z > 0.0) { s = max(s, step(length((p - crown_a.xy) / crown_a.zw) + r, 1.0)); }
	if (crown_b.z > 0.0) { s = max(s, step(length((p - crown_b.xy) / crown_b.zw) + r, 1.0)); }
	return s * (1.0 - step(0.80, n1_(p * 4.2 + 31.0)));
}
varying vec3 wn;
varying vec3 lp;
uniform vec3 foot_lit = vec3(0.0);
uniform float foot_edge = 2.2;
varying float foot;
varying flat float luck;
varying flat float rocky;
varying flat float waxy;
varying flat float leafy;
uniform vec3 leaf = vec3(1.0);    // leaves, grass and moss let the low sun through: what it is multiplied by on green dots (as the meadow's)
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float drift(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
varying flat float deck;
varying flat vec3 dye;
varying flat vec3 give;
#include "veil.gdshaderinc"
void vertex() {
	vec2 veil_q = house_veil(MODEL_MATRIX, VERTEX); veil_k = veil_q.x; veil_b = veil_q.y;
	lp = VERTEX;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	fore = PLAY_BLUR * smoothstep(4.6, 7.0, dot(LOOK_FROM, w - FEET)) * step(distance(CAMERA_POSITION_WORLD, FEET), PLAY_DEEP * 1.29);    // not from high up
	clear_ = clears.x > 0.0 && (PROJECTION_MATRIX[3][3] > 0.5 || distance(CAMERA_POSITION_WORLD, FEET) < PLAY_DEEP * 1.29) ? 1.0 : 0.0;
	float sway = max(UV2.x, 0.0);
	VERTEX.x += sway * sin(town_clock * 2.2 + w.x * 1.3 + w.z);
	VERTEX.z += sway * 0.6 * sin(town_clock * 1.7 + w.x);
	int byte = int(COLOR.a * 255.0 + 0.5);
	int kind = byte / 32;
	float share = float(byte % 32) / 31.0;
	share *= share * 5.0;
	dye = kind == 0 ? tint : vec3(1.0);
	deck = kind == 7 ? 1.0 : 0.0;
	give = share * (kind == 0 ? own : kind == 1 ? own2 : kind == 2 ? own3 : kind == 3 ? own4 : kind == 4 ? own5 : kind == 5 ? own6 : kind == 6 ? own8 : vec3(0.0));
	if (kind == 7) give = own7;
	rocky = kind == 6 ? 1.0 : 0.0;
	waxy = kind == 4 ? 1.0 : 0.0;
	leafy = kind == 1 ? 1.0 : kind == 6 ? 0.5 : 0.0;
	if (kind == 4) give *= 1.0 - 0.10 * (0.5 + 0.5 * sin(town_clock * 7.1 + w.x * 9.0 + w.z * 5.0)) * (0.5 + 0.5 * sin(town_clock * 2.9 + w.x * 3.0));
	foot = kind == 5 && UV2.x < 0.0 && UV2.x > -0.45 ? -UV2.x * 2.5 : 0.0;
	luck = fract(share * 7.3);
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	if (clear_ > 0.5) {
		bool pier = abs(lp.x) > (lp.y < 2.1 ? 1.93 : 1.82) && (lp.y < 1.93 || lp.z > 0.17);
		if (gate_gone(FEET, pier) > (float(int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5)[(int(FRAGCOORD.x) & 3) + 4 * (int(FRAGCOORD.y) & 3)]) + 0.5) / 16.0) { discard; }
	}
	float sawn = house_left(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy);
	if (sawn == 0.0) { discard; }
	vec2 size = vec2(textureSize(atlas, 0));
	vec2 px = UV * size;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	vec4 c = textureLod(atlas, px / size, 0.0);
	vec3 n = FRONT_FACING ? wn : -wn;
// cull_disabled: Godot has turned NORMAL toward the viewer already, turning it again would light the wrong side
	ALBEDO = c.rgb * COLOR.rgb * 2.0 * dye;    // stored halved: a shade may go up to 2
	if (calm.a > 0.0 && fore > 0.0 && n.y > 0.30 && lp.y > calm_y.x && lp.y < calm_y.y) {
		float up = (lp.y - calm_y.x) / (calm_y.y - calm_y.x);
		ALBEDO = mix(ALBEDO, calm.rgb * (0.62 + 0.62 * up * up + 0.07 * sin(lp.x * 1.7 + lp.z * 1.1 + 0.6) + 0.10 * sin(lp.y * 27.0)), fore * calm.a);
	}
	sun_k = (crown_a.z > 0.0 || crown_b.z > 0.0) && lp.y > eave - 0.1 ? 1.0 - leaves_(lp) : 1.0;
	if (n.y > 0.35 && eave > 0.0 && lp.y > eave - 0.1) { sun_k *= roof_sun; }
	if (eave > 0.0 && lp.y < eave && UV2.y < 0.99) {
		float in_ = 1.0 - smoothstep(0.0, 0.60, eave - floor(lp.y * 32.0) / 32.0);
		float foot_ = 1.0 - smoothstep(0.0, 0.34, floor(lp.y * 32.0) / 32.0);
		ALBEDO *= mix(vec3(1.0), eave_dye, max(in_, 0.6 * foot_));
	}
	if (chim.z > 0.0 && lp.y > chim.w && abs(lp.x - chim.x) < chim.z && abs(lp.z - chim.y) < chim.z * 1.7 && c.b > c.r * 0.70) {    // one closed line between the two sides, in whole dots, bent a little by the stones' rows
		float row = floor(lp.y * 5.0);
		float line_ = chim.x + chim.z * (0.10 + 0.16 * (fract(row * 0.618) - 0.5));
		ALBEDO *= mix(chim_dark, chim_warm, step(line_, floor(lp.x * 32.0) / 32.0));
	}
	float down = 0.62 + 0.38 * clamp(1.0 - abs(n.y), 0.0, 1.0);    // the bounce comes from the side and from below
	if (rocky > 0.5) {
		NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(n.x, n.y * 0.25, n.z + 0.5 * max(n.y, 0.0)));    // only for the sky's light; the sun uses the true way of the face
		ALBEDO *= mix(vec3(0.36, 0.46, 0.56), vec3(1.0), smoothstep(wet - 0.02, wet + 0.02, lp.y + 0.03 * sin(lp.x * 9.0 + lp.z * 5.0)));
	}
	if (waxy > 0.5) { NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(n.x, n.y * 0.35, n.z + 0.4 * max(n.y, 0.0))); }
	float burning = UV2.y < 0.99 ? gild : UV2.y < 1.5 ? pane : UV2.y < 3.0 ? coal : glow;
	if (UV2.y >= 1.99 && UV2.y < 3.0) {    // coals breathe: dark crust wanders over a bright bed, in steps of a dot
		vec2 q = floor((lp.xz + vec2(0.0, -lp.y)) * 32.0) / 32.0;
		float a = drift(q * 7.0 + vec2(town_clock * 0.55, town_clock * 0.3)) * 0.65 + drift(q * 17.0 - vec2(0.0, town_clock * 0.9)) * 0.35;
		burning *= mix(0.12, 1.35, smoothstep(0.30, 0.62, a + 0.18 * (breath - 1.0))) * breath;
	}
	if (pane_warm.r > 0.0 && UV2.y > 0.99 && UV2.y < 1.5) {
		float l = dot(c.rgb, vec3(0.3, 0.5, 0.2));
		c.rgb = pane_warm * mix(0.46, 1.10, smoothstep(0.02, 0.42, l)) * vec3(1.0, mix(0.82, 1.06, smoothstep(0.05, 0.5, l)), 1.0);
		ALBEDO = c.rgb * COLOR.rgb * 2.0;
	} else if (UV2.y > 0.99 && UV2.y < 1.5 && c.b > c.r * 0.92) { c.rgb = mix(vec3(dot(c.rgb, vec3(0.4))) * vec3(1.0, 0.52, 0.20), c.rgb, glint); ALBEDO = mix(c.rgb * COLOR.rgb * 2.0, ALBEDO, glint); }
	EMISSION = ALBEDO * give * down + c.rgb * UV2.y * burning;
	if (lit_tone.r > 0.0 && waxy < 0.5) {
		float sum = 0.0;
		for (int i = 0; i < LITS; i++) {
			if (lit[i].w <= 0.0) { continue; }
			vec3 v = lit[i].xyz - lp;
			float q = length(v) / lit[i].w;
			if (q < 1.0) { sum += (1.0 - q) * (1.0 - q) * (0.30 + 0.70 * max(dot(n, normalize(v)), 0.0)) * (0.95 + 0.035 * sin(town_clock * 5.1 + float(i) * 2.1) + 0.025 * sin(town_clock * 9.7 + float(i) * 4.2)); }
		}
		EMISSION += ALBEDO * lit_tone * sum;
	}
	if (foot > 0.0) {
		float f = floor(foot * 20.0) / 20.0;
		float patch_ = smoothstep(-0.9, 0.9, sin(lp.x * 1.5 + 0.8 * sin(lp.y * 2.1)) + 0.5 * sin(lp.y * 3.1 - lp.x * 0.9 + 1.0)) * mix(0.45, 1.0, luck);
		EMISSION += (c.rgb * 0.8 + 0.2 * vec3(dot(c.rgb, vec3(0.4)))) * foot_lit * patch_ * (0.30 + 0.9 * f * f + foot_edge * step(0.90, foot));
	}
	{
		float top_ = smoothstep(0.90, 0.985, n.y);
		float west_ = smoothstep(0.45, 0.90, -n.x) * (1.0 - top_);
		EMISSION += ALBEDO * edge_lit * (top_ * (1.0 - 0.75 * deck) + 0.5 * west_);
		AO = mix(1.0, deck_ao, deck) * mix(1.0, edge_sky, top_ * (1.0 - deck));
	}
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * AO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
	ALBEDO *= sawn;
	EMISSION *= sawn;
}
void light() {
	float d = rocky > 0.5 ? dot(normalize(mat3(VIEW_MATRIX) * wn), LIGHT) : dot(NORMAL, LIGHT);
	float w = (max(d, -1.0) + 1.0) / 4.0 * (waxy > 0.5 && !LIGHT_IS_DIRECTIONAL ? 0.25 : 1.0);
	DIFFUSE_LIGHT += w * smoothstep(-0.1, 0.05, d) * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? sun_k : 1.0) * LIGHT_COLOR * mix(wood_sun, deck_sun, deck) * mix(vec3(1.0), leaf, LIGHT_IS_DIRECTIONAL && ALBEDO.g > ALBEDO.r * 1.12 && ALBEDO.g > ALBEDO.b * 1.12 ? leafy : 0.0) / PI;
}
