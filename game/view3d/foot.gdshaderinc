// What a card draws under its foot (a tool that hits the ground, drops from a can) lies on the ground before it, not under it: the part of the card
// below the foot has the depth of the ground there. Cards3D.unit's middle row goes to the foot's height.
instance uniform float under : instance_index(4) = 0.0;    // the part of the card below its foot

// How much nearer (units) the corner `v` of the card is taken than it stands; `uv` with it.
float foot_row(inout vec3 v, inout vec2 uv, float high) {
	if (v.y == 0.5) {
		v.y = under;
		uv.y = 1.0 - under;
	}
	return max(under - v.y, 0.0) * high / 0.62;    // Ground3D.A
}
