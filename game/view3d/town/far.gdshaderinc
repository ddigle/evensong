// The wood behind the village stands there only for whoever looks at it from the village: beyond the edge the land is open (Town3D.AWAY).
uniform float away = 0.0;    // 1: none of it is left

bool far_open(float k, vec2 px) {
	return k > 0.02 && k > fract(52.9829 * fract(dot(floor(px), vec2(0.06711056, 0.00583715)))) * 0.98;
}
