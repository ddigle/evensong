shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "by_look.gdshaderinc"
// Weather3D's splashes: a drop has met the ground; two px fly apart over a flat pale line. INSTANCE_CUSTOM.x: when (Weather3D.now), y: how high they fly.
// In a picture of whole dots: a ring runs out on the ground, as flat as it lies there, and three single dots jump from its middle. z: 1 where a foot came down in
// standing water (Weather3D.wade): a wider ring, a second one in it, and seven drops. PROVISIONAL, all numbers (by eye).
const vec2 FIELD = vec2(24.0, 20.0);    // dots; so many of them under where it fell:
const float UNDER = 5.0;
const vec2 FIELD_FOOT = vec2(44.0, 30.0);
const float UNDER_FOOT = 11.0;
const float LASTS = 0.3;    // s
const float LASTS_FOOT = 0.45;
uniform float now = 0.0;
uniform vec3 tone : source_color = vec3(0.7, 0.8, 0.95);
varying flat float k;
varying flat float high;
varying flat vec2 middle;
varying flat float foot;

void vertex() {
	foot = INSTANCE_CUSTOM.z;
	k = (now - INSTANCE_CUSTOM.x) / mix(LASTS, LASTS_FOOT, foot);
	high = INSTANCE_CUSTOM.y;
	float there = step(0.0, k) * step(k, 1.0);
	VERTEX = (INV_VIEW_MATRIX[0].xyz * UV.x * 7.0 + vec3(0.0, 1.27, 0.0) * (UV.y + 0.5) * 5.0) * there / 16.0;    // an instance never turns; 1.27: a px high as the camera sees it
	middle = vec2(0.0);
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (look_dots > 1.5) {
		vec4 m = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
		middle = floor((m.xy / m.w * 0.5 + 0.5) * VIEWPORT_SIZE);
		vec2 field = mix(FIELD, FIELD_FOOT, foot);
		VERTEX = (INV_VIEW_MATRIX[0].xyz * UV.x * field.x + INV_VIEW_MATRIX[1].xyz * ((UV.y + 0.5) * field.y - mix(UNDER, UNDER_FOOT, foot))) * there / (16.0 * look_dots);
		vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		vec4 p = PROJECTION_MATRIX * v;
		vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.3, 1.0);    // in depth alone: the ground would hide its near half
		p.z = q.z / q.w * p.w;
		POSITION = p;
	}
}

// How much of it is at dot `d` from where it fell (to the right, down).
float dots(vec2 d) {
	float away = length(d * vec2(1.0, 2.0));
	float much = step(abs(away - 1.5 - mix(5.5, 16.0, foot) * k), 0.95) * (1.0 - k) * mix(0.45, 0.8, foot);
	much = max(much, foot * step(abs(away - 1.0 - 8.0 * k), 0.95) * (1.0 - k) * 0.5);
	int drops = foot > 0.5 ? 7 : 3;
	for (int i = 0; i < drops; i++) {
		float side = float(i) - 0.5 * float(drops - 1) + 0.9 * (fract(high * (7.3 + 3.1 * float(i))) - 0.5);
		float far = side * 7.0 * k;
		float up = i == 1 ? 7.0 : 5.0;
		float tall = 0.0;
		if (foot > 0.5) {    // the middle ones fly high, and are long at first; the outer ones wide
			far = side * 5.0 * pow(max(k, 0.0), 0.7);
			up = (8.0 - 1.7 * abs(side)) * (0.65 + 0.35 * fract(high * (3.7 + 5.3 * float(i))));
			tall = step(k, 0.35) * step(abs(side), 1.6);
		}
		vec2 off = d - 0.5 - floor(vec2(far, -(1.0 + high) * up * k * (1.0 - k) * 1.6));
		much = max(much, step(abs(off.x), 0.6) * step(abs(off.y + 0.5 * tall), 0.6) * 0.85 * step(k, 0.9));
	}
	return much;
}

void fragment() {
	if (look_dots > 1.5) {
		ALBEDO = tone;
		ALPHA = dots(floor(FRAGCOORD.xy) - middle + 0.5);
		if (ALPHA < 0.05) {
			discard;
		}
	} else {
		vec2 p = floor(vec2(UV.x + 0.5, UV.y + 0.5) * vec2(7.0, 5.0));
		float out_px = abs(p.x - 3.0);
		float far = floor(k * 3.99);
		float up = floor(high * 4.0 * k * (1.0 - k) + 0.5);
		float drop = step(abs(out_px - far), 0.1) * step(abs(p.y - up), 0.1);
		float line = step(out_px, far) * step(p.y, 0.1) * (1.0 - k) * 0.5;
		ALBEDO = tone;
		ALPHA = max(drop * 0.75, line);
		if (ALPHA < 0.05) {
			discard;
		}
	}
}
