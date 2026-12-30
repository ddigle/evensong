shader_type spatial;
render_mode unshaded, cull_disabled;
#include "far.gdshaderinc"
// The shadows the trunks cast (meshes that only cast, put in by Town3D.setup): they go with their trees.
varying float z_;

void vertex() {
	z_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	if (far_open(wood_gone(z_), FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = vec3(0.0);
}
