// What a card draws under its foot (a tool that hits the ground, drops from a can) lies on the ground before it, not under it: the part of the card
// below the foot has the depth of the ground there. Cards3D.unit's middle row goes to the foot's height.
global uniform float look_sine;    // MapCam.sine, not the map's depth: the ground seen behind a px of the card lies where the camera looks, however deep the map is
instance uniform float under : instance_index(4) = 0.0;    // the part of the card below its foot

// How much nearer (units) the corner `v` of the card is taken than it stands; `uv` with it.
float foot_row(inout vec3 v, inout vec2 uv, float high) {
	if (v.y == 0.5) {
		v.y = under;
		uv.y = 1.0 - under;
	}
	return max(under - v.y, 0.0) * high / look_sine;
}

// > 0: every row of the card is drawn as large as what is this far away (Cards3D._lay). It stands upright, so its head is nearer to the eye than its feet, and
// the dots of a picture that has the screen's own would not lie on them. How near it is stays as it is.
// < 0: a dot of its sheet is one of the picture's (Cards3D: what grows and what was dropped, which go to their dots here, for they are not laid anew every frame).
instance uniform float as_far : instance_index(11) = 0.0;
// > 0: its picture is in the flat game's px and the dots of what is seen are finer: its steps are cut into those (finer.gdshaderinc).
instance uniform float coarse : instance_index(12) = 0.0;

vec4 on_screen(mat4 projection, vec3 v) {
	return projection * vec4(v.xy, as_far > 0.0 ? -as_far : v.z, 1.0);
}

// The corner `v` of such a card whose foot is at `foot` (both before the eye), in a picture of `size` dots.
vec4 on_dots(mat4 projection, vec3 v, vec3 foot, vec2 size) {
	const float DOTS = 64.0;    // to a unit: MapCam.DOTS_PX * Config.TILE
	vec4 f = projection * vec4(foot, 1.0);
	vec2 at = floor((f.xy / f.w * 0.5 + 0.5) * size + 0.5) + (v.xy - foot.xy) * DOTS * sign(vec2(projection[0][0], projection[1][1]));
	return vec4((at / size * 2.0 - 1.0) * f.w, f.z, f.w);
}
