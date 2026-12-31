#include "res://view3d/by_look.gdshaderinc"
// The round window through what stands before the player: how much of the point `w` is left out so that he shows, seen from `cam`. `hero`: the middle of his body.
float window_at(vec3 w, vec3 cam, vec3 hero_) {
	vec3 ray = hero_ - cam;
	ray /= length(ray);
	vec3 q = w - cam;
	float along = dot(q, ray);
	float off = length(q - ray * along);
	vec2 wide = look_turn.y == 0.0 ? vec2(1.9, 1.05) : vec2(1.2, 1.02);    // PROVISIONAL (by eye): turned (MapCam.MA) he is half as large again in the picture, and a wall at his side stands before him by a corner
	float most = look_turn.y == 0.0 ? 0.82 : 1.0;    // PROVISIONAL (by eye): there, of whole dots, the leaves that were left are specks on his face and round him: a clean hole, as the houses have
	return smoothstep(wide.x, wide.y, off) * smoothstep(0.0, 0.2, by_look(w.xz - hero_.xz).y) * step(hero_.y - 0.2, w.y) * most;    // all that stands before him, however near; nothing lower than his waist
}
// The same no larger than he is himself, for a thing one is to know by its shape.
float body_at(vec3 w, vec3 cam, vec3 hero_) {
	vec3 ray = normalize(hero_ - cam);
	vec3 off = w - cam;
	off -= ray * dot(off, ray);
	float aside = dot(off, vec3(look_turn.x, 0.0, look_turn.y));
	float up = sqrt(max(dot(off, off) - aside * aside, 0.0));
	return smoothstep(1.0, 0.78, length(vec2(aside / 0.62, up / 0.95))) * smoothstep(0.0, 0.2, by_look(w.xz - hero_.xz).y);    // PROVISIONAL (by eye)
}
