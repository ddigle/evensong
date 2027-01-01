shader_type spatial;
render_mode ambient_light_disabled, cull_back, specular_disabled;
#include "res://view3d/by_look.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

// Painted stone: crisp paint, a wet dark foot. UV2.x = height over the water (units).
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float wet = 0.07;    // units above the water that stay wet
uniform vec3 wet_tint : source_color = vec3(0.50, 0.60, 0.68);
uniform vec3 own = vec3(0.0);
uniform float roof = 0.08;    // how far a face looking up takes the deep blue of the sky (1 = all of it)
uniform vec3 warm = vec3(0.0);    // low sun: red light thrown back into the shade
uniform vec3 rim = vec3(0.0);    // low sun: what the last light leaves on the stones at the lip, although trees shade the fall
uniform vec3 moon = vec3(0.0);    // night: the thin cool light on edges and tops turned to the moon
uniform vec3 sun_way = vec3(0.0, 1.0, 0.0);
uniform float dusk = 1.0;    // how light the paint stays in this hour
varying vec3 wp;
varying vec3 wn;
vec4 crisp(sampler2D tex, vec2 uv) {
	if (look_dots > 1.5) {    // as town/ground.gdshader's
		ivec2 many = textureSize(tex, 0);
		return texelFetch(tex, clamp(ivec2(floor(uv * vec2(many))), ivec2(0), many - 1), 0);
	}
	vec2 size = vec2(textureSize(tex, 0));
	vec2 px = uv * size;
	vec2 w = fwidth(px);
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(w, vec2(1e-5)), -0.5, 0.5);
	return textureLod(tex, px / size, max(log2(max(w.x, w.y)), 0.0));
}
// The two stones at the foot of the signpost by the square: from the turned look each ended on its right in a straight upright line, as if it had been sawn off. There each lies
// turned round its own middle. The rectangle that holds both (middle, half), what parts them (z), their middles, and how far (radians; PROVISIONAL, by eye).
const vec4 SAWN_OFF = vec4(2.97, 6.268, 0.45, 0.25);
const float PARTED = 6.32;
const vec4 MIDDLES = vec4(2.83, 6.158, 3.24, 6.43);
const float ROUND_BY = 1.13;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (look_turn.y != 0.0 && all(lessThan(abs(wp.xz - SAWN_OFF.xy), SAWN_OFF.zw))) {
		mat2 by = mat2(vec2(cos(ROUND_BY), -sin(ROUND_BY)), vec2(sin(ROUND_BY), cos(ROUND_BY)));
		vec2 mid = wp.z < PARTED ? MIDDLES.xy : MIDDLES.zw;
		wp.xz = mid + by * (wp.xz - mid);
		wn.xz = by * wn.xz;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
		NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * wn);
	}
}
void fragment() {
	vec3 c = crisp(atlas, UV).rgb;
	float line = wet * (0.75 + 0.18 * sin(wp.x * 17.0 + wp.z * 9.0) + 0.12 * sin(wp.x * 47.0 + 1.0));
	c *= mix(wet_tint, vec3(1.0), smoothstep(line - 0.012, line + 0.012, UV2.x));
	ALBEDO = c * COLOR.rgb * 2.0 * dusk;    // tint is stored halved: mesh colours stop at 1
	float high = smoothstep(-0.1, 0.5, sin(wp.x * 5.1 + wp.z * 7.3) + 0.6 * sin(wp.x * 12.7 - wp.z * 4.1) + 0.55);    // in patches; `rim` says for which stones
	float edge = smoothstep(0.36, 0.60, dot(normalize(wn), sun_way));
	EMISSION = ALBEDO * (own * UV2.y + warm + rim * high * edge) + sqrt(ALBEDO) * moon * edge * (0.35 + 0.65 * high);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(wn.x, wn.y * roof, wn.z + 0.55 * max(wn.y, 0.0)));    // only for the light of the sky; the sun uses the true way of the face
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
// as scene/light/light.gdshaderinc, but with the true way of the face
void light() {
	float d = dot(normalize(mat3(VIEW_MATRIX) * wn), LIGHT);
	DIFFUSE_LIGHT += (d + 1.0) * 0.25 * smoothstep(-0.10, 0.05, d) * ATTENUATION * LIGHT_COLOR * (LIGHT_IS_DIRECTIONAL ? vec3(0.97, 1.0, 2.5) : vec3(1.3, 1.0, 1.0)) / PI;    // the day's sun is very yellow; without this the paint has to be blue, and turns violet wherever a shadow falls
}
