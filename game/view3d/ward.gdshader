shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Ward3D: the tie from who keeps a shrine to its top (UV.x 0 at the shrine, 1 at him; UV.y: its side), in the colours of a priest's shield. Unbroken; the
// arrowheads on it run to the shrine and point there: whose doing it is shows in a still picture too. Mixed, not added: violet light over grass by day
// would not be seen.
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

void vertex() {
	vec3 side = normalize(cross(back, INV_VIEW_MATRIX[2].xyz));
	VERTEX = head + back * UV.x + side * UV.y * WIDE / 16.0;    // the node stands at 0
	// as far before its place in depth as a figure's card (card.gdshader), and a little more: its end lies on his chest
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.6, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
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
