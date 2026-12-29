shader_type spatial;
render_mode cull_disabled, unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// What the game draws over everything that stands (numbers, sparks): Flat3D's second picture, lying in the ground's plane, where it looks as drawn; on
// a new map upright before the camera, a texel for each drawn px (View3D._stand_over).
#include "res://view3d/over.gdshaderinc"
