#ifndef DEEP_GATE
#define DEEP_GATE
// The round window that opens in the rock over a wide dungeon's stairs about people behind it: rock.gdshader, and what else is drawn in that rock.
#include "res://view3d/by_look.gdshaderinc"
uniform vec4 gate = vec4(0.0);    // the rock round the stairs (x0, z0, x1, z1): the only one that stands up before a floor to its north
uniform vec4 folk[12];       // x, z, half width, height of each
uniform int many = 0;
bool gate_open(vec3 at, vec3 eye) {
	// from the south only its top hides anybody, and its front with the arch stays whole; with the ground turned he may stand behind its front and its side, to its west too
	bool aslant = look_turn.y != 0.0;
	vec4 g = gate + (aslant ? vec4(-0.4, -0.4, 0.4, 0.4) : vec4(0.0));    // and the stones that stand out of them
	if (at.x <= g.x || at.x >= g.z || at.z <= g.y || at.z >= g.w || at.y <= 0.35) { return false; }
	for (int i = 0; i < many; i++) {
		if (aslant ? folk[i].x > gate.z || folk[i].y > gate.w : folk[i].y > gate.y + 0.1) { continue; }
		float near = by_look(at.xz - folk[i].xy).y;
		vec3 p = at + (at - eye) * near / by_look(eye.xz - at.xz).y;
		vec2 w = vec2(by_look(p.xz - folk[i].xy).x / folk[i].z, (p.y - folk[i].w * 0.5) / (folk[i].w * 0.62));
		float r = dot(w, w);
		vec2 dot_ = floor(vec2(at.x + at.z, at.y) * 32.0);
		if (near > 0.0 && (r < 1.0 || (r < 1.45 && mod(dot_.x + dot_.y, 2.0) < 0.5))) { return true; }
	}
	return false;
}
// The same for the arch, its passage's day and its light: from the south he is never seen through them.
bool arch_open(vec3 at, vec3 eye) { return look_turn.y != 0.0 && gate_open(at, eye); }
#endif
