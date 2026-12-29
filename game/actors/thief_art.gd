class_name ThiefArt
extends RefCounted
## docs/design/combat.md "시프", view only: his swings out of the sword's own sheet (RigData), as he has no picture of his own yet: its frames in another
## order (PLAYS), and one made here (ARC_UP): the arc of the frame that cuts, turned to go back up, on the one with the sword raised.

const ARC_UP: int = 8
## PROVISIONAL (by eye): which frame of the sheet each frame of the action shows. "up", the second blade of a pair: from low, where the first one ended,
## up to where the next one starts. His skills by their ids: each arc on a frame that lands; HUSK has none, he ducks out of it.
const PLAYS: Dictionary[StringName, Array] = {&"up": [5, 4, ARC_UP, 1, 0, 0, 0, 0], &"slip_behind": [1, 1, 1, 1, 2, 3, 4, 5],
	&"flurry": [1, 2, 5, ARC_UP, 1, 2, 5, ARC_UP], &"finisher": [0, 1, 1, 2, 3, 4, 5, 5],
	&"shadow_chain": [1, 2, 3, 5, 5, 5, 5, 4], &"shed_skin": [0, 5, 5, 5, 5, 4, 0, 0]}
## The sheet's frames the made one is of, and the arc's two colours: the blade's too, but round that there is a dark line.
const RAISED: int = 1
const ARC: int = 2
const ARC_COLOURS: Array[Color] = [Color8(0xd3, 0xd5, 0xd8), Color8(0xa1, 0xa0, 0xa0)]
const LINE: Color = Color8(0x19, 0x10, 0x0f)
## PROVISIONAL (by eye): what the arc of the side view is turned round (px of the cell).
const PIVOT: Vector2i = Vector2i(32, 40)

static var _made: Texture2D = null


## How the action of player `p` that frame `frame` starts is drawn (&"": as it is).
static func play_of(p: Player, frame: NetProtocol.InputFrame) -> StringName:
	if PLAYS.has(frame.skill):
		return frame.skill
	return &"up" if frame.skill.is_empty() and Thief.blades(p, frame.item) and Thief.second(p.skills) else &""


## Shows frame `f` of a sword's action on `c` as `play` has it.
static func show(c: Character, play: StringName, f: int) -> void:
	var order: Array = PLAYS[play]
	var shows: int = order[f]
	c.show_action(RigData.Anim.SWORD, RAISED if shows == ARC_UP else shows, sheet_up() if shows == ARC_UP else null)


## The sword's sheet with the made frame in the place of RAISED (its clothes, anchors and size are that frame's).
static func sheet_up() -> Texture2D:
	if _made == null:
		var from: Image = RigData.sheet(RigData.Anim.SWORD, Config.THIEF_LOOK).get_image().duplicate()
		if from.is_compressed():
			from.decompress()
		from.convert(Image.FORMAT_RGBA8)
		var to: Image = from.duplicate()
		for row: int in from.get_height() / RigData.cell(RigData.Anim.SWORD):
			_turn_arc(from, to, row)
		_made = ImageTexture.create_from_image(to)
	return _made


## The arc's pixels in its cell of row `row`: the largest patch of its colours.
static func arc(from: Image, row: int) -> Array[Vector2i]:
	var cell: Rect2i = RigData.body_rect(row, ARC, RigData.Anim.SWORD)
	var left: Dictionary[Vector2i, bool] = {}
	for y: int in cell.size.y:
		for x: int in cell.size.x:
			var c: Color = from.get_pixelv(cell.position + Vector2i(x, y))
			if ARC_COLOURS.any(func(a: Color) -> bool: return a.is_equal_approx(c)) and not _lined(from, cell, Vector2i(x, y)):
				left[Vector2i(x, y)] = true
	var best: Array[Vector2i] = []
	while not left.is_empty():
		var patch: Array[Vector2i] = [left.keys()[0]]
		left.erase(patch[0])
		var i: int = 0
		while i < patch.size():
			for by: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)] as Array[Vector2i]:
				if left.erase(patch[i] + by):
					patch.append(patch[i] + by)
			i += 1
		if patch.size() > best.size():
			best = patch
	return best


static func _lined(from: Image, cell: Rect2i, q: Vector2i) -> bool:
	return [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(by: Vector2i) -> bool:
		return Rect2i(Vector2i.ZERO, cell.size).has_point(q + by) and from.get_pixelv(cell.position + q + by).is_equal_approx(LINE))


## Seen from the front and from behind it goes from side to side: mirrored. From the side it comes down before him: turned over the diagonal, thin at
## the knees and thick over the head.
static func _turn_arc(from: Image, to: Image, row: int) -> void:
	var cell: Rect2i = RigData.body_rect(row, RAISED, RigData.Anim.SWORD)
	for q: Vector2i in arc(from, row):
		var at: Vector2i = PIVOT + Vector2i(PIVOT.y - q.y, PIVOT.x - q.x) if row == RigData.sheet_row(RigData.Dir.EAST) else Vector2i(cell.size.x - 1 - q.x, q.y)
		if Rect2i(Vector2i.ZERO, cell.size).has_point(at):
			to.set_pixelv(cell.position + at, from.get_pixelv(RigData.body_rect(row, ARC, RigData.Anim.SWORD).position + q))
