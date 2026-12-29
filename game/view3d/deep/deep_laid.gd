class_name DeepLaid
extends RefCounted
## The round figure of cut stones in the floors of the second wide dungeon's rooms (its art: ring2_*.png, nine burnt-out lamps round a disc, in the paving's
## own three pictures). picture() is a dot a tile: which tile of the figure lies there (R, G from 1 on), 0 none. The floor's shader reads the figure there in place
## of the paving, so earth, moss, sickness and wear go over it as over any stone. By rule from how the dungeon was made: no edit changes it.

const NAME: String = "ring2"
const WIDE: int = 6  ## IMPL (the art): tiles
## The shader's names for its pictures, and what they are called after NAME.
const PARTS: Dictionary[StringName, String] = {&"ring_paint": "_c", &"ring_shape": "_s", &"ring_middle": "_o"}


## Without its art the paving goes on.
static func is_there() -> bool:
	return PARTS.values().all(func(n: String) -> bool: return ResourceLoader.exists(DeepLook.FOLDER + NAME + n + ".png"))


static func picture(plan: DeepPlan) -> Image:
	var out: Image = Image.create_empty(plan.size.x, plan.size.y, false, Image.FORMAT_RG8)
	for at: Vector2i in places(plan):
		for y: int in WIDE:
			for x: int in WIDE:
				out.set_pixel(at.x + x, at.y + y, Color8(x + 1, y + 1, 0))
	return out


## Its first tiles: one in the middle of each room but the boss's and the shrine's.
static func places(plan: DeepPlan) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not plan.second:
		return out
	for i: int in plan.rooms.size():
		var r: Rect2i = plan.rooms[i]
		var at: Vector2i = r.position + (r.size - Vector2i.ONE * (WIDE - 1)) / 2
		if i != plan.boss_room and i != plan.shrine_room and _free(plan, at):
			out.append(at)
	return out


static func _free(plan: DeepPlan, at: Vector2i) -> bool:
	for y: int in range(at.y, at.y + WIDE):
		for x: int in range(at.x, at.x + WIDE):
			if not plan.made_open(x, y) or plan.held(x, y):
				return false
	return true
