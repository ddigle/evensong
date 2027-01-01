#ifndef SIGNED
#define SIGNED
#include "res://view3d/finer.gdshaderinc"
// Flat3D's signs (warnings, targets, the skills' rings) for what they lie on: the floor (ground.gdshader), a painted land (town/laid.gdshader), what covers either
// (signs.gdshader). They are without light, and a dark line runs round them: a boss's warnings stay readable in the red light he stands in.
uniform sampler2D signs : source_color, filter_linear, repeat_disable;    // only whole px of it are read; the engine wants all that finer() is given sampled one way (laid.gdshader's flat_view)
uniform vec2 flat_at;    // world px of the picture's corner
uniform vec2 flat_size;
uniform bool signs_fine = false;    // the dots of what is seen are finer than its px (MapCam.dotted), and on the turned ground each px is a rhomb: a ring had teeth like a comb's. Its steps are cut into those dots
const float LINE_SHADE = 0.75;    // PROVISIONAL (by eye on boss 1's floor)

// What WarnMask lays there is for those that give way to a warning; the warning itself is drawn by DeepWarn.
vec4 unseen(vec4 c) {
	return c.b > 0.99 && c.r + c.g < 0.01 ? vec4(0.0) : c;
}
float there(ivec2 p, ivec4 whole) {
	return unseen(px_of(signs, p, whole)).a;
}

// The sign at world px `px` (its colour times its alpha); `dark`: how much of the line round it lies there, 1 px wide.
vec4 sign_at(vec2 px, out float dark) {
	dark = 0.0;
	vec2 q = px - flat_at;
	if (min(q.x, q.y) < 0.0 || q.x >= flat_size.x || q.y >= flat_size.y) {
		return vec4(0.0);
	}
	ivec4 whole = ivec4(ivec2(0), textureSize(signs, 0));
	ivec2 p = ivec2(q);
	float line = max(max(there(p + ivec2(1, 0), whole), there(p - ivec2(1, 0), whole)), max(there(p + ivec2(0, 1), whole), there(p - ivec2(0, 1), whole)));
	vec4 s = unseen(px_of(signs, p, whole));
	if (signs_fine) {
		float corners = max(max(there(p + ivec2(1, 1), whole), there(p + ivec2(-1, 1), whole)), max(there(p + ivec2(1, -1), whole), there(p + ivec2(-1, -1), whole)));
		if (max(max(s.a, line), corners) == 0.0) {
			return s;    // nothing near: most of the ground
		}
		s = unseen(finer(signs, q, whole));
		if (s.a < 1.0) {
			line = max(max(unseen(finer(signs, q + vec2(1.0, 0.0), whole)).a, unseen(finer(signs, q - vec2(1.0, 0.0), whole)).a),
					max(unseen(finer(signs, q + vec2(0.0, 1.0), whole)).a, unseen(finer(signs, q - vec2(0.0, 1.0), whole)).a));
		}
	}
	dark = LINE_SHADE * step(0.9, line);
	return s;
}
#endif
