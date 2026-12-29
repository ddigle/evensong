shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
// What a heretic is seen by at night (Embers3D): a coal in an iron cup with two sparks and the red air round it, or that air alone. Dots as large as his own.
global uniform float shine;
const float DOTS = 16.0;    // a unit
varying flat vec3 who;    // his number, how much of him is there, whether it is the air alone
varying vec2 at;    // dots from it, y up

void vertex() {
	who = INSTANCE_CUSTOM.rgb;
	at = VERTEX.xy * DOTS;
	vec3 w = MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 1.1, 1.0);    // nearer in depth only: neither the ground nor the flowers at his feet cut it off
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	float night = smoothstep(1.0, 1.9, shine) * who.y;
	if (night < 0.01) {
		discard;
	}
	float t = TIME + who.x * 50.0;
	float beat = 0.86 + 0.09 * sin(t * 7.0) + 0.05 * sin(t * 17.3);
	vec2 d = floor(at + 0.5);
	float air = max(0.0, 1.0 - length(at) / (DOTS * 1.3));
	vec3 c = vec3(0.66, 0.030, 0.024) * (0.26 * air * air + 0.55 * pow(air, 5.0)) * beat;
	float a = 0.50 * air * air;    // it takes some of what lies behind, or on bright grass red and green are orange, a lamp's
	if (who.z < 0.5) {
		float far = abs(d.x) + abs(d.y);
		if (far <= 2.0 && d.y > -2.0 && abs(d.x) < 2.0) {
			c = (far < 0.5 ? vec3(3.4, 0.95, 0.30) : vec3(2.4, 0.22, 0.08)) * beat;
			a = 1.0;
		} else if ((abs(d.y + 2.0) < 0.5 && abs(d.x) < 2.5) || (abs(d.y + 3.0) < 0.5 && abs(d.x) < 1.5)) {    // the cup
			c = vec3(0.020, 0.012, 0.012) + c * 0.25;
			a = 1.0;
		}
		for (int k = 0; k < 2; k++) {
			float age = fract(t * 0.45 + float(k) * 0.5);
			vec2 s = floor(vec2(sin(age * 6.0 + float(k) * 2.4 + who.x * 9.0) * 2.5, 2.0 + age * 13.0) + 0.5);
			if (d == s && age < 0.8) {
				c = vec3(2.2, 0.30, 0.10) * (1.0 - age);
				a = 1.0 - age;
			}
		}
	}
	ALBEDO = c * night;
	ALPHA = a * night;
}
