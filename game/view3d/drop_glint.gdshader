shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Now and then a small star over what somebody dropped (FineDrops.glint), in the picture's own dots: so small a thing is not found in the grass by its colour.
uniform vec3 tint : source_color = vec3(1.0);
// PROVISIONAL (by eye): how often and how long (s), how long its arms get (dots), and how much nearer than the thing it is in depth alone (units), before the grass and what lies with it.
const float EVERY = 2.6;
const float LASTS = 0.5;
const float ARM = 3.0;
const float NEARER = 0.9;
varying flat vec2 middle;
varying flat float arm;

void vertex() {
	vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	vec4 m = PROJECTION_MATRIX * v;
	vec4 fore = PROJECTION_MATRIX * (v + vec4(0.0, 0.0, NEARER, 0.0));
	middle = floor((m.xy / m.w * 0.5 + 0.5) * VIEWPORT_SIZE);
	float turn = fract(sin(dot(floor(MODEL_MATRIX[3].xz * 8.0), vec2(12.9898, 78.233))) * 43758.5453);    // each in its own time
	float k = fract(TIME / EVERY + turn) * EVERY / LASTS;
	arm = floor(sin(min(k, 1.0) * PI) * (ARM + 0.99));
	POSITION = k < 1.0 ? vec4((middle + 0.5 + (UV - 0.5) * (ARM * 2.0 + 3.0)) / VIEWPORT_SIZE * 2.0 - 1.0, fore.z / fore.w, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	vec2 d = abs(floor(FRAGCOORD.xy) - middle);
	float out_ = d.x + d.y;
	if (min(d.x, d.y) > 0.0 || out_ > arm) {
		discard;
	}
	ALBEDO = tint * (out_ > 1.0 ? 0.55 : 1.0);
}
