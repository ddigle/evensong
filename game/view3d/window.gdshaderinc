#include "res://view3d/by_look.gdshaderinc"
// The round window through what stands before the player: how much of the point `w` is left out so that he shows, seen from `cam`. `hero`: the middle of his body.
float window_at(vec3 w, vec3 cam, vec3 hero_) {
	vec3 ray = hero_ - cam;
	ray /= length(ray);
	vec3 q = w - cam;
	float along = dot(q, ray);
	float off = length(q - ray * along);
	vec2 wide = look_turn.y == 0.0 ? vec2(1.9, 1.05) : vec2(1.35, 0.85);    // PROVISIONAL (by eye): turned (MapCam.MA) he is half as large again in the picture, and a wall at his side stands before him by a corner
	return smoothstep(wide.x, wide.y, off) * smoothstep(0.0, 0.2, by_look(w.xz - hero_.xz).y) * step(hero_.y - 0.2, w.y) * 0.82;    // all that stands before him, however near; nothing lower than his waist
}
