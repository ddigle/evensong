// What lies on the ground and gives way to a warning (Flat3D.signs, as crumbs.gdshader has it): Flat3D.tell_signs gives these three, in every frame.
uniform sampler2D signs : source_color, filter_nearest, repeat_disable;
uniform vec2 flat_at;
uniform vec2 flat_size = vec2(1.0);

// How much of a warning lies at world px `px`: it, or the dark line ground.gdshader puts round it.
float warned(vec2 px) {
	vec2 q = (floor(px) + 0.5 - flat_at) / flat_size;
	vec2 one = 1.0 / flat_size;
	float beside = max(max(textureLod(signs, q + vec2(one.x, 0.0), 0.0).a, textureLod(signs, q - vec2(one.x, 0.0), 0.0).a),
			max(textureLod(signs, q + vec2(0.0, one.y), 0.0).a, textureLod(signs, q - vec2(0.0, one.y), 0.0).a));
	return max(textureLod(signs, q, 0.0).a, step(0.9, beside));
}
