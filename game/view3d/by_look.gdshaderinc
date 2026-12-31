#ifndef BY_LOOK
#define BY_LOOK
global uniform float look_dots;    // how many dots of the picture a px of the flat game is wide where that is of whole ones (MapCam.dotted), else 1
global uniform vec2 look_turn;    // the way a card's breadth lies on the ground (MapCam.yaw)
// A way on the ground (x, z) as the camera has it: x to its right, y toward it.
vec2 by_look(vec2 ground) {
	return vec2(dot(ground, look_turn), dot(ground, vec2(-look_turn.y, look_turn.x)));
}
// How many of its own dots a cast's picture has to a px where one would be too fine to be seen for itself: a grain, a dither on the ground.
float look_grains() {
	return max(look_dots * 0.5, 1.0);
}
#endif
