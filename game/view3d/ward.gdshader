shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Ward3D: the tie from who keeps a shrine to its top (UV.x 0 at the shrine, 1 at him; UV.y: its side), in the colours of a priest's shield. Unbroken; the
// beads on it run to the shrine. Mixed, not added: violet light over grass by day would not be seen.
uniform vec3 head = vec3(0.0);
uniform vec3 back = vec3(0.0, 1.0, 0.0);    // from the shrine's top to his chest
uniform vec3 edge : source_color = vec3(0.231, 0.122, 0.302);
uniform vec3 pale : source_color = vec3(0.706, 0.576, 0.812);
uniform vec3 core : source_color = vec3(0.937, 0.910, 0.839);
// PROVISIONAL (by eye): px wide with its edges, at a bead and between two; px from bead to bead; beads a second.
const float WIDE = 8.0;
const float THIN = 5.0;
const float BEAD = 18.0;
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
	float bead = 1.0 - abs(fract(UV.x * length(back) * 16.0 / BEAD + TIME * RUNS) * 2.0 - 1.0);
	float half_px = mix(THIN, WIDE, smoothstep(0.45, 0.75, bead)) * 0.5;
	float off = abs(UV.y) * WIDE;    // px from its middle
	if (off > half_px) {
		discard;
	}
	vec3 c = off > half_px - 1.2 ? edge : mix(pale, core, smoothstep(0.55, 0.9, bead));
	ALBEDO = c;
	ALPHA = 0.95;
}
