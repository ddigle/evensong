#ifndef GALE_INC
#define GALE_INC
global uniform float gale;    // the wind over the ordinary (Weather)
// A wind comes in fronts that run with it over the land, so that it is seen to pass: in the turned look no line says so (weather3d.gd). How much of one is at `at_` (units over the
// ground): 0 between two .. 1. PROVISIONAL (by eye), all of it.
float front_at(vec2 at_, float now_) {
	float runs_ = now_ * 1.9 - at_.x * 0.31 - at_.y * 0.08 + 1.2 * sin(at_.y * 0.23 + now_ * 0.17);    // 20 units from one to the next, 6 units in a second
	return smoothstep(-0.1, 0.95, sin(runs_));
}
// How far it bends what stands there: nothing without one, about 1 in a full one.
float bent(vec2 at_, float now_) {
	return gale * mix(0.5, 1.7, front_at(at_, now_));
}
#endif
