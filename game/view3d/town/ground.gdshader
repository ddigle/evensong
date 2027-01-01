shader_type spatial;
render_mode ambient_light_disabled, cull_back, specular_disabled, diffuse_lambert_wrap;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

uniform sampler2D turf : filter_linear_mipmap, repeat_enable;    // grey tone, alpha olive, 32 per unit = one dot
uniform sampler2D roll : filter_linear_mipmap, repeat_enable;    // marks on the turf's roll down to the water
uniform sampler2D dots : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lip : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D strip : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D beach : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 pond = vec4(-10.0, 13.0, 5.4, 3.1);
uniform sampler2D contact : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform sampler2D drift : filter_nearest, repeat_disable;    // where sand lies over the rim of a paving or a tread (COLOR.a 0), 16 x 16 units from -7, -9
uniform vec4 area = vec4(-46.0, -38.0, 93.0, 68.0);    // units: from x, z, wide, deep
uniform vec4 g0 : source_color; uniform vec4 g1 : source_color; uniform vec4 g2 : source_color; uniform vec4 g3 : source_color; uniform vec4 g4 : source_color;
uniform vec4 deep : source_color = vec4(0.030, 0.165, 0.135, 1.0); uniform vec4 rock : source_color; uniform vec4 mud : source_color; uniform vec4 under : source_color;
uniform vec3 shade_green = vec3(0.92, 1.22, 0.86); uniform vec3 amb = vec3(0.19, 0.45, 0.85);    // the sky's share, from the look
uniform vec3 low_sand = vec3(1.0);
uniform vec3 night_fill = vec3(0.0);
vec3 sky_fill(vec3 c) { float l = dot(c, vec3(0.3, 0.6, 0.1)); return l * mix(0.35, 1.35, smoothstep(0.02, 0.22, l)) * mix(normalize(c + 0.02) * 1.7, vec3(1.0), 0.6) * night_fill; }    // the tone of the leaf, most of its own colour gone; dark holes stay dark
uniform vec3 lamp_leaf = vec3(1.0);
varying float lawny;
uniform float bank_deep = 1.0; uniform float bank_rim = 1.0;
uniform vec3 sand_moon = vec3(1.0);
uniform vec3 way_rim = vec3(0.50, 0.62, 1.00); uniform vec3 way_mid = vec3(1.22, 1.38, 1.46); uniform float way = 1.0;
uniform vec3 shade_sand = vec3(1.42, 0.68, 0.52);
vec4 crisp(sampler2D t, vec2 uv) {
	if (look_dots > 1.5) {    // the picture is of whole dots, and each of them one dot of the paint: lying at 30 degrees it has more than one for them, and mixed they were smears to the side
		ivec2 many = textureSize(t, 0);
		return texelFetch(t, ((ivec2(floor(uv * vec2(many))) % many) + many) % many, 0);
	}
	vec2 size = vec2(textureSize(t, 0));
	vec2 px = uv * size;
	vec2 fw = max(fwidth(px), vec2(1e-5)), seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / fw, -0.5, 0.5);
	return mix(textureLod(t, px / size, 0.0), texture(t, uv), smoothstep(0.95, 1.5, max(fw.x, fw.y)));    // far away, or on a small screen: more than one dot in a pixel, no crawling
}
vec3 green(float t) {
	float low = smoothstep(0.11, 0.02, t);
	t = clamp(t, 0.0, 1.0) * 4.0;
	if (low > 0.0) { return mix(mix(g0.rgb, g1.rgb, t), deep.rgb, low); }
	return t < 1.0 ? mix(g0.rgb, g1.rgb, t) : t < 2.0 ? mix(g1.rgb, g2.rgb, t - 1.0) : t < 3.0 ? mix(g2.rgb, g3.rgb, t - 2.0) : mix(g3.rgb, g4.rgb, t - 3.0);
}
vec3 olive(float t) { return mix(vec3(0.035, 0.13, 0.02), vec3(0.36, 0.54, 0.06), smoothstep(0.0, 1.0, t)); }
varying vec3 wn;
#include "mass.gdshaderinc"
float h1(float n) { uint x = uint(int(floor(n)) + 32768); x = (x << 13u) ^ x; x = x * (x * x * 15731u + 789221u) + 1376312589u; return float(x & 0xffffffu) / 16777215.0; }
float lay1(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h1(i), h1(i + 1.0), f); }
varying vec3 own;    // colour of the shade on what lies here: the sky alone makes sand grey and grass teal

