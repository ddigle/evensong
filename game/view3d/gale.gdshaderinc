#ifndef GALE_INC
#define GALE_INC
#include "res://view3d/by_look.gdshaderinc"
global uniform float gale;    // the wind over the ordinary (Weather)
// A wind comes in fronts that run with it over the land, so that it is seen to pass: in the turned look no line says so (weather3d.gd). How much of one is at `at_` (units over the
// ground): 0 between two .. 1. PROVISIONAL (by eye), all of it. Whole turns in
// the hour after which TIME starts again.
float front_at(vec2 at_, float now_) {
	float runs_ = now_ * 1.90066 - at_.x * 0.31 - at_.y * 0.08 + 1.2 * sin(at_.y * 0.23 + now_ * 0.1693);    // 20 units from one to the next, 6 units in a second
	return smoothstep(-0.1, 0.95, sin(runs_));
}
// How much of the wind comes so: none in any other look, nor of the little that rain has (Weather3D.BLOWS_AT), all of a full one.
float windy() {
	return look_dots > 1.5 ? smoothstep(0.4, 0.8, gale) : 0.0;
}
// How far it bends what stands there, where it is windy(): about 1 in a full one.
float bent(vec2 at_, float now_) {
	return gale * mix(0.5, 1.7, front_at(at_, now_));
}
#endif
