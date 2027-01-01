shader_type canvas_item;
// Water on the garden that is painted in the village's land (FieldView, where the picture is of whole dots): the painting under it, darker. As much darker as watered soil
// is than dry (assets/concept/04-env/meadow/soil_dots.py).
const float SHADE = 0.36;

void fragment() {
	COLOR = vec4(0.0, 0.0, 0.0, SHADE);
}
