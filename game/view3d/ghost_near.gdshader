shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;
// Ghost3D through a camera of whole dots, before ghost_seen.gdshader: nothing but how near it is, so that one looks through the nearest of its faces alone.
#include "zone.gdshaderinc"
#include "solid.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;

void fragment() {
	if (crisp(atlas, UV).a < 0.5) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
