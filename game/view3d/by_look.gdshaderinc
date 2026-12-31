#ifndef BY_LOOK
#define BY_LOOK
global uniform vec2 look_turn;    // the way a card's breadth lies on the ground (MapCam.yaw)
// A way on the ground (x, z) as the camera has it: x to its right, y toward it.
vec2 by_look(vec2 ground) {
	return vec2(dot(ground, look_turn), dot(ground, vec2(-look_turn.y, look_turn.x)));
}
#endif
