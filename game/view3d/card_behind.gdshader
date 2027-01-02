shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled, depth_test_inverted, fog_disabled;
stencil_mode read, compare_not_equal, 2;    // the sheet's cards leave a 2 (Cards3D.marking): nobody shows through another
#include "foot.gdshaderinc"
#include "finer.gdshaderinc"
// A heretic's shape where a tree, a house or a rise of the ground hides him: only at night, dark with a red edge (Embers3D).
global uniform float shine;
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform bool marked = false;    // his own lights and darks are left in the red: a mask is a mask (MapCam.dotted)
instance uniform vec4 cell : instance_index(0);    // the same places as in card.gdshader: one mesh has them both
instance uniform float there : instance_index(2) = 1.0;    // card.gdshader's
instance uniform float gone : instance_index(3) = 0.0;    // too: below 0, so much is still wanting of who comes
instance uniform vec3 brand : instance_index(8) = vec3(0.0);    // too

void vertex() {
	float down = foot_row(VERTEX, UV, length(MODEL_MATRIX[1].xyz));
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = on_screen(PROJECTION_MATRIX, v.xyz);
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 1.6 + down, 1.0);    // what is this near before him hides him without it: flowers, the grass he stands in
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	vec2 size = vec2(textureSize(sheet, 0));
	vec2 px = clamp(UV * cell.zw, vec2(0.01), cell.zw - 0.01) + cell.xy;
	vec4 c = coarse > 0.0 ? finer(sheet, px, ivec4(cell)) : textureLod(sheet, px / size, 0.0);
	float night = smoothstep(1.0, 1.9, shine) * brand.z * there * (1.0 + min(gone, 0.0));
	if (c.a < 0.5 || night < 0.01) {
		discard;
	}
	vec2 here = floor(px) + 0.5;
	float inside = 1.0;    // his edge is the strongest
	for (int i = 0; i < 4; i++) {
		inside = min(inside, step(0.5, textureLod(sheet, (here + vec2(i < 2 ? float(i * 2 - 1) : 0.0, i < 2 ? 0.0 : float(i * 2 - 5))) / size, 0.0).a));
	}
	float light = marked ? clamp(1.35 * sqrt(dot(c.rgb, vec3(0.3, 0.5, 0.2))) - 0.12, 0.0, 1.0) : 0.0;    // the folds of dark cloth too
	ALBEDO = mix(vec3(0.85, 0.07, 0.04), mix(vec3(0.13, 0.012, 0.012), vec3(0.95, 0.20, 0.13), light), inside);
	ALPHA = night * mix(0.75, marked ? mix(0.44, 0.52, light) : 0.50, inside);
}
