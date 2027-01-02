shader_type spatial;
render_mode specular_disabled;
// A wide dungeon's floor (DeepFloor) by world place: paving, earth, moss, ash, sick skin, water, from two small pictures of the grid (ask, more).
uniform sampler2D paint : source_color, filter_linear, repeat_enable;
uniform sampler2D shape : filter_linear, repeat_enable;
uniform sampler2D middle : filter_nearest, repeat_enable;
uniform sampler2D soil : filter_nearest, repeat_enable;
uniform sampler2D dice : filter_nearest, repeat_enable;
uniform sampler2D ask : filter_linear, repeat_disable;     // R earth, G where people go, B corruption, A water / damp
uniform sampler2D more : filter_linear, repeat_disable;    // R nearness of rock, G ash, B moss, A rough (mined)
uniform vec2 size = vec2(64.0, 48.0);
uniform vec3 ink : source_color;
uniform vec3 e0 : source_color;    // earth, dark to light
uniform vec3 e1 : source_color;
uniform vec3 e2 : source_color;
uniform vec3 e3 : source_color;
uniform vec3 grit : source_color;    // small stones in it
uniform vec3 ash0 : source_color;
uniform vec3 ash1 : source_color;
uniform vec3 moss0 : source_color;
uniform vec3 moss1 : source_color;
uniform float pools = 0.0;    // 1: standing water (dungeon 2), 0: only damp stone
uniform float relief = 1.5;
uniform float flash = 2.1;
uniform float edge_ = 1.1;
#ifdef MELT    // DeepLook.melting: lava where the others have water
#include "res://view3d/by_look.gdshaderinc"
uniform sampler2D melt : filter_nearest, repeat_enable;    // R how far from the next crack, G the plate's number, B streaks, A small cracks
uniform vec3 heat0 : source_color;    // its crust
uniform vec3 heat1 : source_color;
uniform vec3 heat2 : source_color;
uniform vec3 heat3 : source_color;
uniform vec3 heat4 : source_color;
uniform vec3 glow : source_color;
uniform float crust = 0.5;
uniform float sea = 0.2;
uniform float frays = 0.16;
uniform vec3 hall = vec3(0.0);    // the boss's room: its middle and how far its rings go (tiles; 0: none)
#endif
global uniform vec3 hero;    // where she stands: mud and moss are darker than stone, near her they are lifted so that her feet are never on black
varying vec3 wp;
varying vec3 wn;
varying float wet;
varying float slick;
varying vec3 dv;    // look from the dot's middle
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec2 crisp(vec2 px) { vec2 s = floor(px + 0.5); return s + clamp((px - s) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5); }
ivec2 wrap(vec2 d, float n) { return ivec2(mod(d, n)); }
void fragment() {
	vec2 px = wp.xz * 32.0;
	vec2 d = floor(px);
	vec2 at = (d + 0.5) / 32.0;
	ivec2 i = wrap(d, 768.0);
	vec4 s = texelFetch(shape, i, 0);
	float ord = texelFetch(paint, i, 0).a;
	vec2 mid = (d + floor(texelFetch(middle, i, 0).rg * 255.0 + 0.5) - 127.5) / 32.0;
	vec4 A = textureLod(ask, at / size, 0.0);
	vec2 stray = vec2(texelFetch(dice, wrap(d, 512.0), 0).g, texelFetch(dice, wrap(d + vec2(97.0, 211.0), 512.0), 0).g) - 0.5;    // no edge runs straight along a tile
	vec2 roam = vec2(texelFetch(dice, wrap(floor(d / 9.0) + vec2(41.0, 7.0), 512.0), 0).g, texelFetch(dice, wrap(floor(d / 9.0) + vec2(203.0, 91.0), 512.0), 0).g) - 0.5;
	A.b = textureLod(ask, (at + stray * 0.7 + roam * 1.1) / size, 0.0).b;
	vec4 M = textureLod(more, at / size, 0.0);
	vec4 As = textureLod(ask, mid / size, 0.0);
	vec4 n = texelFetch(dice, wrap(d, 512.0), 0);
	vec4 n2 = texelFetch(dice, wrap(floor(d / 2.0) + vec2(131.0, 57.0), 512.0), 0);
	// how far this stone is broken: 0 whole .. 1 gone
	float hurt = As.r * 1.35 + (s.a - 0.5) * 0.42 - 0.10;
	hurt = max(hurt, step(0.90, fract(s.a * 7.31)) * 0.24);
	float joint = step(ord, 0.0);
	float gone = max(joint, step(ord, hurt));
	// earth drifts over the stones from the joints up
	float drift = A.r * 1.25 + (n.g - 0.5) * 0.55 + (n.r - 0.5) * 0.22 - 0.42 + A.g * 0.05;
	float bare = max(gone, step(s.b * 0.8, drift));
	vec2 uv = crisp(px) / 768.0;
	vec3 c = textureLod(paint, uv, 0.0).rgb * 1.10;
	vec2 lean = (textureLod(shape, uv, 0.0).rg - 0.5) * 2.0;
	float open_ = step(0.02, hurt);    // only broken stones look at their neighbours
	if (bare < 0.5) {
		if (hurt > 0.05) {    // rims of what is left
			float w = step(texelFetch(paint, wrap(d - vec2(1.0, 0.0), 768.0), 0).a, hurt), e = step(texelFetch(paint, wrap(d + vec2(1.0, 0.0), 768.0), 0).a, hurt);
			float u = step(texelFetch(paint, wrap(d - vec2(0.0, 1.0), 768.0), 0).a, hurt), v = step(texelFetch(paint, wrap(d + vec2(0.0, 1.0), 768.0), 0).a, hurt);
			lean += vec2(e - w, v - u) * 0.42 * step(0.7, s.b);
			lean += (vec2(fract(ord * 13.0), fract(ord * 29.0)) - 0.5) * 0.10 * step(0.3, hurt);
		}
		c *= mix(0.90, 1.22, A.g) - 0.10 * As.r;    // a pale thread where people go
		lean *= mix(1.0, 0.60, A.g);
		c = mix(c, vec3(dot(c, vec3(0.34, 0.5, 0.16))) * vec3(1.05, 1.0, 0.93), 0.25 * A.g);
		c = mix(c, e2, 0.35 * smoothstep(-0.35, 0.05, drift - s.b * 0.8));    // dust
		// drawn light: the edge that looks up and left is pale, the one that looks down and right is dark, whatever the lamps do
		float bevel = dot(lean, vec2(-0.55, -0.83));
		c *= 1.0 + clamp(bevel, 0.0, 0.8) * edge_ - clamp(-bevel, 0.0, 0.8) * edge_ * 0.55;
		float tone = sqrt(dot(c, vec3(0.3, 0.6, 0.1)));    // few flat tones a stone
		c *= pow((floor(tone * 15.0 + 0.5) / 15.0) / max(tone, 0.01), 2.0);
	} else {
		vec4 q = texelFetch(soil, wrap(d, 512.0), 0);
		float full = max(smoothstep(-0.30, 0.25, drift + step(0.02, hurt) * gone * (1.0 - joint) * 0.40), mix(0.30, 0.78, smoothstep(0.2, 0.8, A.g)));    // a joint between good stones is a dark slit, a hole is a bed of earth
		float t = q.b * 3.0;
		if (A.g > 0.35) t = t * 0.5 + 1.4 * A.g;    // trodden: paler, even
		vec3 g = t < 0.5 ? e0 : t < 1.5 ? e1 : t < 2.5 ? e2 : e3;
		if (q.a > 0.02) g = grit * mix(0.78, 1.12, q.a);
		g *= mix(1.0, 1.08, A.g);
		c = mix(ink, g, full) * mix(1.0, 1.35, M.a);
		lean = (q.rg - 0.5) * 2.0 * full * mix(1.0, 0.55, A.g) * mix(0.8, 1.5, M.a);
		// the shade a standing stone throws into the hole beside it
		float w = step(hurt, texelFetch(paint, wrap(d - vec2(1.0, 0.0), 768.0), 0).a - 0.001), u = step(hurt, texelFetch(paint, wrap(d - vec2(0.0, 1.0), 768.0), 0).a - 0.001);
		float e = step(hurt, texelFetch(paint, wrap(d + vec2(1.0, 0.0), 768.0), 0).a - 0.001);
		c *= 1.0 - 0.45 * gone * clamp(max(max(w, u), e), 0.0, 1.0) * step(drift, 0.35);
	}
	float h = mix(s.b, 0.35, bare);
	// damp, moss, ash
#ifdef MELT
	float damp = 0.0;
	if (hall.z > 0.0) {    // whole columns in two rings round the middle were worn pale
		float ring = length(mid - hall.xy) / hall.z;
		c *= ring > 1.0 ? 1.0 : ring > 0.84 || ring > 0.30 && ring < 0.46 ? 1.9 : ring < 0.30 ? 0.7 : 1.0;
	}
#else
	float damp = smoothstep(0.42, 0.50, A.a + (n.g - 0.5) * 0.22 - h * 0.05);
	c *= mix(vec3(1.0), vec3(0.70, 0.72, 0.76), damp * (1.0 - pools * 0.0));
#endif
	float mo = M.b + (n.r - 0.5) * 0.55 + (n.b - 0.5) * 0.25 - h * 0.30 + damp * 0.08;
	if (mo > 0.40) { c = n.b > 0.62 ? moss1 : moss0; lean = lean * 0.4 + (n2.rb - 0.5) * 0.5; }
	float as = M.g + (n.g - 0.5) * 0.50 + (n.b - 0.5) * 0.14 - h * 0.12;
	if (as > 0.42) { c = mix(ash0, ash1, step(0.58, n.g * 0.6 + n.r * 0.4)); lean = lean * 0.25 + (n.gr - 0.5) * 0.28; }
	else c = mix(c, ash0, 0.45 * smoothstep(0.20, 0.42, as));
	// foot of the rock
	c *= mix(1.0, 0.72, smoothstep(0.80, 1.0, M.r + (n.r - 0.5) * 0.10));
	// corruption: comes through the joints first, breathes at its rim
	EMISSION = vec3(0.0);
	slick = 0.0;
	if (A.b > 0.02) {
		float beat = sin(TIME * 0.7 + n2.g * 6.28 + at.x * 0.8) * 0.030;
		float k = A.b + (n.g - 0.5) * 0.40 + (n.r - 0.5) * 0.10 + (1.0 - h) * 0.12 + beat;
		float net = n.a;
		vec3 g1 = vec3(0.112, 0.122, 0.064), g2 = vec3(0.200, 0.240, 0.075);    // sick green, linear
		vec3 v0 = vec3(0.066, 0.034, 0.080), v1 = vec3(0.165, 0.076, 0.176);
		c = mix(c, c * vec3(0.62, 0.62, 0.60), smoothstep(0.30, 0.48, k));    // stone goes dull before it is taken
		float some = texelFetch(dice, wrap(floor(d / 5.0) + vec2(311.0, 77.0), 512.0), 0).g;    // where veins run at all
		vec2 swell = vec2(textureLod(ask, (at + vec2(0.16, 0.0)) / size, 0.0).b - textureLod(ask, (at - vec2(0.16, 0.0)) / size, 0.0).b, textureLod(ask, (at + vec2(0.0, 0.16)) / size, 0.0).b - textureLod(ask, (at - vec2(0.0, 0.16)) / size, 0.0).b);
		if (k > 0.50) {    // a thick skin over the stones: their joints still show as hollows
			float cell = 1.0 - smoothstep(0.0, 0.35, net);    // blisters between the veins
			c = mix(c, n.g > 0.70 ? g1 * 1.10 : n.g < 0.30 ? mix(g1, v0, 0.45) * 0.80 : g1 * 0.88, 0.90) * mix(0.62, 1.0, smoothstep(0.0, 0.5, s.b)) * mix(0.75, 1.0, cell);
			c *= 1.0 - 0.45 * step(0.93, n2.b) * step(n.b, 0.7);    // pores
			lean = lean * 0.60 + (n.br - 0.5) * 0.16 - swell * 1.2 * smoothstep(0.75, 0.5, k);
			slick = 1.0;
			EMISSION = c * 0.10 * smoothstep(0.72, 0.52, k);    // its rim is seen in the dark
			float v = net - smoothstep(0.55, 0.20, some) * 0.50;
			if (v > 0.50) { c = v > 0.80 ? v1 * (1.0 + 0.25 * sin(TIME * 1.1 + at.x * 1.7 + at.y * 1.1)) : v0 * 1.3; lean = lean * 0.3 + (n2.rg - 0.5) * 0.3; }
			if (k < 0.56 && n.r > 0.66) { c = g2; lean *= 0.3; EMISSION = g2 * (0.22 + 0.10 * sin(TIME * 1.3 + n2.r * 6.28)); }    // beads of new growth at the rim
		} else if (k > 0.34 && net > 0.62 && some > 0.45) {    // feelers before the rim
			c = mix(v0, g1, step(0.44, k)); lean *= 0.4;
		}
	}
	// standing water
	wet = 0.0;
	if (pools > 0.5) {
		float p = A.a + (n.g - 0.5) * 0.12 - h * 0.085 + 0.045;
		if (p > 0.66) {
			wet = 1.0; slick = 0.0; EMISSION = vec3(0.0);
			c = mix(c * vec3(0.24, 0.31, 0.36), vec3(0.010, 0.013, 0.019), 0.25 + 0.65 * smoothstep(0.66, 0.92, p));    // shallow at its edge: the stones are seen through it
			float band = texelFetch(dice, wrap(vec2(floor(d.x / 5.0 + sin(d.y * 0.7 + TIME * 0.5) * 0.6), d.y * 1.0 + 200.0), 512.0), 0).g;
			EMISSION = mix(vec3(0.0022, 0.0030, 0.0042), vec3(0.0085, 0.0115, 0.0150), smoothstep(0.45, 0.80, band) * smoothstep(0.85, 0.68, p));    // a breath of the walls on it
			if (p < 0.675 && n.r > 0.40) { c = vec3(0.12, 0.14, 0.16); EMISSION = vec3(0.007, 0.009, 0.012); }    // the water's skin at its rim
			lean = vec2(0.0);
		} else if (p > 0.60) { c *= mix(0.80, 0.42, smoothstep(0.60, 0.65, p)); lean *= 1.3; }
	}
	{
		float dim = 1.0 - smoothstep(0.03, 0.20, dot(c, vec3(0.2126, 0.7152, 0.0722)));
		c *= 1.0 + 0.75 * dim * (1.0 - smoothstep(1.2, 4.2, distance(wp.xz, hero.xz)));
	}
#ifdef MELT
	{
		vec2 away = vec2(look_turn.y, -look_turn.x);    // on the ground, from who looks
		float into = (A.a - 0.5) * 2.0 + (n.g - 0.5) * frays;    // tiles within the lava
		vec2 q = floor((at + away * sea * 1.732) * 32.0);    // the dot of it the look meets down there
		float deep = (textureLod(ask, (q + 0.5) / 32.0 / size, 0.0).a - 0.5) * 2.0 + (texelFetch(dice, wrap(q, 512.0), 0).g - 0.5) * frays;
		if (into <= 0.0) {
			float near = smoothstep(-0.95, -0.02, into + (n.g - 0.5) * 0.10);
			near = floor(near * near * 7.0 + 0.5) / 7.0;
			c *= mix(1.0, 0.42, smoothstep(-0.42, -0.05, into));    // scorched
			EMISSION += (max(c, vec3(0.012)) * 1.9 + bare * 0.035) * glow * near;
			if (bare > 0.5 && into > -0.42 - 0.3 * n2.g && gone > 0.5) { EMISSION += heat2 * smoothstep(-0.6, -0.05, into) * 0.65; }    // it glows in the joints
			// the bank: a raised lip of what has set. On this side its top is seen, with the light of the lava along its inner edge; beyond, its foot is in the dark
			float behind = (textureLod(ask, (at + away * 0.07) / size, 0.0).a - textureLod(ask, (at - away * 0.07) / size, 0.0).a) * 14.0;    // 1: the lava is
			float lip = 0.10 + 0.07 * (n2.g - 0.3);
			if (into > -lip) {
				bool nearer = behind > -0.15;
				float dots_ = -into * 32.0;    // from the lava
				c = (heat0 * 2.2 + 0.012) * (nearer ? 1.5 : 0.8) * (n2.g > 0.62 ? 1.35 : n2.g < 0.34 ? 0.7 : 1.0);
				EMISSION = dots_ < 1.1 ? (nearer ? heat3 * 0.9 : heat1 * 0.5) : dots_ < 2.1 ? (nearer ? heat2 * 0.35 : heat1 * 0.2) : heat1 * 0.06;
				if (-into > lip - 0.034) { c = vec3(0.004); EMISSION = vec3(0.0); }
				lean = vec2(0.0);
			}
		} else {
			lean = vec2(0.0);
			slick = 0.0;
			if (deep <= 0.0) {    // the far bank's side
				float down = clamp(into / max(into - deep, 1e-3), 0.0, 1.0);
				c = mix(c * 0.55, heat0, 0.5);
				EMISSION = heat2 * 0.55 * floor(down * down * 4.0 + 0.5) / 4.0 + heat1 * 0.15;
			} else {
				vec4 m = texelFetch(melt, wrap(q + floor(vec2(sin(TIME * 0.23 + q.y * 0.045), cos(TIME * 0.19 + q.x * 0.05)) * 2.6 + vec2(TIME * 0.9, TIME * 0.55)), 512.0), 0);
				float rift = m.r * 16.0;    // dots from the next plate
				float beat = 0.5 + 0.5 * sin(TIME * 0.7 + m.g * 40.0);
				vec3 hot;
				if (m.g < crust && deep > 0.05) {
					hot = rift < 1.6 ? (beat > 0.35 ? heat3 : heat2) : rift < 3.2 ? heat1 : heat0 * (m.b > 0.72 ? 1.9 : m.b < 0.2 ? 0.7 : 1.0);
					if (m.a < 0.10 && rift > 3.0 && fract(m.g * 7.0) < 0.5) { hot = heat1; }
				} else {
					float t = m.b + 0.16 * (beat - 0.5) - 0.35 * smoothstep(0.22, 0.0, deep);
					hot = t > 0.82 ? heat4 : t > 0.45 ? heat3 : t > 0.12 ? heat2 : heat1;
					if (rift < 1.2 && t < 0.82) { hot = heat1; }
				}
				c = hot * 0.15;
				EMISSION = hot;
			}
		}
	}
#endif
	ALBEDO = c;
	wn = normalize(vec3(lean.x * relief, 1.0, lean.y * relief));
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0));
	dv = normalize((VIEW_MATRIX * vec4(at.x, wp.y, at.y, 1.0)).xyz);
}
#include "res://view3d/deep/fire.gdshaderinc"
void light() {
	vec3 L = LIGHT;
	float d = max(dot(normalize(mat3(VIEW_MATRIX) * wn), L), 0.0);
	float even = max(dot(normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0)), L), 0.0);
	d *= clamp(1.0 + flash * (d - even), 0.50, 2.0);    // what looks at the lamp catches it, what looks away loses it
	vec3 l = LIGHT_IS_DIRECTIONAL ? ATTENUATION * LIGHT_COLOR / PI : fire(LIGHT_COLOR, ATTENUATION);
	DIFFUSE_LIGHT += d * l;
	if (slick > 0.0 && !LIGHT_IS_DIRECTIONAL) {    // the sick skin is wet: single dots of light where it swells toward a lamp
		vec3 half_ = normalize(L - normalize(dv));
		float sh = pow(max(dot(normalize(mat3(VIEW_MATRIX) * normalize(vec3(wn.x * 1.6, wn.y, wn.z * 1.6))), half_), 0.0), 26.0);
		DIFFUSE_LIGHT += slick * smoothstep(0.35, 0.8, sh) * ATTENUATION * LIGHT_COLOR / PI * vec3(0.16, 0.20, 0.12) / max(ALBEDO, vec3(0.01));
	}
	if (wet > 0.5 && !LIGHT_IS_DIRECTIONAL) {    // the water gives a lamp back in broken dashes, thickest where the lamp's mirror image would stand: drawn, not reckoned
		vec3 to = (vec4(L, 0.0) * VIEW_MATRIX).xyz;
		vec3 r = reflect((vec4(dv, 0.0) * VIEW_MATRIX).xyz, vec3(0.0, 1.0, 0.0));
		vec2 q = floor(wp.xz * 32.0);
		float side = atan(to.x, -to.z) - atan(r.x, -r.z);
		float up = asin(clamp(to.y, -1.0, 1.0)) - asin(clamp(r.y, -1.0, 1.0));
		float near = exp(-side * side * 7.0 - up * up * 2.5) + 0.6 * exp(-side * side * 260.0 - up * up * 1.5);
		float dash = texelFetch(dice, ivec2(mod(vec2(floor((q.x + sin(floor(q.y / 2.0) * 1.7 + TIME * 0.8) * 3.0) / 3.5), floor(q.y / 2.0) * 11.0), 512.0)), 0).r;
		float on = step(1.0 - near * 0.20, dash);
		DIFFUSE_LIGHT += (0.07 * exp(-side * side * 2.2 - up * up * 1.2) + on * 0.16 * near) * min(ATTENUATION, 0.5) * LIGHT_COLOR / PI * 0.55 / ALBEDO;
	}
}
