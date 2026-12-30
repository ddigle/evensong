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

// How much of the grove's shade is left on the ground at `z`.
float grove_shade(float z) {
	return 1.0 - north * (1.0 - smoothstep(GROVE - 1.0, GROVE + 1.0, z));
}

bool far_open(float k, vec2 px) {
	return k > 0.02 && k > fract(52.9829 * fract(dot(floor(px), vec2(0.06711056, 0.00583715)))) * 0.98;
}
