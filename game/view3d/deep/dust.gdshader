shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
// Motes in the light of a lamp or over sick ground (DeepAir). UV2 = seed, sort (0 dust, 1 spore).
varying flat float seen;
varying flat float star;
varying vec2 q;
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void vertex() {
	float s = UV2.x * 100.0;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float size = 1.0 / 32.0;
	star = step(1.5, UV2.y);
	q = UV * 2.0 - 1.0;
	if (star > 0.5) {
		float b = max(0.0, sin(TIME * (0.7 + h1(s)) + s * 6.0));
		seen = pow(b, 24.0) * 1.4;
		size *= 3.0;
	} else {
		float rate = mix(0.045, 0.11, UV2.y) * (0.7 + 0.6 * h1(s + 3.0));
		float life = fract(TIME * rate + h1(s));
		float round_ = floor(TIME * rate + h1(s));
		vec3 o = vec3(h1(s + 1.0 + round_) - 0.5, h1(s + 2.0 + round_) - 0.5, h1(s + 5.0 + round_) - 0.5);
		if (UV2.y < 0.5) {
			o *= vec3(4.2, 1.5, 3.4);
			o += vec3(sin(TIME * 0.31 + s) * 0.35, (life - 0.5) * 0.7 + 0.1, cos(TIME * 0.23 + s) * 0.3);
			seen = max(0.0, 1.0 - length(o * vec3(0.42, 0.8, 0.5)));
		} else {
			o = vec3(o.x * 1.2, life * 1.9 + 0.1, o.z * 1.2) + vec3(sin(TIME * 0.8 + s) * 0.14, 0.0, 0.0);
			seen = 0.8;
		}
		seen *= sin(life * 3.14159);
		w += o;
		size *= 0.8 + 0.7 * step(0.7, h1(s + 9.0));
	}
	w += (INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) + INV_VIEW_MATRIX[1].xyz * (0.5 - UV.y)) * size;
	w += normalize(CAMERA_POSITION_WORLD - w) * 0.1 * star;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float a = 1.0;
	if (star > 0.5) {
		vec2 d = abs(floor(q * 1.5 + 0.5));
		a = d.x + d.y < 0.5 ? 1.0 : min(d.x, d.y) < 0.5 ? 0.30 : 0.0;
	}
	ALBEDO = COLOR.rgb * seen * a;
}
