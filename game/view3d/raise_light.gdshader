shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// Raise3D: the shaft of light on the altar that goes up a tier, on a card that faces whoever looks, in the picture's own dots: a few plain tones from the middle out,
// slim shafts beside it, a glow at its foot and, as it opens, the arms of a star. PROVISIONAL (by eye), all of it.
uniform float gone = 0.0;    // 0 .. 1 of its time (Config.ALTAR_RAISE_FLARE_TICKS)
uniform float much = 1.0;    // how wide it is
uniform vec3 white : source_color = vec3(1.0, 0.98, 0.90);
uniform vec3 pale : source_color = vec3(1.0, 0.89, 0.58);
uniform vec3 gold : source_color = vec3(0.98, 0.72, 0.28);
uniform vec3 deep : source_color = vec3(0.86, 0.47, 0.13);
const float WIDE = 21.0;    // dots from its middle to its edge
const float HIGH = 470.0;    // dots to where nothing of it is left
const float ARM = 130.0;
varying vec2 at;    // dots from the altar's top

float by_chance(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	at = VERTEX.xy * 64.0;
	vec4 foot = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(foot.xyz + vec3(VERTEX.xy, 0.0), 1.0);
}

// A shaft `wide` dots to each side of its middle, `x` dots from it: which tone (0 none, 1 deep .. 4 white).
float tone(float x, float wide) {
	float a = abs(x) / max(wide, 0.5);
	return wide < 0.5 ? 0.0 : a < 0.34 ? 4.0 : a < 0.66 ? 3.0 : a < 1.0 ? 2.0 : a < 1.7 ? 1.0 : 0.0;
}

void fragment() {
	vec2 d = floor(at);
	float open = smoothstep(0.0, 0.14, gone) * (1.0 - smoothstep(0.3, 1.0, gone));    // Raise3D.opened
	float wide = WIDE * much * open;
	float beat = floor(gone * 16.0);
	float ragged = by_chance(floor(d.x / 2.0) * 1.7 + beat) - 0.5;    // the edge is of threads that come and go
	float up = HIGH * mix(0.5, 1.0, much) * smoothstep(0.0, 0.16, gone);

	float of = tone(d.x + ragged * wide * 0.2, wide);
	float high = up;
	float low = 0.0;    // where it stands: the slim ones round the altar, so the outer ones lower in the picture
	for (int i = 0; i < 2; i++) {    // and the slim ones beside it, each lower
		float off = abs(d.x) - (i == 0 ? 2.3 : 3.5) * WIDE * much * (0.75 + 0.25 * smoothstep(0.0, 0.5, gone));
		float t = tone(off, wide * (i == 0 ? 0.3 : 0.17));
		if (t > of) {
			of = t;
			high = up * (i == 0 ? 0.62 : 0.4);
			low = i == 0 ? -16.0 : -30.0;
		}
	}
	float left = 1.0 - clamp(d.y / max(high, 1.0), 0.0, 1.0);    // it thins out upward, in steps
	left = ceil(left * 6.0) / 6.0 * step(d.y, high);
	float foot = low < 0.0 ? step(low, d.y) : d.y < 0.0 ? step(length(vec2(d.x, d.y * 2.0)), wide * 1.6) : 1.0;    // the broad one is rounded there
	float alpha = of > 3.5 ? 0.96 : of > 2.5 ? 0.82 : of > 1.5 ? 0.6 : of > 0.5 ? 0.26 : 0.0;
	alpha *= foot * min(left * 1.5, 1.0);
	vec3 hue = of > 3.5 ? white : of > 2.5 ? pale : of > 1.5 ? gold : deep;

	float glow = length(vec2(d.x, d.y * 1.9)) / max(95.0 * much * open, 1.0);
	float g = glow < 0.45 ? 0.34 : glow < 0.72 ? 0.2 : glow < 1.0 ? 0.1 : 0.0;
	if (g > alpha) {
		alpha = g;
		hue = gold;
	}
	float arms = smoothstep(0.0, 0.1, gone) * (1.0 - smoothstep(0.16, 0.44, gone));
	float along = abs(d.x) / max(ARM * much * arms, 1.0);
	float thick = along < 0.35 ? 2.0 : along < 0.7 ? 1.0 : 0.0;
	if (along < 1.0 && abs(d.y - 10.0) <= thick) {
		hue = abs(d.y - 10.0) < 0.5 ? white : pale;
		alpha = max(alpha, along < 0.7 ? 1.0 : 0.7);
	}
	ALBEDO = hue * 1.1;
	ALPHA = alpha;
}
