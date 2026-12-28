shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
// Star3D: the falling star's trail (beam 0) and the light that stands over what it left (beam 1);
// Road3D: a row of glints that climbs over where a lamp is wanted (beam 2). UV.x: along it from its head or foot, UV.y: its side.
uniform float beam = 0.0;
uniform vec3 head = vec3(0.0);
uniform vec3 back = vec3(0.0, 1.0, 0.0);    // from the head along the trail, its whole length
uniform vec3 hue = vec3(1.0);
uniform float there = 1.0;

void vertex() {
	vec3 side = normalize(cross(back, INV_VIEW_MATRIX[2].xyz));
	float wide = beam > 1.5 ? 7.0 : (beam > 0.5 ? 14.0 : 9.0 * (1.0 - 0.75 * UV.x));    // px
	VERTEX = head + back * UV.x + side * UV.y * wide / 16.0;    // the node stands at 0
}

void fragment() {
	float across = 1.0 - abs(UV.y) * 2.0;
	float along = 1.0 - UV.x;
	if (beam > 1.5) {
		float glint = 1.0 - abs(fract(UV.x * 5.0 - TIME * 0.45) * 2.0 - 1.0);    // PROVISIONAL (by eye): five of them, one a tile, how fast they climb
		ALBEDO = hue;
		ALPHA = smoothstep(1.3, 1.5, glint + across) * along * 0.8 * there;
	} else if (beam > 0.5) {
		float pulse = 0.8 + 0.2 * sin(TIME * 2.2);
		ALBEDO = hue;
		ALPHA = pow(across, 1.6) * along * along * 0.42 * pulse * there;
	} else {
		float core = step(0.55, across);
		ALBEDO = mix(hue, vec3(1.0), core) * (1.0 + 2.5 * core * along);
		ALPHA = (0.35 * across + 0.65 * core) * along * along * there;
	}
}
