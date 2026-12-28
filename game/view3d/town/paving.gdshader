shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

// a third stays cool, a third takes half, a third catches it, most on the rim toward the sun. Inlaid bowls bring their light without a light source.
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shape : filter_linear, repeat_disable;
uniform sampler2D each : filter_nearest, repeat_disable;    // answer to the sun, place of the stone's middle (E / 1.25), its direction / 360
uniform vec2 lamps[3];
uniform vec2 ways[4];    // where ways lead off: from, how far (share of the circle)
uniform float lit = 0.0;    // light of the inlaid bowls on the stones, by the hour
uniform float glass = 0.2;
uniform float low = 0.0;
uniform vec3 cool = vec3(1.0);
uniform vec3 rims = vec3(0.0);    // warm light of the village on the upper left rims of some stones (dusk, night)
uniform float roof = 0.55;
uniform float relief = 1.0;
uniform float altar_pool = 0.0;
uniform float steep = 2.7;    // candle light falls off faster on the floor than on what stands
varying vec3 wp;
varying vec3 wn;
varying float open;    // 1 on a stone, less in the joints: a low sun does not reach down there
varying float mine;
varying float hot;    // the inner rim of a few stones beside the ring catches the altar's candles
vec2 crisp(vec2 uv, vec2 size) {
	vec2 px = uv * size;
	vec2 w = fwidth(px);
	vec2 seam = floor(px + 0.5);
	return (seam + clamp((px - seam) / max(w, vec2(1e-5)), -0.5, 0.5)) / size;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz; }
void fragment() {
	vec2 size = vec2(textureSize(paint, 0));
	vec2 w = fwidth(UV * size);
	vec2 uv = crisp(UV, size);
	vec4 c = textureLod(paint, uv, max(log2(max(w.x, w.y)) - 0.5, 0.0));
	vec4 s = textureLod(shape, uv, 0.0);
	vec4 e = textureLod(each, UV, 0.0);
	open = s.a;
	mine = e.r;
	hot = 1.0 - e.a;
	vec2 g = (s.rg - 0.5) * 2.0 * relief;
	wn = normalize(vec3(g.x, 1.0, g.y));
	vec3 own_c = c.rgb;
	float cold = low * (1.0 - smoothstep(0.30, 0.42, mine));
	c.rgb *= mix(vec3(1.0), cool, max(cold, low * 0.6 * (1.0 - smoothstep(0.62, 0.74, mine))));
	ALBEDO = c.rgb;
	vec3 warm = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		vec2 to = lamps[i] - wp.xz;
		float d = length(to);
		if (d < 1.0) {
			float beat = 0.9 + 0.1 * sin(town_clock * 5.0 + float(i) * 2.4) * sin(town_clock * 3.1 + float(i));
			float f = 1.0 - d;
			warm += vec3(1.0, 0.42, 0.11) * f * f * beat * (0.35 + 0.65 * clamp(dot(wn, normalize(vec3(to.x, 0.35, to.y))) * 1.6, 0.0, 1.6));
		}
	}
	float lean = dot(g, vec2(-0.5, -0.866));
	float some = smoothstep(0.50, 0.75, fract(mine * 9.7));    // every second stone, more or less of it
	warm += rims * some * (0.10 + smoothstep(0.12, 0.45, lean)) * s.a / max(lit, 0.01);
	EMISSION = c.rgb * warm * lit + vec3(1.0, 0.50, 0.12) * s.b * s.b * glass;
	{
		float r_ = length(wp.xz);
		vec2 in_ = -wp.xz / max(r_, 0.01);
		float f = smoothstep(4.0, 1.7, r_);
		EMISSION += own_c * vec3(1.0, 0.44, 0.13) * altar_pool * f * f * (0.35 + 1.6 * smoothstep(-0.05, 0.45, dot(g, in_))) * mix(0.55, 1.25, fract(mine * 5.3)) * mix(0.35, 1.0, s.a);
	}
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(wn.x, wn.y * roof, wn.z + 0.4 * wn.y));
	float cut = 1.0;
	for (int i = 0; i < 4; i++) {
		if (fract(e.b - ways[i].x) < ways[i].y && e.g * 1.25 > 0.90) { cut = 0.0; }
	}
	ALPHA = c.a * cut;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float d = dot(normalize(mat3(VIEW_MATRIX) * wn), LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		float flat_ = dot(normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0)), LIGHT);
		float edge = clamp(1.0 + 1.5 * (d - flat_), 0.35, 1.7);    // rims toward the sun flash, rims away from it go dark
		float rim = smoothstep(0.10, 0.32, d - flat_);
		float take = mix(0.10, 0.36, smoothstep(0.30, 0.38, mine)) + 0.74 * smoothstep(0.66, 0.74, mine) + rim * (0.20 + 0.85 * smoothstep(0.60, 0.72, mine));
		DIFFUSE_LIGHT += (d + 1.0) * 0.25 * smoothstep(-0.10, 0.05, d) * mix(edge, take, low) * mix(open, 1.0, smoothstep(0.55, 0.95, flat_)) * ATTENUATION * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += mix(vec3(1.0), vec3(17.0, 11.0, 6.0), hot) * (0.35 + 0.65 * clamp(d, 0.0, 1.0)) * smoothstep(-0.5, 0.3, d) * 0.5 * pow(clamp(ATTENUATION, 0.0001, 8.0), steep) * LIGHT_COLOR / PI;
	}
}
