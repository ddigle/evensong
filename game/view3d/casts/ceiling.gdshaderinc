// The light of the skills' pictures is laid on premultiplied, all of it under one ceiling: however many lie over each other, the sum stops at this much of
// their colour, where added light went on till five players' skills at once burned the picture white. One alone in the dark looks as when it was added.
uniform float ceiling = 1.2;    // PROVISIONAL (by eye)

// The ALPHA of `light` (the ALBEDO, everything that makes it fainter multiplied into it): how much of what is behind it gives way.
float gives_way(vec3 light) {
	return clamp(max(light.r, max(light.g, light.b)) / ceiling, 0.0, 1.0);
}
