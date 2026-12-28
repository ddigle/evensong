shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform vec3 own = vec3(0.0);
uniform vec3 own2 = vec3(0.0);    // class 1: flowers, paper, bread
uniform vec3 own3 = vec3(0.0);    // class 2: cloth
uniform vec3 own4 = vec3(0.0);    // class 3: brass and gold thread
uniform vec3 own5 = vec3(0.0);    // class 4: wax, lit through by its own flame
uniform vec3 own6 = vec3(0.0);    // class 5: glass and the inside of a lit niche
uniform vec3 own7 = vec3(0.0);    // class 6: the lit edge of a slate, moon on it at night
uniform float sun_wax = 1.0;    // a low red sun on pale wax would burn out beside its own flame
uniform float roof = 0.35;    // how much of the sky's deep blue a face looking up takes
uniform float burn = 1.0;
uniform vec2 fall = vec2(0.0);    // the pale ring only: candle light dies away over it, from this radius to that one (0 = off)
uniform vec3 fall_cool = vec3(1.0);    // the tint of the stones out of the light
uniform float fall_sun = 0.0;    // and how much of a low sun its stones lose, each by itself
varying vec3 wn;
varying vec3 fn;
varying flat vec3 give;
varying flat float kind;
varying flat float lot;    // UV2.y: how well this stone of the ring takes the light
varying vec3 at;
// 0 = in the full light of the candles .. 1 = out of it: in steps, wavering, each stone by its lot
float away(vec3 p) {
	vec2 dots = floor(p.xz * 32.0) / 32.0;
	float r = length(dots) + 0.022 * sin(dots.x * 19.0 + lot * 40.0) * sin(dots.y * 23.0 + lot * 25.0);
	return floor(clamp((r - fall.x) / (fall.y - fall.x) + (0.5 - lot) * 0.45, 0.0, 1.0) * 5.0 + 0.5) / 5.0;
}
void vertex() {
	at = VERTEX;
	lot = UV2.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += UV2.x * sin(town_clock * 2.2 + w.x * 1.3 + w.z);
	VERTEX.z += UV2.x * 0.6 * sin(town_clock * 1.7 + w.x);
	int byte = int(COLOR.a * 255.0 + 0.5);
	int k = byte / 32;
	float share = float(byte % 32) / 31.0;
	share *= share * 5.0;
	kind = float(k);
	float blink = 1.0 - 0.10 * (0.5 + 0.5 * sin(town_clock * 7.1 + w.x * 9.0 + w.z * 5.0)) * (0.5 + 0.5 * sin(town_clock * 2.9 + w.x * 3.0));
	give = share * (k == 0 ? own : k == 1 ? own2 : k == 2 ? own3 : k == 3 ? own4 : k == 4 ? own5 * blink * burn : k == 5 ? own6 * blink * burn : own7);
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 size = vec2(textureSize(atlas, 0));
	vec2 px = UV * size;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	vec4 c = textureLod(atlas, px / size, 0.0);
	vec3 n = FRONT_FACING ? wn : -wn;
	ALBEDO = c.rgb * COLOR.rgb * 2.0;
	if (fall.y > 0.0) {
		ALBEDO *= mix(vec3(1.0), fall_cool, away(at));
	}
	float down = kind < 0.5 ? 0.62 + 0.38 * clamp(1.0 - abs(n.y), 0.0, 1.0) : 1.0;
	EMISSION = ALBEDO * give * down;
	fn = n;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(n.x, n.y * roof, n.z + 0.4 * max(n.y, 0.0)));    // for the sky's light only
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float keep = 1.0;
	float gone = 0.0;
	if (fall.y > 0.0) {
		gone = away(at);
		keep = mix(1.0, 0.03, 1.0 - (1.0 - gone) * (1.0 - gone)) * (0.55 + 0.6 * lot);
	}
	float d = dot(normalize(mat3(VIEW_MATRIX) * fn), LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += (kind > 3.5 && kind < 4.5 ? sun_wax : 1.0) * (max(d, -1.0) + 1.0) * 0.25 * smoothstep(-0.10, 0.05, d) * ATTENUATION * LIGHT_COLOR / PI * (1.0 - fall_sun * (0.35 * gone + 0.55 * smoothstep(0.35, 0.05, lot)));
	} else {    // candles: soft, wrapped, a crowd of them
		float take = kind > 5.5 ? 0.8 : kind > 3.5 ? 0.22 : kind > 0.5 ? 0.6 : 1.0;    // wax shines by itself, cloth and brass would burn out so near
		DIFFUSE_LIGHT += keep * take * (0.35 + 0.65 * clamp(d, 0.0, 1.0)) * smoothstep(-0.5, 0.3, d) * 0.5 * ATTENUATION * LIGHT_COLOR / PI;
	}
}
