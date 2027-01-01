shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Snare3D: a rope from who threw it (UV.x 0) to its end (1); UV.y: its side. Two dots wide, laid of two strands, with a dark one on either side; on its way out a loop at its end.
// PROVISIONAL (by eye), all of it.
#include "by_look.gdshaderinc"
uniform vec3 from = vec3(0.0);
uniform vec3 way = vec3(0.0, 1.0, 0.0);
uniform bool there = true;
uniform vec3 cream : source_color = vec3(0.86, 0.77, 0.60);
uniform vec3 hemp : source_color = vec3(0.61, 0.48, 0.32);
uniform vec3 dark : source_color = vec3(0.16, 0.11, 0.07);
const float STRIP = 20.0;    // dots: wide enough for the loop
const float TWIST = 4.0;    // dots of one strand
const vec2 LOOP = vec2(6.0, 3.5);    // half as long, half as wide
varying flat float dots;    // how long all of it is

void vertex() {
	vec3 side = normalize(cross(way, INV_VIEW_MATRIX[2].xyz));
	VERTEX = from + way * UV.x + side * UV.y * STRIP / max(look_dots, 1.0) / 16.0;    // the node stands at 0
	// before the cards it lies on, as ward.gdshader
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.6, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
	vec4 a = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(from, 1.0);
	vec4 b = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(from + way, 1.0);
	dots = length((b.xy / b.w - a.xy / a.w) * 0.5 * VIEWPORT_SIZE);
}

void fragment() {
	float aside = UV.y / max(max(abs(dFdx(UV.y)), abs(dFdy(UV.y))), 1e-6);    // dots, across whichever way it runs the less
	float along = UV.x * dots;
	float end = there ? dots : max(dots - LOOP.x * 2.0, 0.0);    // the rope stops where its loop begins
	bool rope = along <= end && aside > -1.0 && aside <= 1.0;
	bool rim = along <= end && abs(aside) <= 2.0;
	if (!there) {
		vec2 p = vec2((along - dots + LOOP.x) / LOOP.x, UV.y * STRIP / LOOP.y);
		float off = (length(p) - 1.0) * LOOP.y;
		rope = rope || off > -1.2 && off <= 0.2;
		rim = rim || off > -2.2 && off <= 1.2;
	}
	if (!rim) {
		discard;
	}
	ALBEDO = !rope ? dark : mod(along + aside * 2.0, TWIST * 2.0) < TWIST ? cream : hemp;
	ALPHA = rope ? 1.0 : 0.7;
}
