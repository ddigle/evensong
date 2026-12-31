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
instance uniform float as_far : instance_index(11) = 0.0;
// > 0: its picture is in the flat game's px and the dots of what is seen are finer: its steps are cut into those (finer.gdshaderinc).
instance uniform float coarse : instance_index(12) = 0.0;

vec4 on_screen(mat4 projection, vec3 v) {
	return projection * vec4(v.xy, as_far > 0.0 ? -as_far : v.z, 1.0);
}
