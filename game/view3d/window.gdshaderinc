#include "res://view3d/by_look.gdshaderinc"
// The round window through what stands before the player: how much of the point `w` is left out so that he shows, seen from `cam`. `hero`: the middle of his body.
float window_at(vec3 w, vec3 cam, vec3 hero_) {
	vec3 ray = hero_ - cam;
	ray /= length(ray);
	vec3 q = w - cam;
	float along = dot(q, ray);
	float off = length(q - ray * along);
	vec2 wide = look_turn.y == 0.0 ? vec2(1.9, 1.05) : vec2(1.28, 1.0);    // PROVISIONAL (by eye): turned (MapCam.MA) he is half as large again in the picture, and a wall at his side stands before him by a corner
	float most = look_turn.y == 0.0 ? 0.82 : 1.0;    // PROVISIONAL (by eye): there, of whole dots, the leaves that were left are specks on his face and round him: a clean hole, as the houses have
	return smoothstep(wide.x, wide.y, off) * smoothstep(0.0, 0.2, by_look(w.xz - hero_.xz).y) * step(hero_.y - 0.2, w.y) * most;    // all that stands before him, however near; nothing lower than his waist
}
// PROVISIONAL (by eye): so far at the least, so much more for the lightest tone, and for the bays.
const vec3 RIM_FROM = vec3(0.06, 0.42, 0.46);
// How far the window has to be open for a dot of this tone (0 dark .. 1) at `w` to be left out. By a net of dots the rim was a grey seam round the hole; where the
// picture is of whole ones (look_dots > 1.5) it opens along what is painted, the dark between two leaves first, and where all of it is dark in bays as wide as a leaf.
float rim_at(float tone, vec3 w) {
	vec2 to = by_look(w.xz);
	vec2 p = vec2(to.x, w.y - 0.5 * to.y) * 9.0;    // PROVISIONAL (by eye): so many of them to a unit
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9898, 78.233)), dot(i + vec2(1.0, 0.0), vec2(12.9898, 78.233)), dot(i + vec2(0.0, 1.0), vec2(12.9898, 78.233)), dot(i + 1.0, vec2(12.9898, 78.233)))) * 43758.5453);
	return RIM_FROM.x + RIM_FROM.y * clamp(tone, 0.0, 1.0) + RIM_FROM.z * mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}
bool opens(float open_by, float tone, vec3 w) {
	return open_by > RIM_FROM.x && open_by > rim_at(tone, w);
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
