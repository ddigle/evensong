shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
#include "foot.gdshaderinc"
#include "finer.gdshaderinc"
// The see-through px of a card (a halo, a fading bag): over the solid ones, without light.
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
instance uniform vec4 cell : instance_index(0);    // the same places as in card.gdshader: one mesh has them both
instance uniform float there : instance_index(2) = 1.0;    // card.gdshader's
instance uniform float gone : instance_index(3) = 0.0;    // too: below 0, so much is still wanting of who comes

void vertex() {
	float down = foot_row(VERTEX, UV, length(MODEL_MATRIX[1].xyz));
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = as_far < 0.0 ? on_dots(PROJECTION_MATRIX, v.xyz, (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz, VIEWPORT_SIZE) : on_screen(PROJECTION_MATRIX, v.xyz);
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.55 + down, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	vec2 px = clamp(UV * cell.zw, vec2(0.01), cell.zw - 0.01) + cell.xy;
	vec4 c = coarse > 0.0 ? finer(sheet, px, ivec4(cell)) : textureLod(sheet, px / vec2(textureSize(sheet, 0)), 0.0);
	if (c.a < 0.02 || c.a >= 0.5) {
		discard;
	}
	ALBEDO = c.rgb / c.a;
	ALPHA = c.a * there * (1.0 + min(gone, 0.0));
}
