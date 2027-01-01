shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Ward3D: the tie from who keeps a shrine to its top (UV.x 0 at the shrine, 1 at him; UV.y: its side), in the colours of a priest's shield. Unbroken; the
// arrowheads on it run to the shrine and point there: whose doing it is shows in a still picture too. Mixed, not added: violet light over grass by day
// would not be seen.
// Where the picture is of whole dots (look_dots) it is one dot with a dark one on either side: as wide as it was it had twenty, and its heads more than forty.
#include "by_look.gdshaderinc"
uniform vec3 head = vec3(0.0);
uniform vec3 back = vec3(0.0, 1.0, 0.0);    // from the shrine's top to his chest
uniform vec3 edge : source_color = vec3(0.231, 0.122, 0.302);
uniform vec3 pale : source_color = vec3(0.706, 0.576, 0.812);
uniform vec3 core : source_color = vec3(0.937, 0.910, 0.839);
// PROVISIONAL (by eye): px wide with its edges, at the back of a head and between two; px from head to head, and of its length; heads a second.
const float WIDE = 11.0;
const float THIN = 5.0;
const float APART = 20.0;
const float HEAD = 8.0;
const float RUNS = 1.6;
// PROVISIONAL (by eye): the same in dots, and how much of the colours there is there (Ward3D): what shines by itself is seen brighter below ground.
const float STRIP = 16.0;
const float DOTS_APART = 30.0;
const float DOTS_HEAD = 5.0;
const float DOTS_RUN = 1.3;
uniform float dim = 0.6;
varying flat float dots;    // how long all of it is

void vertex() {
	vec3 side = normalize(cross(back, INV_VIEW_MATRIX[2].xyz));
	VERTEX = head + back * UV.x + side * UV.y * (look_dots > 1.5 ? STRIP / look_dots : WIDE) / 16.0;    // the node stands at 0
	// as far before its place in depth as a figure's card (card.gdshader), and a little more: its end lies on his chest
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.6, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
	vec4 from = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(head, 1.0);
	vec4 to = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(head + back, 1.0);
	dots = length((to.xy / to.w - from.xy / from.w) * 0.5 * VIEWPORT_SIZE);
}

// 0: nothing, 1: its edge, 2: the line, 3: a head. `s`: UV, and how it changes from a dot of the picture to the next.
int dotted(vec2 s, mat2 from_dots, vec2 at) {
	mat2 to_dots = inverse(from_dots);
	float aside = abs(s.y) / max(max(abs(from_dots[0].y), abs(from_dots[1].y)), 1e-6);    // across whichever way it runs the less: one dot in every row, or column
	float runs = TIME * DOTS_RUN;
	float tip = (floor(s.x * dots / DOTS_APART + runs) - runs) * DOTS_APART;    // of the head it is on, dots from the shrine
	vec2 way = normalize(to_dots * vec2(1.0, 0.0));
	int seen = aside < 0.5 ? 2 : aside < 1.5 ? 1 : 0;
	for (int i = 0; i < 2; i++) {    // that one, and the one behind it: an edge goes round its tip
		float from = tip + float(i) * DOTS_APART;
		if (from > 0.0 && from + DOTS_HEAD < dots) {
			vec2 d = floor(at) - floor(at + to_dots * (vec2(from / dots, 0.0) - s) + 0.01);    // dots from its tip, which is on a whole one: it keeps its shape as it goes
			float u = dot(d, way);
			float v = abs(dot(d, vec2(-way.y, way.x)));
			if (u > -0.5 && u < DOTS_HEAD && v < 0.6 + u * 0.6) {
				return 3;
			}
			if (u > -1.8 && u < DOTS_HEAD + 1.1 && v < 1.9 + u * 0.6) {
				seen = seen == 2 && u > 0.0 ? 2 : 1;    // the line runs up to it from behind, not to its tip
			}
		}
	}
	return seen;
}

void fragment() {
	if (look_dots > 1.5) {
		int seen = dotted(UV, mat2(dFdx(UV), dFdy(UV)), FRAGCOORD.xy);
		if (seen == 0) {
			discard;
		}
		ALBEDO = (seen == 1 ? edge : seen == 2 ? pale : core) * (seen == 1 ? 1.0 : dim);
		ALPHA = 1.0;
	} else {
		float from_tip = fract(UV.x * length(back) * 16.0 / APART + TIME * RUNS) * APART;    // px, away from the shrine
		bool in_head = from_tip < HEAD;
		float half_px = in_head ? max(from_tip / HEAD * WIDE, THIN) * 0.5 : THIN * 0.5;
		float off = abs(UV.y) * WIDE;    // px from its middle
		if (off > half_px) {
			discard;
		}
		bool rim = off > half_px - 1.2 || (in_head && from_tip > HEAD - 1.2 && off > THIN * 0.5 - 1.2);
		ALBEDO = rim ? edge : (in_head ? core : pale);
		ALPHA = 0.95;
	}
}
