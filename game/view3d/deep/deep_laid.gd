class_name DeepLaid
extends RefCounted
## The old pavement with the nine flames in a corner of some of the second wide dungeon's rooms (its art: nine2_*.png, in the paving's own three pictures).
## picture() is a dot a tile: which tile of the pavement lies there (R, G from 1 on), 0 none. The floor's shader reads it there in place of the paving, so
## earth, moss, sickness and wear go over it as over any stone, and DeepSpots breaks the side toward the room's middle. By rule from how the dungeon was made:
## no edit changes it.

const NAME: String = "nine2"
const WIDE: int = 6  ## IMPL (the art): tiles
## The shader's names for its pictures, and what they are called after NAME.
const PARTS: Dictionary[StringName, String] = {&"laid_paint": "_c", &"laid_shape": "_s", &"laid_middle": "_o"}
## PROVISIONAL (by eye, and asked: in every room it was too much, in the middle it looked like a thing to step on and lay under the marks of blows): so many
## of the rooms have one.
const SHARE: float = 0.5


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


## Its first tiles: never in the boss's room nor in the shrine's.
static func places(plan: DeepPlan) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not plan.second or not is_there():
		return out
	for i: int in plan.rooms.size():
		var r: Rect2i = plan.rooms[i]
		if i == plan.boss_room or i == plan.shrine_room or DeepPlan.hash01(r.position.x + 61, r.position.y + 17) >= SHARE:
			continue
		var first: int = int(DeepPlan.hash01(r.position.x + 5, r.position.y + 301) * 4.0)
		for k: int in 4:
			var at: Vector2i = _corner(r, (first + k) % 4)
			if _free(plan, at):
				out.append(at)
				break
	return out


## Where it lies in corner `k` of room `r`: along the walls, and to the north along the strip under them.
static func _corner(r: Rect2i, k: int) -> Vector2i:
	return Vector2i(r.position.x if k % 2 == 0 else r.end.x - WIDE, r.position.y + 1 if k < 2 else r.end.y - WIDE)


static func _free(plan: DeepPlan, at: Vector2i) -> bool:
	for y: int in range(at.y, at.y + WIDE):
		for x: int in range(at.x, at.x + WIDE):
			if not plan.made_open(x, y) or plan.held(x, y):
				return false
	return true
