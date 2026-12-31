#ifndef WARNED
#define WARNED
// What lies on the ground, grows on it or shades it and gives way to a warning (Flat3D.signs, as crumbs.gdshader has it): Flat3D.tell_signs gives these four, in every frame.
uniform sampler2D signs : source_color, filter_nearest, repeat_disable, hint_default_transparent;
uniform vec2 flat_at;
uniform vec2 flat_size = vec2(1.0);
uniform bool signs_any = true;    // there is something on it: else nothing is asked for (Flat3D.any)

// How much of a warning lies at world px `px`: it, or the dark line ground.gdshader puts round it.
float warned(vec2 px) {
	if (!signs_any) {
		return 0.0;
	}
	vec2 q = (floor(px) + 0.5 - flat_at) / flat_size;
	vec2 one = 1.0 / flat_size;
	float beside = max(max(textureLod(signs, q + vec2(one.x, 0.0), 0.0).a, textureLod(signs, q - vec2(one.x, 0.0), 0.0).a),
			max(textureLod(signs, q + vec2(0.0, one.y), 0.0).a, textureLod(signs, q - vec2(0.0, one.y), 0.0).a));
	return max(textureLod(signs, q, 0.0).a, step(0.9, beside));
}

// The world px of the ground, `high` units up, that lies behind place `p` for whoever looks from `eye`. `from`: flat_origin, `deep`: ground_depth (zone.gdshaderinc).
vec2 ground_behind(vec3 p, vec3 eye, float high, vec2 from, float deep) {
	vec3 way = p - eye;
	vec2 on = p.xz + way.xz * (high - p.y) / min(way.y, -0.01);
	return on * vec2(16.0, 16.0 * deep) + from;
}
#endif
