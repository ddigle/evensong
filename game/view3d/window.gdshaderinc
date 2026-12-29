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

// The same through a foe (card.gdshader), who may stand right before him: only what is over the player's own figure, so that the foe's legs, his weapon and the
// marks over his head stay whole. How far it is open there, 0 to 1; how much an open one leaves out is card.gdshader's `hollow`. PROVISIONAL (by eye): the oval,
// in units of 16 px.
float figure_window_at(vec3 w, vec3 cam, vec3 hero_) {
	vec3 ray = normalize(hero_ - cam);
	vec3 q = w - cam;
	vec3 off = q - ray * dot(q, ray);
	float high = sign(off.y) * length(off.yz) - 0.20;    // `hero` is a little under the middle of his figure
	return smoothstep(1.0, 0.75, length(vec2(off.x / 0.70, high / 0.95))) * step(hero_.z - 0.005, w.z);    // level with him too: either may be drawn first
}
