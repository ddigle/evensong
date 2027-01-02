shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled, world_vertex_coords;
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

// How bright a dot is = the card's light (reckoned once per ball) + the tone inside the card; that one number picks the colour on the tree's ramp, so shade is blue-green, never a browned lime.
// INSTANCE: position = centre, basis x.x and y.y = size, x.y x.z y.x = the crown's heart in the world, y.z = height of its foot, basis z = place of the card in its whole crown (-1 .. 1, world axes). COLOR = from the ball's centre to the card, a = ball size. CUSTOM = cell + 128 mirrored + 256 x tone row, day light, tone shift, share of the low sun.
uniform sampler2D leaves : filter_nearest, repeat_disable;    // r tone, g up, b left, a cut and hue
uniform sampler2D soft_leaves : filter_linear, repeat_disable;
uniform sampler2D tones : source_color, filter_linear, repeat_disable;    // a row per tone: hollow .. lit edge
uniform float tone_rows = 32.0;
uniform vec2 sheet = vec2(512.0, 256.0);
uniform vec4 rects[128];    // x, y, w, h of a cell in dots
uniform vec4 rule_a[32];    // own_shade, leaf, leaf_low, gain
uniform vec4 rule_b[32];    // evening from, to, open_sky, warm
uniform vec4 rule_c[32];    // dull, calm, green, melt
uniform float shade = 0.42;
uniform float air = 0.55;
uniform float power = 0.47;
uniform float knee = 0.72;
uniform float cap = 0.72;    // no leaf or petal gets brighter than this at any hour, sun and lamps together
uniform float petal_day = 1.38;
uniform float push = 0.55;
uniform float sway = 0.015;
uniform vec3 leaf_sun = vec3(1.0);
uniform vec3 fill = vec3(0.0);
uniform vec3 night_tint = vec3(0.60, 0.42, 0.98);
uniform vec3 moon = vec3(0.0);    // night only: crowns keep a little of their own colour, else they stand as black holes
uniform float night = 0.0;    // 1 = night: three tones by moonlight (belly, middle, moonlit upper left), and warm lamplight that runs out softly
uniform vec3 moon_low : source_color = vec3(0.014,0.062,0.098);
uniform vec3 moon_mid : source_color = vec3(0.050,0.175,0.165);
uniform vec3 moon_top : source_color = vec3(0.150,0.360,0.170);
uniform vec3 petal_low : source_color = vec3(0.105,0.032,0.130);    // the same for blossom
uniform vec3 petal_mid : source_color = vec3(0.300,0.125,0.255);
uniform vec3 petal_top : source_color = vec3(0.560, 0.330, 0.470);
uniform float moon_own = 0.25;    // share of the tree's own hue in it
uniform vec4 moon_steps = vec4(0.42,0.56,0.72,0.90);
uniform vec2 lamp_side = vec2(-0.25, 0.75);
uniform float lamp_soft = 1.5;    // night: how soon lamplight is full
uniform vec3 lamp_top : source_color = vec3(0.680,0.560,0.090);
uniform vec3 lamp_low : source_color = vec3(0.085,0.240,0.055);
uniform float crown_deep = 0.0;
uniform float crown_fall = 0.70;    // by day: how dark the lower right of a whole crown lies against its upper left; a third of it at dusk
uniform float dusk_fall = 0.25;
uniform float dusk_lift = 0.80;
uniform float dusk_wide = 0.30;
uniform vec2 crisp = vec2(21.0, 1.15);    // distance up to which a near crown slides back, and by which share
uniform float dusk_cap = 0.80;
uniform float dusk_mid = 0.68;    // by the low sun: how yellow the middle lights are, against the lit rim
uniform vec3 rim = vec3(0.0);
uniform float lobe_from = 73.0;
uniform vec2 lobe_day = vec2(0.32, 1.16);    // how light the lobes of a crown's deep corner and of its lit corner are
#include "mass.gdshaderinc"
#include "cam.gdshaderinc"
const float BUSH = 1.5;    // PROVISIONAL: a crown whose heart is no higher than that over its foot (units) has no trunk to see
const float BUSH_BENDS = 4.0;    // PROVISIONAL (measured beside plants.gdshader's flowers): the wind bends it by the height over its foot, where a tree's crown only stirs
varying flat float gone_k;
#include "far.gdshaderinc"
#include "res://view3d/window.gdshaderinc"
#include "res://view3d/halves.gdshaderinc"
#include "res://view3d/gale.gdshaderinc"
const vec3 ALIKE = vec3(11.0, 0.0, 0.0);    // PROVISIONAL (by eye, as EDGE): halves.gdshaderinc's `by`: tones of a leaf no farther apart than one in so many are one
const float EDGE = 0.14;    // how much tone a leaf's brink has more or less
float crown_gone(vec3 heart) {
	vec2 to = by_look(heart.xz - FEET.xz);
	return smoothstep(-2.2, -1.8, to.y - PLAY_EDGE.x - PLAY_EDGE.y * (heart.y - FEET.y)) * (1.0 - smoothstep(5.0, 6.0, abs(to.x)));
}
varying float mass_m;
varying vec3 mass_c;
varying flat vec3 leaf_of;    // x: whether it is a lobe, yz: where its tree's trunk stands (NO_TRUNK: a bush's). In one, for there are as many varyings as some graphics cards take
#define lobed leaf_of.x
varying vec3 wp;
varying flat vec3 mid;
varying flat vec3 crown;
varying flat vec4 off;
varying flat vec4 cu;
varying flat int row;
varying flat float day;
varying flat float evening;
varying float lit;
varying float tone_;
varying float hue;
varying vec3 ball_n;
void vertex() {
	gone_k = 0.0;
	float k = INSTANCE_CUSTOM.x;
	row = int(k / 256.0);
	k -= float(row) * 256.0;
	float fl = k >= 128.0 ? -1.0 : 1.0;
	k = mod(k, 128.0);
	lobed = step(lobe_from, k);
	vec4 r = rects[int(k)];
	vec3 at = MODEL_MATRIX[3].xyz;
	mid = at;
	crown = MODEL_MATRIX[2].xyz;
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y);
	UV = (r.xy + vec2(p.x * fl + 0.5, 0.5 - p.y) * r.zw) / sheet;
	vec2 o = p * r.zw / 32.0 * vec2(MODEL_MATRIX[0].x, MODEL_MATRIX[1].y);
	float ph = fract(at.x * 7.31 + at.y * 3.17);
	float w = sin(town_clock * 2.244 - at.x * 0.36 + ph * 1.6) + 0.3 * sin(town_clock * 5.1 + ph * 6.28) * (1.0 + gale * windy());
	vec3 heart = vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[0].z, MODEL_MATRIX[1].x);
	bool bush = heart != vec3(0.0) && heart.y - MODEL_MATRIX[1].z <= BUSH;
	w += (bush ? BUSH_BENDS * clamp(at.y - MODEL_MATRIX[1].z, 0.2, 1.5) : 2.5) * windy() * bent(at.xz, TIME);
	off = COLOR;
	cu = INSTANCE_CUSTOM;
	wp = at + INV_VIEW_MATRIX[0].xyz * (o.x + w * sway) + INV_VIEW_MATRIX[1].xyz * o.y;
	evening = 1.0 - smoothstep(0.3, 0.85, town_sun.y);
	vec3 n = normalize(off.xyz + INV_VIEW_MATRIX[2].xyz * off.a * 0.15);
	day = mix(cu.y, smoothstep(rule_b[row].x - dusk_wide, rule_b[row].y + dusk_wide, dot(n, town_sun)) * cu.w, evening);
	if (rule_b[row].x < -0.9) {    // birch_soft: the side away from the low sun keeps a middle green
		day = mix(day, 0.27 + 0.66 * day, evening * (1.0 - night));
	}
	mass_m = mass_at(wp.xz);
	VERTEX = wp;
	leaf_of.yz = heart.y - MODEL_MATRIX[1].z > BUSH ? heart.xz : NO_TRUNK;
	gone_k = wood_gone(heart == vec3(0.0) ? at.z : heart.z);    // one mesh holds the crowns of the village and of the wood behind it; the leaves that only cast tell no heart
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		float near = max(crisp.x + (VIEW_MATRIX * vec4(heart, 1.0)).z, 0.0);    // soft start: a crown only a little too near hardly moves, so it keeps its order against its neighbours
		float back = min(near * near / (near + 1.2) * crisp.y, max(wp.y - MODEL_MATRIX[1].z - 1.0, 0.0) * 1.08);
		gone_k = max(gone_k, dot(INV_VIEW_MATRIX[2].xyz, LOOK_FROM) > 0.995 ? crown_gone(heart) : 0.0);
		gone_k = look_dots > 1.5 ? float(sunk_to(gone_k, from_top(at.y - heart.y, CROWN_HIGH))) : gone_k;
		VERTEX = gone_k > 0.99 ? CAMERA_POSITION_WORLD : CAMERA_POSITION_WORLD + (wp - CAMERA_POSITION_WORLD) * (1.0 - back / (VIEW_MATRIX * vec4(at, 1.0)).z);
	}
	if (heart == vec3(0.0) && left_out(at.xz)) {
		gone_k = 1.0;
		VERTEX = at;
	}
	NORMAL = INV_VIEW_MATRIX[2].xyz;
}
vec3 dusky(vec3 c) {
	return mix(c, dot(c, vec3(0.3, 0.6, 0.1)) * night_tint, 0.8 * night);
}
vec4 leaf_dot(ivec2 p, ivec4 cell) {
	return all(greaterThanEqual(p, cell.xy)) && all(lessThan(p, cell.xy + cell.zw)) ? texelFetch(leaves, p, 0) : vec4(0.0);
}
vec4 leaf_halves(vec2 uv) {
	vec2 px = uv * sheet;
	ivec2 p = ivec2(floor(px));
	ivec4 cell = ivec4(rects[int(mod(cu.x, 128.0))]);    // as vertex() has it: no varying more, of which there are as many as some graphics cards take
	vec4 c = leaf_dot(p, cell);
	vec4 up = leaf_dot(p - ivec2(0, 1), cell);
	vec4 down = leaf_dot(p + ivec2(0, 1), cell);
	vec4 t = quarter(c, up, down, leaf_dot(p - ivec2(1, 0), cell), leaf_dot(p + ivec2(1, 0), cell), fract(px), ALIKE);
	t.r += EDGE * brink(c, up, down, fract(px), ALIKE);
	return t;
}
vec3 ramp(float t, int r) {
	return texture(tones, vec2((clamp(t, 0.0, 1.0) * 4.0 + 0.5) / 5.0, (float(r) + 0.5) / tone_rows)).rgb;
}
void fragment() {
	vec4 t = texture(leaves, UV);
	if (cuts() && !IN_SHADOW_PASS) {
		t = leaf_halves(UV);
	}
	ALPHA = t.a > 0.5 ? 1.0 : 0.0;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float seen_ = IN_SHADOW_PASS ? 0.0 : crown_at(wp, leaf_of.yz, CAMERA_POSITION_WORLD, hero);    // the player behind it shows
	if (look_dots > 1.5 ? far_open(gone_k, FRAGCOORD.xy) || opens(seen_, t.r, wp) : far_open(max(gone_k, seen_), FRAGCOORD.xy)) discard;
	if (!IN_SHADOW_PASS) {
		vec4 a = rule_a[row];
		float green = rule_c[row].z;
		t.r = mix(t.r, texture(soft_leaves, UV).r, rule_c[row].w * (1.0 - lobed));
		hue = clamp((t.a - 0.76) / 0.12, 0.0, 2.0) - 1.0;
		vec3 ball = normalize((wp - mid + off.xyz) / off.a + INV_VIEW_MATRIX[2].xyz * 0.35);
		if (lobed > 0.5) {    // the lobe's own dome, in the world
			vec2 d = vec2(1.0 - 2.0 * t.b, 2.0 * t.g - 1.0);
			ball = normalize(INV_VIEW_MATRIX[0].xyz * d.x + INV_VIEW_MATRIX[1].xyz * d.y + INV_VIEW_MATRIX[2].xyz * sqrt(max(0.08, 1.0 - dot(d, d))));
			float low = smoothstep(-0.10, 1.00, dot(ball, normalize(town_sun)));
			t.r = mix(t.r, floor((0.58 * t.r + 0.44 * low) * 6.0 + 0.5) / 6.0, evening * (1.0 - night));    // a low sun lights the side it comes from, in flat steps too
		}
		tone_ = t.r;
		float e = mix(day, smoothstep(0.22, 0.88, day) * 1.05, crown_deep);
		float high = dot(crown, vec3(-0.42, 0.82, 0.10));    // 1 = the crown's upper left outline
		e *= mix(1.0, mix(1.0 - crown_fall, 1.10, smoothstep(-0.60, 0.55, high)), (1.0 - 0.67 * evening) * (1.0 - night));
		float soft = step(rule_b[row].x, -0.9);
		e *= mix(1.0, mix(mix(dusk_fall, 0.68, soft), mix(1.04, 0.84, soft), smoothstep(-0.45 - 0.45 * soft, 0.95, dot(crown, normalize(town_sun)))), evening * (1.0 - night));
		e = mix(e, pow(max(e, 0.0), dusk_lift) * 0.92, evening * (1.0 - night));
		float belly = crown_deep * (1.0 - smoothstep(0.10, 0.60, day));
		lit = e * a.w + (t.r - 0.5) * a.y * mix(a.z * (1.0 - 0.35 * evening), 1.0, min(e, 1.0)) + cu.z;
		if (lobed > 0.5) {
			lit = t.r * mix(lobe_day.x, lobe_day.y - 0.25 * evening * (1.0 - night), smoothstep(0.12, 1.10, e)) + cu.z * t.r;
		}
		lit += green * (max(mass_m, 0.0) * mass_tone.x * smoothstep(0.25, 0.70, lit) - max(-mass_m, 0.0) * (mass_tone.y * smoothstep(0.35, 0.95, lit) - mass_tone.z * smoothstep(0.30, 0.05, lit))) * 0.125;
		mass_c = mix(vec3(1.0), mass_tint(mass_m), mix(0.35, 1.0, green));
		lit = lit < knee ? lit : knee + (1.0 - exp(-(lit - knee) / (1.02 - knee))) * (1.02 - knee);
		vec3 dim = ramp(lit * shade + 0.03, row);
		dim.r = max(dim.r, dim.g * 0.10 * evening * green);
		dim = dusky(dim);
		ALBEDO = max(dim, vec3(0.002)) * mix(1.15, air, smoothstep(0.0, 0.35, lit));
		ALBEDO *= mix(vec3(1.0), vec3(0.42, 0.58, 0.62), belly * green);
		AO = mix(0.7, 1.0, cu.w);
		AO_LIGHT_AFFECT = 0.0;
		float v = 0.26 * cu.y + 0.22 * cu.w + 0.26 * smoothstep(-0.5, 0.95, dot(ball, normalize(vec3(-0.62, 0.70, 0.35)))) + 0.34 * smoothstep(-0.7, 0.8, high) + (t.r - 0.5) * 0.26;
		v = mix(v, 0.16 * cu.y + 0.10 * cu.w + 0.24 * smoothstep(-0.7, 0.8, high) + 0.48 * t.r, lobed);
		float v1 = smoothstep(moon_steps.x, moon_steps.y, v);
		float v2 = smoothstep(moon_steps.z, moon_steps.w, v);
		vec3 own = ramp(mix(0.35, 0.75, v1), row);
		own /= max(dot(own, vec3(0.3, 0.6, 0.1)), 0.001);
		vec3 dark = mix(mix(mix(petal_low, petal_mid, v1), petal_top, v2), mix(mix(moon_low, moon_mid, v1), moon_top, v2), green);
		dark *= mix(vec3(1.0), own, mix(0.60, moon_own, green)) * mix(vec3(1.35, 1.20, 1.45), vec3(1.0), green);
		dark *= mix(0.52, 1.42, smoothstep(0.15, 0.85, t.r));    // the single leaves inside a tone
		ALBEDO = mix(ALBEDO, max(dim * 0.25, vec3(0.002)), night);
		ball_n = ball;
		EMISSION = mix(mix(ramp(lit * 0.6 + 0.1, row), vec3(0.1), 0.2) * fill * mix(vec3(1.0), mix(vec3(0.26, 1.7, 1.35), vec3(0.95, 1.8, 0.7), smoothstep(0.0, 0.3, lit)), green) * mix(0.4, 1.0, cu.w) + dusky(ramp(lit + 0.12, row)) * moon * mix(0.35, 1.0, green), dark, night);
		float edge = smoothstep(0.30, 0.92, dot(normalize(ball - INV_VIEW_MATRIX[2].xyz * 0.45), town_sun)) * smoothstep(0.35, 0.85, t.r) * mix(0.25, 1.0, cu.w);
		edge *= smoothstep(0.15 + 0.35 * lobed * (1.0 - evening), 0.45 + 0.40 * lobed * (1.0 - evening), lit);    // yellow light on a leaf in the hollow made it olive brown
		edge *= mix(1.0, smoothstep(mix(0.25, -0.35, lobed), mix(0.65, 0.95, lobed), high) * mix(1.7, mix(4.2, 2.1, lobed), green), night);    // by moonlight only the topmost leaves
		EMISSION += mix(ramp(0.95, row), mix(vec3(0.50, 0.42, 0.08), vec3(0.20, 0.62, 0.62), night), 0.45 * green) * rim * edge * mix(vec3(0.55, 0.50, 0.55), vec3(1.0), green);
		EMISSION *= mass_c;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(ball + vec3(0.0, 1.2, 0.0)), 0.0)).xyz);
		LIGHT_VERTEX = (VIEW_MATRIX * vec4(wp + ball * push, 1.0)).xyz;
		ROUGHNESS = 1.0;
	}
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * AO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	vec4 a = rule_a[row];
	vec4 b = rule_b[row];
	vec4 c3 = rule_c[row];
	float green = c3.z;
	vec3 sunny = LIGHT_COLOR * mix(vec3(1.0), leaf_sun, green) / PI;
	sunny = mix(sunny, dot(sunny, vec3(0.4, 0.5, 0.1)) * vec3(1.12, 0.94, 0.95), c3.y * mix(0.5, 1.0, evening));
	vec3 c = ramp(lit * (LIGHT_IS_DIRECTIONAL ? mix(mix(a.x, 1.0, evening), 1.0, ATTENUATION) : 1.0), row);
	c *= mix(vec3(1.0), hue > 0.0 ? vec3(1.12, 1.03, 0.85) : vec3(0.70, 0.95, 1.25), abs(hue) * smoothstep(0.1, 0.5, lit) * (1.0 - evening) * green);
	float deep = 1.0 - smoothstep(0.05, 0.75, lit);
	c.r = max(c.r, c.g * b.w * evening * (1.0 - deep) * mix(1.0, 2.0, smoothstep(0.3, 0.62, sunny.g / max(sunny.r, 0.001) / 1.28)));
	c.r *= mix(1.0, mix(dusk_mid * (b.x < -0.9 ? 0.75 : 1.0), 1.0, smoothstep(b.x < -0.9 ? 0.60 : 0.45, 0.95, lit)), evening * green);
	c.r *= 1.0 - 0.25 * deep * evening * green;
	c.b *= 1.0 - 0.18 * evening * green;
	c = mix(c, dot(c, vec3(0.3, 0.6, 0.1)) * vec3(0.8, 1.0, 1.05), c3.x * deep * evening * green);
	// Between the two the one's light goes as the other's comes: with the sun put out at the night's first step every crown of the village was black for some seconds, and again at dawn.
	if (night > 0.0 && !LIGHT_IS_DIRECTIONAL) {
		vec3 to = (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz;
		float m = ATTENUATION * max(LIGHT_COLOR.r, LIGHT_COLOR.g) / PI * smoothstep(-0.35, 0.95, dot(ball_n, to)) * smoothstep(lamp_side.x, lamp_side.y, dot(crown, to));    // the clump's side towards the lamp, on the crown's side towards the lamp
		m = 1.0 - exp(-m * lamp_soft);
		vec3 w = mix(lamp_low * mix(0.7, 1.5, smoothstep(0.1, 0.8, lit)), lamp_top, smoothstep(0.35, 0.90, m) * smoothstep(0.35, 0.95, dot(crown, to)));    // warm only on the crown's edge next to the lamp
		w = mix(ramp(0.25 + 0.6 * lit, row) * vec3(0.60, 0.42, 0.24), w, green);
		w *= mix(1.0, mix(0.22, 1.15, tone_), lobed);
		DIFFUSE_LIGHT += w * m / ALBEDO * mass_c * night;
	}
	if (night < 1.0) {
		if (!LIGHT_IS_DIRECTIONAL) {    // dusk: lamps warm the leaves near them instead of making them day green
			c *= mix(vec3(1.0), vec3(1.30, 0.80, 0.35) * ATTENUATION, evening * green);
		}
		DIFFUSE_LIGHT += mass_c * c / ALBEDO * power * (LIGHT_IS_DIRECTIONAL ? max(ATTENUATION, mix(0.92, b.z, evening)) : ATTENUATION) * sunny * (1.0 - night);
	}
	vec3 all = DIFFUSE_LIGHT * ALBEDO;
	float top = max(all.r, max(all.g, all.b));
	float k = cap * mix(1.0, mix(petal_day, 0.84, max(evening, night)), 1.0 - green) * mix(1.0, dusk_cap, evening * green * (1.0 - night));    // petals: whiter by day, a little lower under a low sun
	DIFFUSE_LIGHT *= top > k * 0.7 ? (k * 0.7 + k * 0.3 * (1.0 - exp(-(top - k * 0.7) / (k * 0.3)))) / top : 1.0;
}
