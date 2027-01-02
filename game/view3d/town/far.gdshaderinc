#include "cam.gdshaderinc"
// The wood behind the village stands there only for whoever looks at it from the village: beyond the edge the land is open (Town3D.AWAY).
uniform float away = 0.0;    // 1: none of it is left
// The wood along the village's north edge, on its own land (LAND.y to GROVE): whoever is past that edge would have its crowns over the lower half of the picture.
uniform float north = 0.0;    // 1: none of it is left
const float GROVE = -9.0;    // PROVISIONAL (by eye)

// How much of a tree that stands at `z` is gone, crown, trunk and shadow.
float wood_gone(float z) {
	return z < LAND.y ? away : z < GROVE ? north : 0.0;
}

// To the west, the east and the south of the village was a wood too. Its trees were left out for the open land, but what only casts their shadows is still in the scene:
// dark spots lay on the grass up to 17 units out, of nothing one could see. So nothing casts one past where the trees of the village's own land end, trunks and crowns
// (west, north, east, south; test_town3d.gd holds it to their trunks).
const vec4 STANDS = vec4(-30.5, LAND.y, 30.5, 23.5);
bool left_out(vec2 p) {
	return p.y > STANDS.y && (p.x < STANDS.x || p.x > STANDS.z || p.y > STANDS.w);
}

// How much of the grove's shade is left on the ground at `z`.
float grove_shade(float z) {
	return 1.0 - north * (1.0 - smoothstep(GROVE - 1.0, GROVE + 1.0, z));
}

// PROVISIONAL (by eye, three ways side by side): so high (units) a crown is from where it is gone last to where it is gone first.
const float CROWN_HIGH = 2.6;
// Where the picture is of whole dots a tree goes from its top down, a clump of leaves at a time: at any moment what is left is a lower tree. A net of holes over all of
// it (far_open) was left standing as a grey-green gauze wherever somebody stopped half way. How much of the tree is gone before what is `up` over its crown's middle is,
// the crown `tall` from end to end; and whether that is gone when `k` of the tree is.
float from_top(float up, float tall) {
	return 0.5 - up / tall;
}
bool sunk_to(float k, float goes) {
	return k >= 1.0 || k > clamp(goes, 0.04, 0.96);
}

bool far_open(float k, vec2 px) {
	return k > 0.02 && k > fract(52.9829 * fract(dot(floor(px), vec2(0.06711056, 0.00583715)))) * 0.98;
}
