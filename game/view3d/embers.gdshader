shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
// What a heretic is seen by at night (Embers3D): a coal in an iron cup with two sparks and the red air round it, or that air alone. Dots as large as his own:
// where he is four times as fine (MapCam.dotted), the cup is a picture, a dot of it one of the drawn ones; a tall one's is small and as near as his card: what hides him hides it.
global uniform float shine;
global uniform float look_sine;    // MapCam.sine
const float DOTS = 16.0;    // a unit
uniform bool fine = false;
uniform float air_much = 1.0;    // how much of the red air there is where this draws (Embers3D._apart)
uniform sampler2D coal : source_color, filter_nearest, repeat_disable;    // coal.py's: CELLS of them in a row, under them the small ones
const ivec3 CELL = ivec3(24, 44, 8);
const ivec2 HEART = ivec2(11, 27);    // of a cell: the middle of the coals
varying flat vec3 who;    // his number, how much of him is there, what this is of it (Embers3D.Has)
varying vec2 at;    // dots from it, y up
varying flat vec2 middle;    // the drawn dot it is at, where it is fine

void vertex() {
	who = INSTANCE_CUSTOM.rgb;
	at = VERTEX.xy * DOTS;
	vec3 w = MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	float nearer = 1.1;    // in depth only: neither the ground nor the flowers at his feet cut it off
	if (INSTANCE_CUSTOM.z == 1.0) {
		nearer = 0.55 + INSTANCE_CUSTOM.w + VERTEX.y * look_sine / sqrt(1.0 - look_sine * look_sine);    // just before his card, which stands upright (card.gdshader: 0.5 + fore)
	}
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + nearer, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
	vec4 m = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle = floor((m.xy / m.w * 0.5 + 0.5) * VIEWPORT_SIZE);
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
	c *= air_much;
	a *= air_much;
	if (who.z < 1.5 && fine) {
		bool cup = who.z < 0.5;
		ivec2 q = ivec2(floor(FRAGCOORD.xy) - middle);
		ivec2 on = q + HEART;
		vec3 lit = c * 0.25;
		if (!cup) {    // its air is another's, under it
			c = vec3(0.0);
			a = 0.0;
		}
		if (all(greaterThanEqual(on, ivec2(0))) && all(lessThan(on, CELL.xy))) {
			vec4 dot_there = texelFetch(coal, on + ivec2(int(mod(t * 9.0, float(CELL.z))) * CELL.x, cup ? 0 : CELL.y), 0);
			if (dot_there.a > 0.5) {
				bool burns = dot_there.r > 0.25;    // coal.py: the iron is darker, however it is lit
				c = burns ? dot_there.rgb * vec3(3.4, 2.6, 2.2) * beat : dot_there.rgb + lit;
				a = 1.0;
			}
		}
		for (int k = 0; k < 4; k++) {    // sparks off it
			float age = fract(t * 0.4 + float(k) * 0.25);
			vec2 s = floor(vec2(sin(age * 6.0 + float(k) * 2.4 + who.x * 9.0) * (4.0 + 7.0 * age) + float(k - 1) * 3.0, (cup ? -8.0 : -4.0) - age * 58.0));
			if (vec2(q) == s && age < 0.8) {
				c = vec3(2.6, 0.50, 0.14) * (1.0 - age);
				a = 1.0 - age;
			}
		}
	} else if (who.z < 0.5) {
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
