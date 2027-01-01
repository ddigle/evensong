shader_type spatial;
stencil_mode write, compare_always, 2;    // a building: who it hides shows through it (Cards3D.through)
render_mode ambient_light_disabled, cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

// COLOR.rgb = painted shade / 2, COLOR.a = class and share of "own" light (packed), UV2.x = sway, UV2.y = glow.
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform vec3 own = vec3(0.0);
uniform vec3 own2 = vec3(0.0);    // plaster, cloth, flowers
uniform vec3 own3 = vec3(0.0);    // hanging cloth
uniform vec3 own4 = vec3(0.0);    // stone (own >= 15)
uniform vec3 own5 = vec3(0.0);    // leaves (own >= 20)
uniform vec3 own6 = vec3(0.0);    // roof (own >= 25)
uniform vec3 leaf = vec3(1.0);
uniform float glow = 1.0;
uniform float pane = 1.0;
uniform float gild = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 axle = vec3(0.0);    // the point the sails or the bell turn about, units, before stretching
uniform float spin = 0.0;    // radians a second
uniform float rest = 0.0;    // the angle at second 0
uniform float swing = 0.0;    // half the angle a bell swings
uniform float soft = 0.05;
uniform vec3 own7 = vec3(0.0);    // lit rims of slates (own >= 30)
uniform vec3 roof_sun = vec3(1.0);    // what the sun is multiplied by on the body of slates and shingles: dark bodies ..
uniform vec3 west_sun = vec3(-1.0);
uniform float west_dye = 0.0;    // .. and so much of its blue goes grey there: a wet slate in low light shows the light, not itself
uniform vec3 rim_sun = vec3(1.0);    // .. and warm rims
uniform float lit_share = 1.0;    // how many panes are lit: a pane's rank stands in the picture's alpha (1 = always lit, .98 .. .6 = first .. last)
uniform vec3 glass_lo = vec3(0.01, 0.02, 0.05);    // an unlit pane: the dark behind it ..
uniform vec3 glass_hi = vec3(0.10, 0.18, 0.30);    // .. and the sky in it
uniform vec3 thru = vec3(0.0);    // low sun or moon through the sail cloth
uniform vec4 lamp_a = vec4(0.0, 0.0, 0.0, 1.0);    // places of warm light on the walls: x y z before stretching, radius
uniform vec4 lamp_b = vec4(0.0, 0.0, 0.0, 1.0);
uniform float burn = 1.0;    // 0 = the lamps are out
uniform float glass = 0.2;    // the panes of a lantern (UV2.y 3 .. 3.9)
uniform vec3 cast_tone = vec3(1.0);    // the painted slanted shadow on lime walls (their alpha 1 none, .6 deep)
uniform float moon_tiles = 0.0;
uniform vec3 moon = vec3(0.0);    // a cool rim on roof faces that look left
uniform vec3 far = vec3(1.0);    // own light of the walls away from the lamps is multiplied by this ..
uniform vec3 dim = vec3(1.0);    // paint of the walls away from the lamps
uniform vec3 cloth_dye = vec3(1.0);
uniform vec3 rim_dye = vec3(1.0);
uniform vec3 close = vec3(1.0);    // .. and beside them by this
varying vec3 wn;
varying flat vec3 dye;
varying flat vec3 give;
varying flat vec3 sunny;
varying flat float walls;
varying flat float roofs;
varying vec3 mp;
varying flat float flick;
varying flat float west;
#include "veil.gdshaderinc"
uniform float stand_by = 0.0;    // units toward the camera that stay true
varying flat float foot_z;
void vertex() {
	foot_z = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).z;
	vec2 veil_q = house_veil(MODEL_MATRIX, VERTEX); veil_k = veil_q.x; veil_b = veil_q.y;
	vec3 n = NORMAL;
	float t = rest + spin * town_clock + 0.03 * sin(town_clock * 0.7) * sign(spin) + swing * sin(town_clock * 1.9) * (0.6 + 0.4 * sin(town_clock * 0.31));
	if (t != 0.0) {
		mat2 r = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t)));
		VERTEX.xy = axle.xy + r * (VERTEX.xy - axle.xy);
		n.xy = r * n.xy;
		NORMAL = n;
	}
	mp = VERTEX;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += UV2.x * sin(town_clock * 2.2 + w.x * 1.3 + w.z);
	VERTEX.z += UV2.x * 0.6 * sin(town_clock * 1.7 + w.x);
	int byte = int(COLOR.a * 255.0 + 0.5);
	int kind = byte / 32;
	float share = float(byte % 32) / 31.0;
	share *= share * 5.0;
	dye = kind == 0 ? tint : kind == 6 ? rim_dye : kind == 2 ? cloth_dye : vec3(1.0);
	sunny = kind == 4 ? leaf : kind == 5 ? roof_sun : kind == 6 ? rim_sun : vec3(1.0);
	west = (kind == 5 || kind == 6) && west_sun.x >= 0.0 && normalize(MODEL_NORMAL_MATRIX * n).x < -0.3 ? 1.0 : 0.0;
	if (west > 0.5) sunny = kind == 5 ? west_sun : west_sun * 1.5;
	walls = kind == 1 ? 1.0 : kind == 3 ? 0.8 : kind == 0 ? 0.6 : 0.0;
	roofs = kind == 5 || kind == 6 ? 1.0 : 0.0;
	give = share * (kind == 0 ? own : kind == 1 ? own2 : kind == 2 ? own3 : kind == 3 ? own4 : kind == 4 ? own5 : kind == 5 ? own6 : kind == 6 ? own7 : vec3(0.0));
	if (kind == 2) {    // cloth between the light and the eye: the arm that points at the sun shines most
		give += share * thru * (0.92 + 0.34 * dot(normalize(mp.xy - axle.xy + vec2(0.001)), normalize(vec2(-0.8, 0.6))));
	}
	flick = UV2.y >= 4.0 ? 0.86 + 0.14 * sin(town_clock * 9.0 + w.x * 23.0 + w.z * 11.0) * sin(town_clock * 5.3 + w.x * 7.0) : 1.0;
	wn = normalize(MODEL_NORMAL_MATRIX * n);
}
void fragment() {
	DEPTH = FRAGCOORD.z;
	if (PROJECTION_MATRIX[3][3] < 0.5 && VERTEX.z > foot_z + stand_by) { DEPTH = FRAGCOORD.z * VERTEX.z / (foot_z + stand_by + (VERTEX.z - foot_z - stand_by) * 0.04); }
	float sawn = house_left(VERTEX, INV_VIEW_MATRIX, FRAGCOORD.xy);
	if (sawn == 0.0) { discard; }
	vec2 size = vec2(textureSize(atlas, 0));
	vec2 px = UV * size;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	vec4 c = textureLod(atlas, px / size, 0.0);
	vec3 n = FRONT_FACING ? wn : -wn;
	ALBEDO = c.rgb * COLOR.rgb * 2.0 * dye;
	if (west > 0.5 && c.b > c.g) { ALBEDO = mix(ALBEDO, dot(ALBEDO, vec3(0.45)) * vec3(1.25, 0.90, 1.0), west_dye); }
	float down = 0.62 + 0.38 * clamp(1.0 - abs(n.y), 0.0, 1.0);
	float warm = max(exp(-dot(mp - lamp_a.xyz, mp - lamp_a.xyz) / (lamp_a.w * lamp_a.w)), exp(-dot(mp - lamp_b.xyz, mp - lamp_b.xyz) / (lamp_b.w * lamp_b.w))) * burn;
	ALBEDO *= mix(vec3(1.0), mix(dim, vec3(1.0), warm), walls);
	if (walls > 0.95) {
		ALBEDO *= mix(vec3(1.0), cast_tone, clamp((1.0 - c.a) / 0.4, 0.0, 1.0) * (1.0 - 0.5 * warm));
	}
	EMISSION = ALBEDO * give * down * mix(vec3(1.0), mix(far, close, warm), walls);
	if (UV2.y > 0.99 && UV2.y < 1.5) {    // glass
		float rank = (1.0 - c.a) / 0.4;
		float on = c.a > 0.995 ? 1.0 : 1.0 - smoothstep(lit_share - 0.10, lit_share + 0.02, rank);
		float tone = fract(rank * 37.7);
		ALBEDO *= mix(0.25, 1.0, on);
		EMISSION = mix(mix(glass_lo, glass_hi, tone * tone * (0.35 + 1.3 * c.r)) + c.rgb * 0.03, c.rgb * pane, on);
	} else {
		EMISSION += c.rgb * UV2.y * flick * (UV2.y < 0.99 ? gild : UV2.y > 3.0 && UV2.y < 3.9 ? glass : glow);
		vec3 fine = c.rgb - 0.25 * (textureLod(atlas, (px + vec2(6.0, 0.0)) / size, 0.0).rgb + textureLod(atlas, (px - vec2(6.0, 0.0)) / size, 0.0).rgb + textureLod(atlas, (px + vec2(0.0, 6.0)) / size, 0.0).rgb + textureLod(atlas, (px - vec2(0.0, 6.0)) / size, 0.0).rgb);
		EMISSION += roofs * moon * mix(0.25 + c.rgb, vec3(0.05) + 14.0 * max(vec3(dot(fine, vec3(0.34))), vec3(0.0)), moon_tiles) * smoothstep(0.35, 0.95, -n.x);
	}
	ALPHA = UV2.y >= 4.0 && burn < 0.5 ? 0.0 : c.a;    // no flame on a cold candle
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
	ALBEDO *= sawn;
	EMISSION *= sawn;
}
void light() {
	float d = dot(NORMAL, LIGHT);
	float w = (max(d, -1.0) + 1.0) / 4.0;
	DIFFUSE_LIGHT += w * smoothstep(-0.1, soft, d) * ATTENUATION * LIGHT_COLOR * sunny / PI;
}
