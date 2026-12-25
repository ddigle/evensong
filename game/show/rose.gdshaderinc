// Skill show: a rose window of nine petals. p: -1..1, y up. Returns the glass's colour; a: 0 stone, 1 glass. `lit`: how many petals burn.
float rose_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
vec3 rose_hue(float i) {
	float k = mod(i, 3.0);
	return k < 0.5 ? vec3(0.16, 0.5, 1.5) : k < 1.5 ? vec3(1.5, 0.2, 0.42) : vec3(1.6, 1.0, 0.24);
}
float rose_drop(float u, float v, float cut) {    // a petal: narrow at the hub, round at its end
	float w = mix(0.05, 0.15, clamp((v - 0.22) / 0.32, 0.0, 1.0)) - cut;
	return max(step(length(vec2(u, v - 0.54)), 0.15 - cut), step(abs(u), w) * step(0.22 + cut, v) * step(v, 0.54));
}
vec4 rose_glass(vec2 p, float lit) {
	float r = length(p);
	float ang = fract(atan(p.x, p.y) / 6.28318);
	float i = floor(ang * 9.0 + 0.5);
	float da = (ang * 9.0 - i) / 9.0 * 6.28318;
	i = mod(i, 9.0);
	vec4 c = vec4(0.0);
	float on = 1.0;
	if (r < 0.155) {
		c = vec4(r < 0.075 ? vec3(1.7, 1.5, 1.05) : vec3(1.6, 1.0, 0.24), 1.0);
		on = step(0.5, lit);
	}
	vec2 q = vec2(r * sin(da), r * cos(da));
	if (rose_drop(q.x, q.y, 0.0) > 0.5) {
		on = clamp(lit - i, 0.0, 1.0);
		c = vec4(rose_hue(i), 1.0);
		if (rose_drop(q.x * 1.7, (q.y - 0.5) * 1.5 + 0.5, 0.0) > 0.5) {
			c.rgb = mix(c.rgb, vec3(1.6, 1.45, 1.1), 0.6);
		} else if (rose_drop(q.x * 1.45, (q.y - 0.5) * 1.32 + 0.5, 0.0) > 0.5) {
			c.a = 0.0;    // the lead round the inner pane
		}
	}
	float j = floor(ang * 18.0 + 0.5);
	float dj = (ang * 18.0 - j) / 18.0 * 6.28318;
	float ro = length(vec2(r * sin(dj), r * cos(dj) - 0.815));
	if (ro < 0.092) {
		on = clamp(lit - floor(mod(j, 18.0) / 2.0), 0.0, 1.0);
		c = vec4(mod(j, 2.0) < 0.5 ? vec3(0.2, 1.15, 0.62) : rose_hue(floor(j / 2.0) + 1.0), step(0.02, abs(ro - 0.05)));
	}
	float dk = (fract(ang * 9.0) - 0.5) / 9.0 * 6.28318;
	if (length(vec2(r * sin(dk), r * cos(dk) - 0.64)) < 0.042) {
		on = clamp(lit - floor(ang * 9.0), 0.0, 1.0);
		c = vec4(1.6, 1.4, 0.9, 1.0);
	}
	c.rgb *= mix(0.1, 1.0, on);
	return c;
}
