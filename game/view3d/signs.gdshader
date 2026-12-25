shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
#include "zone.gdshaderinc"
// Flat3D's signs (warnings, targets, rings) once more over what covers the ground: the pond's water, its ice, the jetty's planks. As ground.gdshader has them.
uniform sampler2D signs : source_color, filter_nearest, repeat_disable;
uniform vec2 flat_at;     // world px of the picture's corner
uniform vec2 flat_size;
varying vec3 at;

const float LINE_SHADE = 0.75;    // ground.gdshader's

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = (floor(flat_px(at)) + 0.5 - flat_at) / flat_size;
	vec2 in_view = step(vec2(0.0), q) * step(q, vec2(1.0));
	vec4 s = textureLod(signs, q, 0.0) * in_view.x * in_view.y;
	vec2 one = 1.0 / flat_size;
	float line = max(max(textureLod(signs, q + vec2(one.x, 0.0), 0.0).a, textureLod(signs, q - vec2(one.x, 0.0), 0.0).a),
			max(textureLod(signs, q + vec2(0.0, one.y), 0.0).a, textureLod(signs, q - vec2(0.0, one.y), 0.0).a));
	float a = s.a + (1.0 - s.a) * LINE_SHADE * step(0.9, line) * in_view.x * in_view.y;
	if (a < 0.004) {
		discard;
	}
	ALBEDO = s.rgb / a;
	ALPHA = a;
}
