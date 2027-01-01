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
uniform float deck_ao = 1.0;
uniform vec3 deck_sun = vec3(1.0);
uniform vec3 wood_sun = vec3(1.0);    // the sun on everything that is not deck
uniform vec3 own6 = vec3(0.0);
uniform vec3 own7 = vec3(0.0);    // walked boards: a little warmth in their shade
uniform vec3 own8 = vec3(0.0);
uniform float spread = 0.0;    // bridge: its two sides go this far apart (units), each keeps its size
uniform float open_sun = 0.0;
uniform float glow = 1.0;    // how strongly lamps and panes burn (UV2.y >= 1), set by the hour
uniform float pane = 1.0;    // window panes (UV2.y = 1)
uniform vec3 pane_warm = vec3(0.0);    // > 0 (ev_house, evening and night): the blue glint of the sky on the panes becomes this, times its brightness; 0 = as painted
uniform float gild = 1.0;    // what golden cord and signs give back (UV2.y < 1), set by the hour
uniform vec3 tint = vec3(1.0);    // on class 0 (timber, iron)
uniform vec3 tint2 = vec3(1.0);    // on class 1 (plaster): a house without a lamp stands darker in the evening
uniform vec4 calm = vec4(0.0);
uniform vec2 calm_y = vec2(0.0, 9.0);
uniform vec3 lit_ridge = vec3(0.0);    // ridge tiles (class 5) of such a roof catch this much more light: the line by which a blurred roof reads as a roof
varying float fore;    // 0 = at or behind the figure's depth .. 1 = far before it (blurred). Measured along the play camera's fixed way of looking, not INV_VIEW_MATRIX: in the shadow pass that is the lamp's, and vanished moss kept its shadow
varying flat float shy;
varying vec3 lq;
uniform vec3 foot_lit = vec3(0.0);
uniform float foot_edge = 2.2;    // how much more on the very edge
varying float foot;    // 0 = no tile, else how near its foot (UV2.x 0 .. -0.4 on tiles)
varying flat float luck;    // this tile's own share
float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
uniform vec3 edge_lit = vec3(0.0);
uniform float edge_sky = 1.0;    // what is left of the blue sky on those faces (a grey cap was one flat blue by night)
uniform vec4 crown_a = vec4(0.0);
uniform vec4 crown_b = vec4(0.0);
uniform float crown_z = 0.0;    // 1 = the ridge runs along z
uniform float torn = 1.0;
uniform float eave = 0.0;    // units: under this height the walls lie in the roof's own shade, deepest right under it; 0 = off
uniform vec3 eave_dye = vec3(0.50, 0.55, 0.70);
uniform float roof_sun = 1.0;    // more sun on the slope outside that shade
varying float sun_k;
float n1_(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
float leaves_(vec3 q) {
	vec2 p = floor(vec2(crown_z > 0.5 ? q.z : q.x, q.y) * 24.0) / 24.0;
	float s = 0.0;
	float r = torn * (0.42 * (n1_(p * 2.3) - 0.5) + 0.34 * (n1_(p * 6.5 + 7.0) - 0.5));
	if (crown_a.z > 0.0) { s = max(s, step(length((p - crown_a.xy) / crown_a.zw) + r, 1.0)); }
	if (crown_b.z > 0.0) { s = max(s, step(length((p - crown_b.xy) / crown_b.zw) + r, 1.0)); }
	return torn < 0.5 ? s : s * (1.0 - step(0.80, n1_(p * 4.2 + 31.0)));
}
varying vec3 wn;
varying flat float deck;
varying flat vec3 dye;
varying flat vec3 give;
#include "veil.gdshaderinc"
void vertex() {
	vec2 veil_q = house_veil(MODEL_MATRIX, VERTEX); veil_k = veil_q.x; veil_b = veil_q.y;
	lq = VERTEX;
	shy = UV2.x < -0.5 ? 1.0 : 0.0;
	VERTEX.z += clamp(VERTEX.z * 4.0, -1.0, 1.0) * spread;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	fore = PLAY_BLUR * smoothstep(4.6, 7.0, dot(LOOK_FROM, w - FEET)) * step(distance(CAMERA_POSITION_WORLD, FEET), PLAY_DEEP * 1.29);    // not from high up
	float sway = max(UV2.x, 0.0);
	VERTEX.x += sway * sin(town_clock * 2.2 + w.x * 1.3 + w.z);
	VERTEX.z += sway * 0.6 * sin(town_clock * 1.7 + w.x);
	int byte = int(COLOR.a * 255.0 + 0.5);
	int kind = byte / 32;
	float share = float(byte % 32) / 31.0;
	share *= share * 5.0;
	dye = kind == 0 ? tint : kind == 1 ? tint2 : vec3(1.0);
	deck = kind == 7 ? 1.0 : 0.0;
	give = share * (kind == 0 ? own : kind == 1 ? own2 : kind == 2 ? own3 : kind == 3 ? own4 : kind == 4 ? own5 : kind == 5 ? own6 : kind == 6 ? own8 : vec3(0.0));
	if (kind == 7) give = own7;
	if (kind == 5) give += lit_ridge * share * fore;
	foot = kind == 5 && UV2.x < 0.0 && UV2.x > -0.45 ? -UV2.x * 2.5 : 0.0;
	luck = fract(share * 7.3);
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	float sawn = house_left(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy);
	if (sawn == 0.0) { discard; }
	vec2 size = vec2(textureSize(atlas, 0));
	vec2 px = UV * size;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	vec4 c = textureLod(atlas, px / size, 0.0);
	if (pane_warm.r > 0.0 && UV2.y > 0.99 && UV2.y < 1.5) {    // lamplight behind the glass: one deep amber, the folds of the curtains and the sill only a little darker
		float l = dot(c.rgb, vec3(0.3, 0.5, 0.2));
		c.rgb = pane_warm * mix(0.46, 1.10, smoothstep(0.02, 0.42, l)) * vec3(1.0, mix(0.82, 1.06, smoothstep(0.05, 0.5, l)), 1.0);
	}
	vec3 n = FRONT_FACING ? wn : -wn;
// cull_disabled: Godot has turned NORMAL toward the viewer already, turning it again would light the wrong side
	ALBEDO = c.rgb * COLOR.rgb * 2.0 * dye;    // stored halved: a shade may go up to 2
	if (calm.a > 0.0 && fore > 0.0 && n.y > 0.30 && lq.y > calm_y.x && lq.y < calm_y.y) {
		float up = (lq.y - calm_y.x) / (calm_y.y - calm_y.x);
		ALBEDO = mix(ALBEDO, calm.rgb * (0.62 + 0.62 * up * up + 0.07 * sin(lq.x * 1.7 + lq.z * 1.1 + 0.6) + 0.10 * sin(lq.y * 27.0)), fore * calm.a);
	}
	sun_k = (crown_a.z > 0.0 || crown_b.z > 0.0) && lq.y > eave - 0.1 ? 1.0 - leaves_(lq) : 1.0;
	if (n.y > 0.35 && eave > 0.0 && lq.y > eave - 0.1) { sun_k *= roof_sun; }
	if (eave > 0.0 && lq.y < eave && UV2.y < 0.99) {
		float in_ = 1.0 - smoothstep(0.0, 0.60, eave - floor(lq.y * 32.0) / 32.0);
		float foot_ = 1.0 - smoothstep(0.0, 0.34, floor(lq.y * 32.0) / 32.0);
		ALBEDO *= mix(vec3(1.0), eave_dye, max(in_, 0.6 * foot_));
	}
	float down = 0.62 + 0.38 * clamp(1.0 - abs(n.y), 0.0, 1.0);    // the bounce comes from the side and from below
	EMISSION = ALBEDO * give * down + c.rgb * UV2.y * (UV2.y < 0.99 ? gild : UV2.y < 1.5 ? pane : glow);
	if (foot > 0.0) {
		float f = floor(foot * 20.0) / 20.0;
		float patch_ = smoothstep(-0.9, 0.9, sin(lq.x * 1.5 + 0.8 * sin(lq.y * 2.1)) + 0.5 * sin(lq.y * 3.1 - lq.x * 0.9 + 1.0)) * mix(0.45, 1.0, luck);
		EMISSION += (c.rgb * 0.8 + 0.2 * vec3(dot(c.rgb, vec3(0.4)))) * foot_lit * patch_ * (0.30 + 0.9 * f * f + foot_edge * step(0.90, foot));
	}
	{
		float top_ = smoothstep(0.90, 0.985, n.y);
		float west_ = smoothstep(0.45, 0.90, -n.x) * (1.0 - top_);
		EMISSION += ALBEDO * edge_lit * (top_ * (1.0 - 0.75 * deck) + 0.5 * west_);
		AO = mix(1.0, deck_ao, deck) * mix(1.0, edge_sky, top_ * (1.0 - deck));
	}
	ALPHA = shy > 0.5 && dice(floor(px + 0.01)) < fore * 1.02 ? 0.0 : c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * AO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
	ALBEDO *= sawn;
	EMISSION *= sawn;
}
void light() {
	float d = dot(NORMAL, LIGHT);
	float w = (max(d, -1.0) + 1.0) / 4.0;
	DIFFUSE_LIGHT += w * smoothstep(-0.1, 0.05, d) * (LIGHT_IS_DIRECTIONAL ? mix(ATTENUATION, 1.0, open_sun) * sun_k : ATTENUATION) * LIGHT_COLOR * mix(wood_sun, deck_sun, deck) / PI;
}
