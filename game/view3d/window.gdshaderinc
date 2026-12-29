// The round window through what stands before the player: how much of the point `w` is left out so that he shows, seen from `cam`. `hero`: the middle of his body.
float window_at(vec3 w, vec3 cam, vec3 hero_) {
	vec3 ray = hero_ - cam;
	float far = length(ray);
	ray /= far;
	vec3 q = w - cam;
	float along = dot(q, ray);
	float off = length(q - ray * along);
	return smoothstep(1.9, 1.05, off) * step(along, far - 0.9) * step(hero_.y - 0.2, w.y) * 0.82;    // nothing lower than his waist
}
