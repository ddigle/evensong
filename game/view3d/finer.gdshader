shader_type canvas_item;
render_mode unshaded;
#include "finer.gdshaderinc"
// A strip over the picture where that is of whole dots (SkillVfx.look). It is the sprite's own picture once more: a function is not given TEXTURE.
uniform sampler2D strip : source_color, filter_nearest, repeat_disable;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = tint * finer(strip, UV * vec2(textureSize(strip, 0)), ivec4(0, 0, textureSize(strip, 0)));
}
