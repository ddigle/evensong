shader_type canvas_item;
render_mode unshaded;
#include "finer.gdshaderinc"
// A strip over the picture where that is of whole dots (SkillVfx.look).
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = tint * finer(TEXTURE, UV / TEXTURE_PIXEL_SIZE, ivec4(0, 0, textureSize(TEXTURE, 0)));
}
