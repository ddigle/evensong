// A picture drawn 32 dots to a tile, where the whole picture has 64 (look_dots): a dot of it is two by two of those. Each of the four is given something of its own
// to show: a step of the outline is cut in two (Scale2x, as in finer.gdshaderinc, of tones that need only be near each other), and a leaf has a thin lit upper edge and
// a thin dark line under the next one. The caller reads the dot and its four neighbours; what is not there is vec4(0.0).

#include "res://view3d/by_look.gdshaderinc"
global uniform bool dots_cut;    // not where the graphics card cannot keep up (View3D.cuts_dots): a dot then asks for one of the picture's, not for five

bool cuts() {
	return look_dots > 1.5 && dots_cut;
}

// Whether two dots are one tone: `by` weighs what the picture keeps in its r, g and b.
bool like(vec4 a, vec4 b, vec3 by) {
	return (a.a > 0.5) == (b.a > 0.5) && (a.a <= 0.5 || dot(abs(a.rgb - b.rgb), by) < 1.0);
}

// The colour of the quarter at `part` (0 .. 1 in the dot, y down).
vec4 quarter(vec4 c, vec4 up, vec4 down, vec4 left, vec4 right, vec2 part, vec3 by) {
	vec4 across = part.x < 0.5 ? left : right;
	vec4 along = part.y < 0.5 ? up : down;
	bool cut = like(across, along, by) && !like(across, c, by)
			&& !like(across, part.y < 0.5 ? down : up, by) && !like(along, part.x < 0.5 ? right : left, by);
	return cut ? across : c;
}

// How much lighter (to 1) or darker (to -1) that quarter is than its dot: lighter over a darker one or over nothing, darker above a lighter one.
float brink(vec4 c, vec4 up, vec4 down, vec2 part, vec3 by) {
	float above = up.a > 0.5 ? clamp(dot(c.rgb - up.rgb, by) * 0.5, 0.0, 1.0) : 1.0;
	float below = down.a > 0.5 ? clamp(dot(down.rgb - c.rgb, by) * 0.5, 0.0, 1.0) : 0.0;
	return c.a <= 0.5 ? 0.0 : part.y < 0.5 ? above : -below;
}
