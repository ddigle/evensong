shader_type canvas_item;
render_mode unshaded, blend_disabled;
// What the flat game draws unshaded (a flame, a lamp's panes) goes onto the cards' sheet with this alpha, by which card.gdshader makes it shine.

void fragment() {
	if (COLOR.a < 0.5) {
		discard;
	}
	COLOR.a = 0.9;
}
