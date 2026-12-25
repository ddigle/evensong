class_name PillarArt
extends RefCounted
## M12a: where a boss pillar's picture stands (● game-concept §12 R49; the pictures: LeaderArt.pillar, SaintArt.pillar): its opaque bottom row
## (BOTTOM_ROW) on its tile's bottom row of pixels, its column (CENTRE_X) on the tile's middle.

const SIZE: Vector2i = Vector2i(32, 64)
const BOTTOM_ROW: int = 61
const CENTRE_X: int = 16
## M12c-fix: the cracks' lit edges are drawn again unshaded over the picture at this alpha (combat/boss_fight_view.gd), so the states can be
## told apart in the dark. IMPL alpha.
const GLINT_ALPHA: float = 0.55


## The top-left (world px) of the picture standing on tile `c`.
static func origin(c: Vector2i) -> Vector2i:
	return Vector2i(c.x * Config.TILE + Config.TILE / 2 - CENTRE_X, (c.y + 1) * Config.TILE - 1 - BOTTOM_ROW)
