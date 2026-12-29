// The light of the skills' pictures is laid on premultiplied, all of it under one ceiling: however many lie over each other, the sum stops at this much of
// their colour, where added light went on till five players' skills at once burned the picture white. One alone in the dark looks as when it was added.
uniform float ceiling = 1.2;    // PROVISIONAL (by eye)
// With several players' skills in one place (crowd 0..1, CastFx.crowd) it comes down to this, and no sheet of light is brighter by itself either.
uniform float low = 0.7;    // PROVISIONAL (by eye)
uniform float crowd = 0.0;

float brightest(vec3 light) {
	return max(light.r, max(light.g, light.b));
}
// One sheet's `light`, everything that makes it fainter multiplied into it: its ALBEDO.
vec3 held(vec3 light) {
	return light * mix(1.0, min(1.0, low / max(brightest(light), 0.001)), crowd);
}
// The ALPHA of that ALBEDO: how much of what is behind it gives way.
float gives_way(vec3 light) {
	return clamp(brightest(light) / mix(ceiling, low, crowd), 0.0, 1.0);
}
