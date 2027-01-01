shader_type canvas_item;
render_mode blend_disabled;
// What stands for a floor piece in the flat picture of a view in whole dots (BuildView.run_paved), till ash.gdshaderinc puts its own dots there: as for the corrupted
// land, whatever lies under it.
#include "ash_flat.gdshaderinc"

void fragment() {
	COLOR = vec4(ASH_FLAT * ASH_SHARE, ASH_SHARE);
}
