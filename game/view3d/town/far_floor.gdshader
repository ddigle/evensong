shader_type spatial;
render_mode specular_disabled, shadows_disabled, ambient_light_disabled, unshaded;
#include "far.gdshaderinc"
// The dark ground of the wood that is seen behind the village (Town3D.AWAY): it begins dot by dot behind the land's edge.
uniform vec3 ground = vec3(0.018, 0.040, 0.014);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (far_open(max(away, smoothstep(-26.0, -22.0, wp.z)), FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = ground;
}
