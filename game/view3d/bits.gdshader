shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
// A bit of stone that flies (Debris3D), lit like what it broke off.
instance uniform vec3 tint = vec3(0.5);

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ALBEDO = tint;
	EMISSION = tint * zone_light(flat_px(w));
}
