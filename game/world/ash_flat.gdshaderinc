#ifndef ASH_FLAT_INC
#define ASH_FLAT_INC
// What stands for the corrupted land in the flat picture of a view in whole dots (wild_edge.gdshader), till ash.gdshaderinc puts its own dots there: one colour (sRGB),
// and this much of it. What is missing to a whole is how the one who reads it knows how much of the land is still to be seen under what was drawn over it.
const vec3 ASH_FLAT = vec3(0.294, 0.255, 0.235);
const float ASH_SHARE = 0.957;
#endif
