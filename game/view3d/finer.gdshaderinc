// A picture in the flat game's px beside a picture whose dots are a quarter of one (MapCam.dotted): its steps are cut twice into finer ones as it is asked for. A
// quarter of a px takes the colour of the two neighbours it lies between, if those are one and the opposite two are not (the rule known as Scale2x). No colour comes
// in that was not there, and nothing is smeared.

vec4 px_of(sampler2D tex, ivec2 p, ivec4 cell) {
	vec4 c = texelFetch(tex, clamp(p, cell.xy, cell.xy + cell.zw - 1), 0);
	return c.a > 0.0 ? c : vec4(0.0);    // what cannot be seen has its neighbours' colours (the import's fix_alpha_border), each another
}

vec4 half_of(sampler2D tex, ivec2 h, ivec4 cell) {    // cut once: a px has 2x2 of these
	ivec2 p = h >> 1;
	ivec2 to = (h & ivec2(1)) * 2 - 1;    // toward its own corner
	vec4 across = px_of(tex, p + ivec2(to.x, 0), cell);
	vec4 along = px_of(tex, p + ivec2(0, to.y), cell);
	bool cut = across == along && across != px_of(tex, p - ivec2(0, to.y), cell) && along != px_of(tex, p - ivec2(to.x, 0), cell);
	return cut ? across : px_of(tex, p, cell);
}

// What picture `tex` shows at `px` (its own px, and parts of one), of nothing but its `cell` (x, y, w, h).
vec4 finer(sampler2D tex, vec2 px, ivec4 cell) {
	ivec2 p = ivec2(floor(px));
	vec4 c = px_of(tex, p, cell);
	if (c == px_of(tex, p + ivec2(1, 0), cell) && c == px_of(tex, p - ivec2(1, 0), cell) && c == px_of(tex, p + ivec2(0, 1), cell)
			&& c == px_of(tex, p - ivec2(0, 1), cell)) {
		return c;    // nothing to cut: most of a card is empty
	}
	ivec2 q = ivec2(floor(px * 4.0));    // cut twice
	ivec2 h = q >> 1;
	ivec2 to = (q & ivec2(1)) * 2 - 1;
	vec4 across = half_of(tex, h + ivec2(to.x, 0), cell);
	vec4 along = half_of(tex, h + ivec2(0, to.y), cell);
	bool cut = across == along && across != half_of(tex, h - ivec2(0, to.y), cell) && along != half_of(tex, h - ivec2(to.x, 0), cell);
	return cut ? across : half_of(tex, h, cell);
}
