shader_type canvas_item;
render_mode unshaded;
// What fills the circles on the ground up (WarnFills). Each layer over a px covers it by `ink`'s alpha, but no more than DEEPEST do.
const int MOST = 32;    // WarnFills.MOST
const int DEEPEST = 2;    // 1.4 times what one covers: under three one saw neither his feet nor his shade
uniform vec4 circles[MOST];    // x, y, how far it is full (world px)
uniform int others = 0;    // the first so many are drawn by somebody else
uniform int count = 0;
uniform vec4 ink = vec4(0.0);
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 px = floor(at) + 0.5;
	int before = 0;
	int all = 0;
	for (int i = 0; i < count; i++) {
		if (distance(px, circles[i].xy) < circles[i].z) {
			all++;
			before += i < others ? 1 : 0;
		}
	}
	COLOR = vec4(ink.rgb, 1.0 - pow(1.0 - ink.a, float(min(all, DEEPEST) - min(before, DEEPEST))));
}
