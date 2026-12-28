shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

// Built things: crisp texels, every face painted on its own. COLOR.rgb = painted shade / 2, COLOR.a = class and share of "own" light (packed), UV2.x = sway, UV2.y = glow.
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
varying vec3 wn;
varying vec3 lp;
varying flat float rocky;
varying flat float waxy;
varying flat float leafy;
uniform vec3 leaf = vec3(1.0);    // leaves, grass and moss let the low sun through: what it is multiplied by on green dots (as the meadow's)
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float drift(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
varying flat float deck;
varying flat vec3 dye;
varying flat vec3 give;
#include "fade.gdshaderinc"
uniform float stand_by = 0.0;    // units toward the camera that stay true
varying flat float foot_z;
void vertex() {
	foot_z = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).z;
	veil_k = veil_behind(MODEL_MATRIX, VERTEX);
	lp = VERTEX;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += UV2.x * sin(town_clock * 2.2 + w.x * 1.3 + w.z);
	VERTEX.z += UV2.x * 0.6 * sin(town_clock * 1.7 + w.x);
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
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	DEPTH = FRAGCOORD.z;
	if (PROJECTION_MATRIX[3][3] < 0.5 && VERTEX.z > foot_z + stand_by) { DEPTH = FRAGCOORD.z * VERTEX.z / (foot_z + stand_by + (VERTEX.z - foot_z - stand_by) * 0.04); }
	if (lp.y > 0.42 && veil_open(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, FRAGCOORD.xy)) { discard; }
	vec2 size = vec2(textureSize(atlas, 0));
	vec2 px = UV * size;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	vec4 c = textureLod(atlas, px / size, 0.0);
	vec3 n = FRONT_FACING ? wn : -wn;
// cull_disabled: Godot has turned NORMAL toward the viewer already, turning it again would light the wrong side
	ALBEDO = c.rgb * COLOR.rgb * 2.0 * dye;    // stored halved: a shade may go up to 2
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
	if (UV2.y > 0.99 && UV2.y < 1.5 && c.b > c.r * 0.92) { c.rgb = mix(vec3(dot(c.rgb, vec3(0.4))) * vec3(1.0, 0.52, 0.20), c.rgb, glint); ALBEDO = mix(c.rgb * COLOR.rgb * 2.0, ALBEDO, glint); }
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
	AO = mix(1.0, deck_ao, deck);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * AO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float d = rocky > 0.5 ? dot(normalize(mat3(VIEW_MATRIX) * wn), LIGHT) : dot(NORMAL, LIGHT);
	float w = (max(d, -1.0) + 1.0) / 4.0 * (waxy > 0.5 && !LIGHT_IS_DIRECTIONAL ? 0.25 : 1.0);
	DIFFUSE_LIGHT += w * smoothstep(-0.1, 0.05, d) * ATTENUATION * LIGHT_COLOR * mix(wood_sun, deck_sun, deck) * mix(vec3(1.0), leaf, LIGHT_IS_DIRECTIONAL && ALBEDO.g > ALBEDO.r * 1.12 && ALBEDO.g > ALBEDO.b * 1.12 ? leafy : 0.0) / PI;
}
