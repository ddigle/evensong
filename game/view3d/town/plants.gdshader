shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled;
#include "far.gdshaderinc"
#include "told.gdshaderinc"
#include "trod.gdshaderinc"
#include "res://view3d/halves.gdshaderinc"
#include "res://view3d/gale.gdshaderinc"
const vec3 ALIKE = vec3(11.0, 20.0, 0.0);    // PROVISIONAL (by eye, as EDGE): halves.gdshaderinc's `by`: two thirds of a tone, and never two colours
const vec2 EDGE = vec2(0.7, 0.45);    // how many tones a leaf's brink has more or less, and a petal's
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

// All low vegetation: one atlas of TONES, one material. Cards stand upright and are stretched by 1 / cos(pitch): dots are square on the screen at any pitch.
// INSTANCE_CUSTOM: atlas x, atlas y (dots), z = kind (whole part: sway in tenths of a dot at the top; fraction: how much of a ball it is), w = how far over the planted
// b, a = the normal of the whole volume, x and y (0.5 = 0). The basis holds the size in units; a negative custom.x hangs down from its origin.
uniform sampler2D atlas : filter_nearest, repeat_disable;
uniform sampler2D ramps : source_color, filter_nearest, repeat_disable;
uniform float sway = 1.0;
uniform float hush = 1.0;
uniform float late = 0.0;
uniform vec3 shade_leaf = vec3(1.0);
uniform vec3 stray = vec3(0.0);
uniform float direct = 0.80;
uniform vec3 leaf_sun = vec3(1.0);    // what the sun turns into on a leaf (the look's "leaf"): green stays green in a red evening
uniform float ball_gain = 3.7;    // tones over one lobe
uniform float ball_mid = 0.32;
uniform float whole_gain = 1.3;    // tones over the whole bush
uniform float tuft_gain = 1.6;
uniform float late_low = 1.0;
uniform float lamp_cap = 0.0;
uniform vec3 night_fill = vec3(0.0);
uniform float fill_grey = 0.6;
vec3 sky_fill(vec3 c) { float l = dot(c, vec3(0.3, 0.6, 0.1)); return l * mix(0.35, 1.35, smoothstep(0.02, 0.22, l)) * mix(normalize(c + 0.02) * 1.7, vec3(1.0), fill_grey) * night_fill; }    // the tone of the leaf, most of its own colour gone; dark holes stay dark
uniform vec3 rim = vec3(0.0);
uniform vec3 moon_edge = vec3(0.0);
uniform vec3 crown_rim = vec3(0.0);
uniform vec3 petals_night = vec3(0.0);
uniform vec3 crop_tip = vec3(0.0);
uniform vec3 red_day = vec3(1.0);
varying flat float cream;
uniform float lift = 0.35;    // units toward the sun where a card asks for its shadow: it does not shade itself
uniform sampler2D pools : filter_linear, repeat_disable;
uniform vec4 pool_box = vec4(-9.0, -27.0, 22.0, 34.0);    // x0, z0, wide, deep in H
uniform vec2 pool_tone = vec2(1.3, 1.5);
varying float pool;
varying float bright;    // light leaves drink the sun, not the sky
varying float tips;
#include "mass.gdshaderinc"
varying float mass_m;
varying flat vec4 rect;
varying flat vec4 inst;
varying flat vec4 own;
varying flat float gone;
const float LIES = 0.3;    // what sways by less lies there (lily pads, the feet of grass, straw), and the wind leaves it, as it does what hangs on a wall
const float LEAFY = 1.6;    // PROVISIONAL (measured): a mound of leaves and the sprays on it hardly stir on a still day, but the wind takes them by no less than this
varying flat float sunk;    // so many of its dots are in the ground: it gives way to someone (trod.gdshaderinc)
uniform vec2 gone_z = vec2(-15.0, -17.5);    // units: where that begins and is whole; another place gives its own
varying flat vec2 span;    // size of the card in units, x mirrored where it is
varying flat float turned;    // -1 on a mirrored card: its light must not be mirrored
uniform vec4 bare = vec4(0.0);    // x, z and half breadth, half depth (units): ground that was cleared to build on (Tower3D): nothing grows there
void vertex() {
	vec2 size = round(vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz)) * 32.0);
	rect = vec4(abs(INSTANCE_CUSTOM.x), INSTANCE_CUSTOM.y, size);
	inst = COLOR;
	own = vec4(floor(INSTANCE_CUSTOM.z) / 10.0, fract(INSTANCE_CUSTOM.z), INSTANCE_CUSTOM.w, 0.0);
	turned = sign(MODEL_MATRIX[0].x);
	bool lone = own.y < 0.05 && INSTANCE_CUSTOM.x >= 0.0;    // a flower or a tuft of grass; a bush is one picture on several cards, and what hangs lies against a wall
	vec2 side = lone ? look_turn : vec2(1.0, 0.0);    // its breadth lies across the picture, however the map is turned
	float up = lone ? mix(length(LOOK_FROM.xz), 1.0, PLAY_BLUR) : 1.0;    // a picture in dots: as high as makes a plant's dot whole ones of it
	span = vec2(MODEL_MATRIX[0].x, MODEL_MATRIX[1].y / max(up, 0.5));
	float top = VERTEX.y;
	if (INSTANCE_CUSTOM.x < 0.0) { VERTEX.y -= 1.0; top = 1.0 - top; }
	VERTEX.y /= max(up, 0.5);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 here = at.xz + side * ((UV.x - 0.5) * MODEL_MATRIX[0].x);
	pool = textureLod(pools, (here / 1.59375 - pool_box.xy) / pool_box.zw, 0.0).r * 2.0 - 1.0;
	pool *= 1.0 - VEILED * overcast;
	cream = step(fract(sin(dot(floor(at.xz / 1.3), vec2(41.3, 17.7))) * 9631.7) * 0.6 + fract(sin(dot(at.xz, vec2(27.1, 61.9))) * 7151.3) * 0.4, petals_night.x);
	gone = smoothstep(gone_z.x, gone_z.y, at.z);
	VERTEX.y -= 0.65 * north * smoothstep(3.4, 4.8, by_look(at.xz - FEET.xz).y);    // past the village's north edge: the brush that is a blur at the picture's foot stands lower
	float phase = at.x * 0.36 + at.z * 0.2 + fract(sin(dot(at.xz, vec2(12.99, 78.23))) * 43758.5) * 0.9;
	float gust = 0.72 + 0.28 * sin(town_clock * 0.61 - at.x * 0.16 - at.z * 0.05);    // one breath that runs over the meadow from left to right
	float push = sin(town_clock * 2.244 - phase) * 0.5 * gust + sin(town_clock * 5.1 + phase * 7.0) * 0.08 * (1.0 + 2.0 * gale * windy());
	float blown = 1.5 * windy() * bent(at.xz, TIME);
	VERTEX.x += sway * (own.x * push + (own.x < LIES || INSTANCE_CUSTOM.x < 0.0 ? own.x : max(own.x, LEAFY)) * blown) * pow(top, 1.4) / size.x * sign(MODEL_MATRIX[0].x);    // dots; mirrored cards bend the same way
	if (own.y > 0.05) {
		vec3 from = at - MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		float deep = dot(from, -MAIN_CAM_INV_VIEW_MATRIX[2].xyz);
		float aside = dot(from, MAIN_CAM_INV_VIEW_MATRIX[0].xyz);
		VERTEX.x -= VERTEX.y * MODEL_MATRIX[1].y * MAIN_CAM_INV_VIEW_MATRIX[2].y / max(deep, 1.0) * aside * 0.85 / MODEL_MATRIX[0].x;
	}
	mass_m = mass_at(here);
	if (side.y != 0.0) {
		VERTEX.z += VERTEX.x * MODEL_MATRIX[0].x * side.y / MODEL_MATRIX[2].z;
		VERTEX.x *= side.x;
	}
	sunk = 0.0;
	if (lone && trod_n > 0) {    // by whole dots of its own, which stay as they are: pressed flat they were slivers
		float high = MODEL_MATRIX[1].y / max(up, 0.5);
		sunk = round((high - stands_at(at, high, fract(sin(dot(at.xz, vec2(53.7, 91.3))) * 5471.3))) / high * size.y);
		VERTEX.y -= sunk / size.y / max(up, 0.5);
	}
	VERTEX *= step(1.0, max(abs(at.x - bare.x) / max(bare.z, 0.0001), abs(at.z - bare.y) / max(bare.w, 0.0001)));
	NORMAL = vec3(0.0, 1.0, 0.0);
}
vec4 plant_dot(vec2 p) {
	return all(greaterThanEqual(p, vec2(0.0))) && all(lessThan(p, rect.zw)) ? texelFetch(atlas, ivec2(rect.xy + p), 0) : vec4(0.0);
}
void fragment() {
	vec2 p = floor(UV * rect.zw);
	vec4 c = texelFetch(atlas, ivec2(rect.xy + clamp(p, vec2(0.0), rect.zw - 1.0)), 0);
	float brink_ = 0.0;
	if (cuts() && !IN_SHADOW_PASS) {
		vec2 part = fract(UV * rect.zw);
		vec4 up = plant_dot(p - vec2(0.0, 1.0));
		vec4 down = plant_dot(p + vec2(0.0, 1.0));
		brink_ = brink(c, up, down, part, vec3(ALIKE.x, 0.0, 0.0));
		c = quarter(c, up, down, plant_dot(p - vec2(1.0, 0.0)), plant_dot(p + vec2(1.0, 0.0)), part, ALIKE);
	}
	ALPHA = min(p.y, rect.w - 1.0) < rect.w - sunk ? c.a : 0.0;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	if (!IN_SHADOW_PASS && c.a >= 0.5 && before_warning((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD)) {
		discard;
	}
	vec2 uv = (p + 0.5) / rect.zw;    // light by the dot, not by the pixel
	vec2 q = uv * 2.0 - 1.0;
	if (abs(own.y - 0.437) < 0.002) { q.x = 0.0; }
	vec3 dome = vec3(q.x * turned, -q.y, sqrt(max(0.0, 1.0 - dot(q, q))) + 0.15);
	vec3 whole = vec3(inst.b, inst.a, 0.0) * 2.0 - 1.0;
	whole.z = sqrt(max(0.0, 1.0 - dot(whole.xy, whole.xy)));
	dome.xz = look_turn * dome.x + vec2(-look_turn.y, look_turn.x) * dome.z;
	whole.xz = look_turn * whole.x + vec2(-look_turn.y, look_turn.x) * whole.z;
	float green = max(max(step(c.g * 255.0, 63.0), step(186.0, c.g * 255.0) * step(c.g * 255.0, 200.0)), step(232.0, c.g * 255.0));    // flower heads take less of it
	float t = c.r * 255.0 / 32.0;
	float h = 1.0 - uv.y;
	float vol = (dot(normalize(dome), town_sun) - ball_mid) * ball_gain + (dot(whole, town_sun) - 0.35) * whole_gain;
	float mass = (inst.r - 0.7) * tuft_gain;
	float add = mix(mass, vol + mass * 0.6, own.y) * mix(0.35, 1.0, green) + (inst.g - 0.5) * 8.0;    // light moves a tone along a soft curve: dark dots stay dark, only the flecks reach the top tone
	add += (max(pool, 0.0) * pool_tone.x + min(pool, 0.0) * pool_tone.y * (1.0 - 0.5 * own.z)) * mix(0.22, 1.0, green);
	float un = clamp(t / 7.0, 0.03, 0.97);
	t = 7.0 / (1.0 + (1.0 - un) / un * exp(-0.57 * add));
	t += green * (max(mass_m, 0.0) * mass_tone.x * smoothstep(2.0, 4.6, t) - max(-mass_m, 0.0) * (mass_tone.y * smoothstep(2.6, 6.0, t) - mass_tone.z * smoothstep(2.2, 0.4, t)));
	float straw = step(0.001, crop_tip.g);    // ripe straw at night keeps its own steps of tone
	t -= mix(1.0, 0.12, straw) * late * green * (1.0 - own.y) * mix(1.2, 3.6, smoothstep(3.0, 5.5, t));
	float split = (dot(normalize(dome), town_sun) - 0.38) * 3.0 + 0.5;
	t += late * green * own.y * (split < 0.0 ? split * late_low : split);    // a low sun splits a bush into a lit and a dark half
	t = mix(t, floor(t * 2.0 + 0.5) / 2.0, 0.75) + brink_ * mix(EDGE.y, EDGE.x, green);
	t = clamp(t, 0.0, 7.0);
	int row = int(c.g * 255.0 / 16.0 + 0.5);
	if ((row == 3 || row == 15) && t < 5.2) { row = 0; }    // ochre leaves only in the sunny cap
	int a = int(floor(t));
	vec3 col = mix(texelFetch(ramps, ivec2(a, row), 0).rgb, texelFetch(ramps, ivec2(min(a + 1, 7), row), 0).rgb, fract(t));
	ALBEDO = col * mix(vec3(1.0), shade_leaf, green) * (1.0 - 0.5 * min(1.0, late * 2.1) * step(own.x, 0.01));    // lawn mats sink back into the lawn in the evening
	float eye = min(1.0, late * 2.1) * (row == 10 ? 1.0 : 0.0) * (1.0 - step(0.3, own.z));    // the centre of a head in the evening shade: a dark hole, no ember
	ALBEDO *= mix(vec3(1.0), vec3(0.74, 0.95, 1.08), clamp(-pool, 0.0, 1.0) * step(0.01, pool_tone.y) * (1.0 - 0.6 * own.z) * mix(0.35, 1.0, green));    // shade is bluish
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float cool = min(1.0, late * 2.1) * smoothstep(0.55, 0.85, col.g / max(col.r, 0.01)) * smoothstep(0.35, 0.75, col.b / max(col.r, 0.01)) * (1.0 - green) * (1.0 - 0.7 * step(0.3, own.z));    // white and blue petals go blue in the evening; those that ask for sun (custom.w) keep most of it, pink stays pink
	float keep = cream * (row == 5 ? 1.0 : 0.0);    // a part of the white heads: cream, some of them pale yellow
	cool *= 1.0 - keep;
	vec3 own_night = keep > 0.0 ? vec3(1.18, 0.96, 0.46) : row == 7 && petals_night.y > 0.0 ? vec3(1.3, 1.0, 0.32) * petals_night.y : (row == 6 || row == 9 || row == 13) && petals_night.z > 0.0 ? vec3(0.55, 0.70, 1.25) * petals_night.z : row == 4 ? vec3(1.08, 0.58, 0.60) : vec3(1.0);    // poppies stay red, not salmon
	ALBEDO *= mix(vec3(1.0), own_night, step(0.01, petals_night.x));
	ALBEDO *= mix(vec3(1.0), vec3(0.72, 0.82, 1.10), cool) * mix(vec3(1.0), vec3(0.22, 0.26, 0.9), eye);
	ALBEDO *= mix(vec3(1.0), vec3(0.88, 1.22, 1.12), min(1.0, late * 2.1) * smoothstep(0.80, 0.92, col.g / max(col.r, 0.01)) * smoothstep(0.72, 0.85, col.b / max(col.r, 0.01)) * step(0.3, own.z) * (1.0 - green));
	float sulk = row == 7 ? late * (1.0 - step(0.01, petals_night.y)) : 0.0;
	LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4((uv.x - UV.x) * span.x, (UV.y - uv.y) * span.y, 0.0, 0.0)).xyz + (VIEW_MATRIX * vec4(town_sun, 0.0)).xyz * (lift + own.y * 0.55 + own.z * 4.5 * mix(1.0, green, cool) * (1.0 - 0.9 * sulk));    // in the evening pale petals stay in the shade and go blue
	tips = min(1.0, pool_tone.y) * own.z * smoothstep(-1.1, 0.1, pool) * (own.y > 0.05 ? step(0.99, own.z) * smoothstep(0.0, 0.45, h) : smoothstep(0.15, 0.7, h) * 0.65);
	ROUGHNESS = 1.0;
	EMISSION = col * mix(mix(stray * vec3(1.9, 1.35, 1.3) * (1.0 + 2.2 * late), stray.g * vec3(1.15, 1.15, 2.4), cool), stray * leaf_sun, green) * mix(0.55, 1.0, smoothstep(0.0, 0.5, h));
	EMISSION += col * stray.g * vec3(2.6, 1.75, 0.6) * late * green * smoothstep(3.8, 6.0, t) * mix(1.6, 3.2, own.y);    // low light shines through the caps
	EMISSION *= mix(vec3(1.0), vec3(0.12, 0.2, 1.0), eye);
	EMISSION *= mix(vec3(1.0), vec3(0.42, 0.50, 0.7), sulk * step(5.5, float(row)));
	EMISSION *= 1.0 - 0.75 * min(1.0, late * 2.1) * step(own.x, 0.01);    // the flat lawn mats do not glow in the evening shade
	EMISSION += col * stray.g * vec3(20.0, 13.0, 0.8) * late * green * gone * smoothstep(3.0, 5.5, t);    // far bushes and tufts glow gold in the low sun
	if (row == 4) { ALBEDO *= red_day; EMISSION *= red_day; }
	EMISSION *= hush;
	float pale = 1.0 - 0.34 * smoothstep(3.4, 6.0, t) * green * min(1.0, pool_tone.y);    // by day a light leaf takes its light from the sun, not from the sky: in the shade it is green, not grey
	bright = 1.0 + (1.0 - pale) * 0.8;
	EMISSION *= pale;
	AO = mix(0.75, 1.0, smoothstep(0.0, 0.4, h)) * pale;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION += sky_fill(col) * mix(vec3(1.0), own_night, step(0.01, petals_night.x)) * mix(0.45, 1.0, green) * mix(0.35, 1.0, smoothstep(0.0, 0.5, h));
	float edge = mix(smoothstep(0.45, 1.0, h) * step(0.01, own.x), smoothstep(0.35, 0.85, dot(normalize(dome), town_sun)) * smoothstep(-0.2, 0.6, dot(whole, town_sun)), own.y) * smoothstep(0.35, 0.8, inst.r);
	EMISSION += col * rim * edge * mix(0.06, smoothstep(2.6, 5.5, t), green);
	EMISSION += moon_edge * (1.0 - straw) * green * mix(0.40 * smoothstep(0.45, 0.95, h) * step(0.01, own.x), smoothstep(0.50, 0.92, dot(normalize(dome), town_sun)) * smoothstep(-0.1, 0.7, dot(whole, town_sun)), own.y) * smoothstep(1.0, 4.0, t) * dot(col, vec3(0.4, 1.0, 0.4)) * 4.0;
	EMISSION += mix(col, vec3(dot(col, vec3(0.3, 0.6, 0.1))), smoothstep(0.5, 0.85, late)) * crown_rim * green * step(0.02, own.y) * smoothstep(0.42, 0.90, dot(normalize(vec3(q.x * turned, -q.y, sqrt(max(0.0, 1.0 - dot(q, q))) + 0.15)), normalize(vec3(-0.62, 0.70, 0.34)))) * smoothstep(2.0, 4.6, t) * smoothstep(0.3, 0.8, inst.r);
	float ear = smoothstep(0.50, 0.92, h) * smoothstep(3.4, 5.6, t) * (0.45 + 0.55 * step(0.5, uv.x * turned + (turned < 0.0 ? 1.0 : 0.0) < 0.5 ? 1.0 : 0.0));    // straw: ears lit from the left and above, feet dark
	EMISSION += col * crop_tip * ear * smoothstep(0.25, 0.8, inst.r);
	if (crop_tip.g > 0.0) { float f = mix(0.18, 0.8, smoothstep(0.10, 0.80, h)) * mix(0.36, 0.72, smoothstep(1.5, 4.5, t)); EMISSION *= f; ALBEDO *= f; }
	vec3 mk = mix(mix(vec3(1.0), mass_petal, max(-mass_m, 0.0)), mass_tint(mass_m), green);
	ALBEDO *= mk;
	EMISSION *= mk;
	BACKLIGHT = vec3(inst.r, green, cool);
	{ float y_ = 1.0; EMISSION += ALBEDO * AO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float w = (clamp(dot(NORMAL, LIGHT), 0.0, 1.0) + 1.0) / 4.0 * (1.0 - 0.8 * BACKLIGHT.b);    // pale petals drink little of the red evening sun
	if (!LIGHT_IS_DIRECTIONAL && lamp_cap > 0.0) { float l = max(LIGHT_COLOR.r, LIGHT_COLOR.g) / PI * ATTENUATION; w *= lamp_cap / (lamp_cap + l) * mix(vec3(1.0), shade_leaf / leaf_sun, 0.6 * BACKLIGHT.g).g; }
	DIFFUSE_LIGHT += w * bright * direct * (LIGHT_IS_DIRECTIONAL || lamp_cap < 0.5 ? smoothstep(0.05, 0.6, BACKLIGHT.r) : mix(0.7, 1.0, smoothstep(0.05, 0.6, BACKLIGHT.r))) * mix(ATTENUATION, LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION, tips) * LIGHT_COLOR * mix(vec3(1.0), leaf_sun / shade_leaf, BACKLIGHT.g) / PI;
}