void vertex() {
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (COLOR.b > 0.5) {    // the hanging grass stirs, the more the lower: up to one dot and a half
		float low = smoothstep(0.24, 0.50, UV2.y) * step(UV2.y, 0.999);
		VERTEX.x += low * 0.032 * (sin(town_clock * 2.244 - VERTEX.x * 1.3) + 0.5 * sin(town_clock * 3.7 - VERTEX.x * 4.1));
		VERTEX.z += low * 0.02 * sin(town_clock * 2.0 - VERTEX.x * 1.1);
	}
}
float blot(vec2 p) {    // soft spots, 0 .. 1
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9898, 78.233)), dot(i + vec2(1.0, 0.0), vec2(12.9898, 78.233)), dot(i + vec2(0.0, 1.0), vec2(12.9898, 78.233)), dot(i + 1.0, vec2(12.9898, 78.233)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}
const float EDGE = 0.5;    // units from an edge of the turf from which on nothing of the edge shows (its strokes, its rim and its earth end before .42)
void fragment() {
	float land = on_land(UV, 2.3);
	if (land < 1.0) {    // beyond the village it goes over into the open land's floor, in bays two or three tiles wide, in tufts and dot by dot
		vec2 d = floor(UV * 32.0);
		vec4 ends = look_dots > 1.5 ? vec4(0.52, 0.18, 0.16, 0.1) : vec4(0.0, 0.62, 0.22, 0.16);    // the other looks have a straighter one
		if (land < 0.04 + ends.x * smoothstep(0.2, 0.8, blot(UV * 0.43 + 7.3)) + ends.y * blot(UV * 1.7) + ends.z * blot(UV * 7.0) + ends.w * fract(sin(dot(d, vec2(12.9898, 78.233))) * 43758.5453)) { discard; }
	}
	if (COLOR.a < 0.5 && texture(drift, (UV - vec2(-7.0, -9.0)) / 16.0).r < 0.5) { discard; }
	vec2 uv = (UV - area.xy) / area.zw;
	vec2 lawn = crisp(turf, uv).ra;
	float tone = lawn.r;
	float s = UV2.x, v = UV2.y;
	vec3 c;
	float earth = 0.0;
	if (COLOR.g > 0.5) { c = rock.rgb; }
	else if (COLOR.b > 0.5) {    // the turf rolled over a terrace edge
		c = green(tone);
		vec4 d = crisp(lip, vec2(s, v * 0.5));
		float cut = texelFetch(lip, ivec2(vec2(s, v * 0.5) * vec2(textureSize(lip, 0))), 0).a;
		if (cut > 0.3 && cut < 0.75) { discard; }
		c = mix(c, d.rgb, smoothstep(0.5, 1.0, d.a));
	} else {
		vec3 e = vec3(0.0);
		if (v < EDGE) {
			float along = s / 24.0;    // the painting is 24 H long
			float sd = floor(s * 51.0) / 51.0, wild = 0.50 * lay1(sd * 3.1 + 3.0) + 0.35 * lay1(sd * 7.3 + 40.0) + 0.15 * lay1(sd * 15.0 + 90.0), low_v = clamp((0.05 - v) / 0.15, 0.01, 0.99);
			vec4 st = texture(strip, vec2(along, low_v));
			float shore = smoothstep(1.42, 1.18, length((UV - pond.xy) / pond.zw));
			st = mix(st, texture(beach, vec2(along, low_v)), shore);
			st.rgb *= vec3(1.0, 0.98, 0.96);
			float hang = v - (mix(textureLod(strip, vec2(along, 0.5), 0.0).a, textureLod(beach, vec2(along, 0.5), 0.0).a, shore) - 0.42) * 0.078 + 0.005 * sin(s * 2.17) * sin(s * 0.83 + 1.0);
			hang -= (mix(-0.018, 0.040, smoothstep(0.24, 0.66, wild)) + 0.018 * (h1(sd * 51.0 + 7.0) - 0.5)) * bank_deep * mix(1.0, 0.7, shore);
			tone += (crisp(roll, vec2(s / 48.0, clamp(hang / 0.3137, 0.02, 0.98))).r - 0.502) * smoothstep(0.31, 0.24, hang) * (1.0 - 0.6 * smoothstep(0.6, 0.75, tone));    // strokes that follow the slope
			float px = v < 0.3 ? max(fwidth(hang), 1e-5) : 1e-5;    // farther in none of the edges it softens is near, and beside EDGE a dot's neighbour has no `hang`
			c = mix(green(tone - 0.13 * smoothstep(px, 0.0, hang - 0.034) * step(0.0, wn.z + 0.2)), olive(tone), lawn.g);
			float dark_line = hang - 0.012 - 0.030 * smoothstep(0.10, 0.45, -wn.z);
			c = mix(c, g0.rgb * 0.62, (0.85 - 0.62 * shore) * smoothstep(px, 0.0, dark_line) * smoothstep(-0.25, 0.10, -wn.z));    // far shores: a dark line where the turf goes down to the water
			{
				float rim_ = hang + 0.0045 * (textureLod(turf, uv * vec2(1.0) + vec2(0.13, 0.31), 0.0).r - 0.5), lit_ = smoothstep(0.030, 0.024, rim_) * step(0.0, hang) * smoothstep(-0.45, 0.05, wn.z + 0.35 * abs(wn.x));
				float gaps = smoothstep(0.30, 0.42, crisp(roll, vec2(s / 11.0, 0.35)).r);
				float some = smoothstep(0.52, 0.66, lay1(sd * 5.2 + 200.0));
				c = mix(c, green(clamp(tone * 0.45 + 0.40, 0.0, 0.82)), 0.75 * lit_ * some * mix(0.3, 1.0, gaps) * bank_rim);
				vec2 gd = floor(UV * 32.0); float fall_ = smoothstep(0.30, 0.0, hang) * step(0.0, hang), blade = h1(gd.x * 3.0 + floor(gd.y / 3.0 + h1(gd.x) * 3.0) * 131.0), clump = textureLod(roll, UV * vec2(0.09, 0.13) + 0.4, 0.0).r;
				tone = clamp(tone + fall_ * ((blade > 0.80 ? 0.17 : blade < 0.24 ? -0.16 : 0.0) - 0.10 * smoothstep(0.46, 0.56, clump)), 0.0, 1.0); c = mix(c, green(tone), 0.75 * fall_ * (1.0 - lit_ * some));    // short upright strokes and quiet darker patches in the turf behind the lip
			}
			e = mix(st.rgb, under.rgb, (1.0 - 0.45 * shore) * 0.30 * smoothstep(-0.034, -0.016, hang) + (1.0 - 0.35 * shore) * 0.55 * smoothstep(-0.020, -0.012, hang));    // dark line under the rim
			e = mix(e, under.rgb * 0.8, 0.85 * smoothstep(-0.050, -0.062, v));
			e *= 1.0 + 0.9 * smoothstep(0.60, 0.45, town_sun.y) * (1.0 - step(0.01, night_fill.g)) + 0.7 * step(0.01, night_fill.g);
			earth = max(smoothstep(px, -px, hang) * step(v, 0.07), smoothstep(-0.052 + px, -0.052 - px, v));
		} else { c = mix(green(tone), olive(tone), lawn.g); }    // no edge near: what is above comes to this, without its eight reads
		vec4 d = crisp(dots, uv);
		float low = 1.0 - town_sun.y;    // under a low sun the marks of the path stand out
		vec2 beside = normalize(town_sun.xz + vec2(1e-4)) / vec2(textureSize(dots, 0));
		float rise = dot(d.rgb - textureLod(dots, uv + beside, 0.0).rgb, vec3(0.3, 0.6, 0.1));
		d.rgb *= 1.0 + clamp(rise * 1.6 * low * low, -0.3, 0.5);
		float sandy = smoothstep(0.0, 0.05, d.r - d.g);
		d.rgb *= mix(vec3(1.0), mix(way_rim, mix(vec3(0.98, 1.02, 1.08), way_mid, smoothstep(0.0, 0.04, abs(town_sun.y - 0.469))), smoothstep(0.22, 0.88, lawn.g)), way * sandy * smoothstep(0.72, 0.60, town_sun.y));
		d.rgb *= mix(vec3(1.0), mix(vec3(0.80, 0.83, 0.92), vec3(1.03, 1.03, 1.04), lawn.g), way * sandy * smoothstep(0.60, 0.72, town_sun.y));    // the same by day, mild // eve (sun_from.y .469) has a strong golden light: a brighter middle burnt out there
		d.rgb *= mix(vec3(1.0), vec3(0.68, 0.80, 0.82), smoothstep(0.46, 0.425, town_sun.y) * sandy);
		c = mix(c, d.rgb, d.a);
		c = mix(c, e, earth);
		c = mix(c, mud.rgb, smoothstep(-0.075, -0.09, v));
	}
	own = mix(mix(vec3(1.0), low_sand, smoothstep(0.02, 0.10, c.r - c.g) * (1.0 - earth)), mix(mix(shade_green, shade_sand, smoothstep(0.02, 0.10, c.r - c.g)), vec3(1.40, 1.22, 0.95), earth), smoothstep(0.45, 0.8, town_sun.y));    // by a high sun only: the shade of evening is blue
	float foot = COLOR.g + COLOR.b > 0.5 ? 0.0 : 1.0 - texture(contact, uv).r;
	c *= mix(vec3(1.0), mix(vec3(0.20, 0.34, 0.42), vec3(0.12, 0.20, 0.30), smoothstep(0.02, 0.10, c.r - c.g)), foot);    // blue-brown on sand, deep teal on grass
	float mm = COLOR.g > 0.5 ? 0.0 : mass_at(UV);
	vec3 mk = mix(vec3(1.0), mass_tint(mm), smoothstep(0.02, -0.02, c.r - c.g) * (1.0 - earth));
	c *= mk;
	ALBEDO = c * COLOR.r * own;
	lawny = smoothstep(0.02, -0.02, c.r - c.g);
	EMISSION = sky_fill(c) * COLOR.r * vec3(0.36, 0.30, 0.46) * mix(vec3(0.40, 0.40, 0.10), vec3(1.0), lawny);
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {    // the village's light (scene/light/light.gdshaderinc); own is taken back where the sun falls
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += smoothstep(-0.10, 0.05, d) * ATTENUATION * ((d + 1.0) * 0.25 * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? mix(sand_moon, vec3(1.0), lawny) : mix(vec3(1.0), lamp_leaf, lawny)) / PI / own + (LIGHT_IS_DIRECTIONAL ? amb * mix(0.45, 1.0, smoothstep(0.45, 0.8, town_sun.y)) * (1.0 / own - 1.0) : vec3(0.0)));
}
