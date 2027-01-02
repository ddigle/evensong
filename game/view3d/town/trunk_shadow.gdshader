shader_type spatial;
render_mode unshaded, cull_disabled;
#include "far.gdshaderinc"
// The shadows the trunks cast (meshes that only cast, put in by Town3D.setup): they go with their trees.
varying vec2 on_;

void vertex() {
	on_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (left_out(on_) || far_open(wood_gone(on_.y), FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = vec3(0.0);
}
