#include "res://view3d/window.gdshaderinc"
// The hole in a wide dungeon's rock and things about somebody behind them. Where the picture is of whole dots it opens along what is painted there, as a village's wall does, and
// its round edge is a dark cut: by a net of dots it was a grey mesh. It is no larger than he is: a pillar beside him keeps its shape, and its head tells that it stands.
const vec2 HOLE = vec2(0.55, 1.05);    // PROVISIONAL (by eye): how far it is open and where it ends (squares of the hole's own measure)
const float HOLE_TONE = 1.3;         // as solid.gdshaderinc's RIM_TONE: hardly any stone is white
float hole_tone(vec3 c) {
	return HOLE_TONE * sqrt(dot(c, vec3(0.3, 0.6, 0.1)));
}
// How far it is open (0..1) so far (squared) from its middle, at the dot `d`.
float hole_by(float r, vec2 d) {
	if (look_dots > 1.5) {
		return smoothstep(HOLE.y, HOLE.x, r);
	}
	return r < 1.0 || (r < 1.45 && mod(d.x + d.y, 2.0) < 0.5) ? 1.0 : 0.0;
}
// Whether the point `w` of the colour `c` is left out, and what is left of its light if it is not.
bool holed(float by, vec3 c, vec3 w) {
	return look_dots > 1.5 ? opens(by, hole_tone(c), w) : by > 0.5;
}
float hole_cut(float by, vec3 c, vec3 w) {
	return by_cut(by, hole_tone(c), w);
}
