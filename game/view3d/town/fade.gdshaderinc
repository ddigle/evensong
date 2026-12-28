#ifndef TOWN_FADE
#define TOWN_FADE
#include "cam.gdshaderinc"
varying flat float veil_k;    // 1 = the player stands behind the building to which this belongs
const float VX[9] = float[9](2.00, -24.50, 11.50, 15.00, 19.50, 23.00, -14.50, 13.50, 18.50);    // middle of the foot
const float VZ[9] = float[9](-6.70, 0.00, -2.90, -1.35, -2.90, -2.70, -11.20, -14.00, -14.60);
const float VW[9] = float[9](2.95, 2.38, 2.38, 1.99, 2.38, 1.95, 2.55, 2.38, 2.38);    // half its breadth and a little
const float VD[9] = float[9](2.00, 1.54, 1.54, 1.93, 1.54, 1.30, 2.10, 1.54, 1.54);    // half its depth
const float VA[9] = float[9](2.00, 1.54, 1.54, 1.93, 1.54, 1.30, 2.10, 1.54, 1.54);    // hidden from so far behind its middle ..
const float VB[9] = float[9](9.37, 6.31, 7.08, 7.27, 7.27, 4.97, 13.77, 6.31, 7.08);    // .. to so far, tiles
const float VG[9] = float[9](0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.20, 1.20, 1.20);    // height of its floor
const float VT[9] = float[9](4.90, 3.30, 3.70, 3.80, 3.80, 2.60, 8.40, 4.50, 4.90);
float veil_behind(mat4 m, vec3 v) {
	vec3 w = (m * vec4(v, 1.0)).xyz;
	float k = 0.0;
	bool alone_ = false;    // a part that stands at a building's own middle belongs to that one only; anything else (merged pieces, sails) to the one in whose box it lies
	for (int i = 0; i < 9; i++) { alone_ = alone_ || distance(m[3].xz, vec2(VX[i], VZ[i])) < 0.3; }
	for (int i = 0; i < 9; i++) {
		float d = VZ[i] - FEET.z;
		bool his = alone_ ? distance(m[3].xz, vec2(VX[i], VZ[i])) < 0.3 : abs(w.x - VX[i]) < VW[i] - (i == 4 ? -0.05 : 0.20) && abs(w.z - VZ[i]) < VD[i] + (w.y > VG[i] + 1.6 ? 0.50 : 0.10);
		if (his && d > VA[i]) k = max(k, smoothstep(-0.35, 0.15, d + VD[i] - PLAY_EDGE.x - PLAY_EDGE.y * (mix(VG[i], VT[i], 0.45) - FEET.y)));
		if (his && d > VD[i] && FEET.y - VG[i] > 0.9) k = max(k, smoothstep(5.0, 6.4, abs(FEET.x - VX[i])));
		if (abs(FEET.x - VX[i]) > VW[i] || d < VA[i] || d > max(VB[i], PLAY_EDGE.x + PLAY_EDGE.y * (VT[i] + 0.3 - FEET.y) + VD[i] + 0.3)) continue;
		if (his) return 1.0;
	}
	return k;
}
float gate_gone(vec3 her, bool pier) {
	float s = abs(her.x - 1.50);
	float from = 2.0 * PLAY_HIDE + max(s - 2.9, 0.0) * 0.9;
	float t = clamp((20.00 - her.z - from) / 0.65, 0.0, 1.0);
	return t * sqrt(t) * (pier ? smoothstep(3.6, 4.5, s) : 1.0);
}
// only for the play camera's own look (a shadow map looks another way): the player stands behind it, so it is not drawn
bool veil_open(vec3 v, mat4 view, mat4 inv, vec2 px) {
	return veil_k > 0.02 && veil_k > fract(52.9829 * fract(dot(floor(px), vec2(0.06711056, 0.00583715)))) * 0.98 && dot(inv[2].xyz, LOOK_FROM) > 0.995;
}
#endif
