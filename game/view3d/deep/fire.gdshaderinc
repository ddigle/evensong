// Shared by the wide dungeons' shaders (fire.gdshaderinc).
vec3 fire(vec3 colour, float att) {
	vec3 l = att * colour / PI;
	if (colour.r < colour.b * 1.5) { return l; }
	float e = max(l.r, l.g);
	l *= 2.7 / (1.0 + 3.1 * e) * smoothstep(0.035, 0.17, e) * (1.0 + 0.20 * exp(-pow((e - 0.80) / 0.14, 2.0)));
	vec3 warmth = mix(vec3(1.45, 0.62, 0.24), vec3(1.18, 0.93, 0.70), smoothstep(0.06, 0.26, e));
	return l * mix(warmth, vec3(1.0), smoothstep(0.30, 0.85, e));
}
