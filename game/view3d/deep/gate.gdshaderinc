#ifndef DEEP_GATE
#define DEEP_GATE
// The round window that opens in the rock over a wide dungeon's stairs about people behind it: rock.gdshader, and what else is drawn in that rock.
#include "res://view3d/by_look.gdshaderinc"
#include "res://view3d/deep/hole.gdshaderinc"
uniform vec4 gate = vec4(0.0);    // the rock round the stairs (x0, z0, x1, z1): the only one that stands up before a floor to its north
uniform vec4 folk[12];       // x, z, half width, height of each
uniform int many = 0;
#ifdef STANDS
// A pillar that stands in a room (DeepLook.standing): from the south it opens about who is behind it as the other dungeons' do (things.gdshader). Where the picture is of whole dots
// he shows through (Cards3D._by_pillar).
float gate_by(vec3 at, vec3 eye) {
	float by = 0.0;
	for (int i = 0; i < many && look_dots < 1.5; i++) {
		vec2 near = by_look(at.xz - folk[i].xy);
		if (near.y < 0.25 || at.y < 0.35) { continue; }
		vec3 p = at + (at - eye) * near.y / by_look(eye.xz - at.xz).y;
		vec2 w = vec2(by_look(p.xz - folk[i].xy).x / folk[i].z, (p.y - folk[i].w * 0.5) / (folk[i].w * 0.62));
		by = max(by, hole_by(dot(w, w), floor(vec2(at.x + at.z, at.y) * 32.0)));
	}
	return by;
}
#else
float gate_by(vec3 at, vec3 eye) {
	// from the south only its top hides anybody, and its front with the arch stays whole; with the ground turned he may stand behind its front and its side, to its west too
	bool aslant = look_turn.y != 0.0;
	vec4 g = gate + (aslant ? vec4(-0.4, -0.4, 0.4, 0.4) : vec4(0.0));    // and the stones that stand out of them
	if (at.x <= g.x || at.x >= g.z || at.z <= g.y || at.z >= g.w || at.y <= 0.35) { return 0.0; }
	float by = 0.0;
	for (int i = 0; i < many; i++) {
		if (aslant ? folk[i].x > gate.z || folk[i].y > gate.w : folk[i].y > gate.y + 0.1) { continue; }
		float near = by_look(at.xz - folk[i].xy).y;
		vec3 p = at + (at - eye) * near / by_look(eye.xz - at.xz).y;
		vec2 w = vec2(by_look(p.xz - folk[i].xy).x / folk[i].z, (p.y - folk[i].w * 0.5) / (folk[i].w * 0.62));
		float r = dot(w, w);
		vec2 dot_ = floor(vec2(at.x + at.z, at.y) * 32.0);
		if (near > 0.0) { by = max(by, hole_by(r, dot_)); }
	}
	return by;
}
#endif
// The same for its passage's day and its light: from the south he is never seen through them. They give way as soon as the darkest stone before them does.
bool arch_open(vec3 at, vec3 eye) { return look_turn.y != 0.0 && gate_by(at, eye) > RIM_FROM.x; }
#endif
