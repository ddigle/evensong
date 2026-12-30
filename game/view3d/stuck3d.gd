class_name Stuck3D
extends MultiMeshInstance3D
## View only: an arrow that met a wall, a tree or a pillar stays in it a while, and one that flew its whole way stands in the ground: the fight leaves its
## traces, and he sees by them where he shot past (docs/design/combat.md, "박힌 화살"). The crossbows' too, darker than any that still flies. Nothing else
## knows of them: nobody picks one up, none is saved or sent. A guest sees them by the ends of the shots he is told of anyway.
## All in one draw (stuck.gdshader). What it stood in gone, it goes too. A warning on the ground lies over them: the flat game's by that shader, a wide
## dungeon's (DeepWarn) for being drawn after them.

## PROVISIONAL (to be seen: 4 and 8): how long one stays, the last of it fading (seconds). Static, for the films.
static var stays: float = 8.0
## Of that, one in the ground: it looks like one to pick up (eight of eight asked said so, however it was drawn), and is gone before many go for it.
const GROUND: float = 0.5
const FADE: float = 1.0
## The most at once: then the oldest goes. PROVISIONAL.
const MOST: int = 24
## PROVISIONAL (by eye): how light they are beside one that flies, which shines by itself; a foe's darker still, from the moment it stands.
const MINE: float = 0.85
const FOES: float = 0.5
## The player's own in the ground, that has less of a dark line round it to stand out by (stuck.gdshader). By eye on the old floors and the drawn ones.
const MINE_DOWN: float = 1.35
## How far (px) from its picture's middle toward its point it shows in a wall: the rest is inside.
const IN_WALL: float = 3.0
## In the ground it has a picture of its own (standing()): LONG px of it out of the ground, FEATHER of them its feathers, with a notch between. The flying
## one, its point cut off, was taken for a hammer, a bone or an axe. BACK: from where it goes in to the picture's middle.
const LONG: int = 14
const FEATHER: float = 5.0
const BACK: float = 7.0
## PROVISIONAL (by eye): one whose way is over goes on so far (px) and so long (seconds) till it stands, pointing down by so much (radians).
const FALLS_PX: float = 8.0
const FALLS: float = 0.1
const DOWN: float = 0.95
## A trunk is thinner than its tile: so far (px) from its middle an arrow stands in it.
const TRUNK: float = 4.0
## How much higher than it flew (px) one after another stands in a wall: shots along one line do not lie on each other.
const UNEVEN: Array[float] = [0.0, 2.0, -2.0, 1.0, -1.0]
const SIDE: float = 19.0  # stuck.gdshader's CELL
const ENEMY: float = 32.0  # its picture; from STANDS on standing()'s: the player's, then the foes'
const STANDS: float = 64.0
const WOOD: Array[Color] = [Color("ce965e"), Color("ae7344")]  # as the flying ones have them: the shaft, and it between the feathers
const FEATHERS: Array[Color] = [Color("f9edd5"), Color("f1ddb3")]
const FEATHERS_FOE: Array[Color] = [Color("c42a24"), Color("8f1a1a")]
const LINE: Color = Color("19100f")

class Arrow:
	extends RefCounted
	var at: Vector2  # where it goes in (world px on the ground), and how high over it
	var high: float
	var way: Vector2
	var foes: bool
	var cell: Vector2i  # what it stands in; NONE: the ground
	var born: float
	var from: Vector2  # one that comes down: from here
	var place: Transform3D  # as it is drawn now (_lay), and stuck.gdshader's INSTANCE_CUSTOM: a run without a window keeps neither
	var look: Color

const NONE: Vector2i = Vector2i(-1, -1)

static var _look: ShaderMaterial
static var _standing: ImageTexture

var arrows: Array[Arrow] = []
var debris: Debris3D  # what flies as one stops (null: nothing)
var _ground: Ground3D
var _data: WorldData
var _arena: Arena
var _shots: Dictionary[int, Arena.Shot] = {}
var _bolts: Dictionary[int, BossFight.Bolt] = {}
var _charging: Dictionary[int, Vector2] = {}  # which way
var _clock: float = 0.0
var _stood: int = 0


func _init() -> void:
	name = &"Stuck3D"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func setup(data: WorldData, ground: Ground3D) -> void:
	_data = data
	_ground = ground
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = View3D.shader("res://view3d/stuck.gdshader")
		_look.set_shader_parameter(&"arrows", ShotArt.sheet("arrow"))
		_look.set_shader_parameter(&"standing", standing())
		_look.set_shader_parameter(&"enemy", HereticArt.texture(HereticArt.text(HereticArt.fx_row("bolt"), "file")))
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2.ONE * SIDE * Ground3D.PX
	q.material = _look
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	multimesh = mm


## The frame's look at arena `a`: what flew the last time and flies no more stands where it stopped.
func follow(a: Arena, flat: Flat3D, delta: float) -> void:
	_clock += delta
	if a != _arena:
		_arena = a
		_shots.clear()
		_bolts.clear()
		_charging.clear()
	if a != null:
		var shots: Dictionary[int, Arena.Shot] = {}
		for s: Arena.Shot in a.shots:
			shots[s.id] = s
		for id: int in _shots:
			if shots.has(id):
				continue
			var s: Arena.Shot = _shots[id]
			if s.kind == Combat.Kind.ARROW:
				ended(s.pos, s.dir, s.stopped_by, false)
			elif debris != null:
				light_ended(s.pos, s.dir, s.stopped_by)
		_shots = shots
		var bolts: Dictionary[int, BossFight.Bolt] = {}
		for b: BossFight.Bolt in a.bolts:
			bolts[b.id] = b
		for id: int in _bolts:
			if bolts.has(id):
				continue
			var b: BossFight.Bolt = _bolts[id]
			ended(b.pos, b.dir, b.stopped_by, true)
			if b.stopped_by == "light" and debris != null and a.safe != null:
				debris.stopped_by_light(b.pos, Config.SHOT_DRAW_LIFT_PX, a.safe.center)
		_bolts = bolts
		if debris != null:
			_charges(a)
	arrows = arrows.filter(func(s: Arrow) -> bool: return _clock - s.born < stay_of(s) and (s.cell == NONE or _holds(s.cell)))
	visible = not arrows.is_empty()
	if not visible:
		return
	if flat != null:
		_look.set_shader_parameter(&"signs", flat.signs.get_texture())
		_look.set_shader_parameter(&"flat_at", flat.corner)
		_look.set_shader_parameter(&"flat_size", Vector2(flat.size))
	_lay()


## An arrow (`foes`: a crossbow's) that flew along `way` ended at `at` by `why` (Arena.Shot.stopped_by): in a wall, a tree or a pillar it stays, and where its
## way was over it comes down, if there is ground. In whoever it hit, on a table, a shrine or the light's edge none does.
func ended(at: Vector2, way: Vector2, why: String, foes: bool) -> void:
	var s: Arrow = Arrow.new()
	s.way = way
	s.foes = foes
	s.born = _clock
	s.cell = NONE
	s.from = at
	if why in ["wall", "pillar"]:
		if not _strikes(s, at):
			return
		s.high = Config.SHOT_DRAW_LIFT_PX + UNEVEN[_stood % UNEVEN.size()]
		_stood += 1
		if debris != null:
			debris.chips(_data, s.cell, s.at, s.high, way)
	elif why == "spent":
		s.at = at + way * FALLS_PX
		if not _free(s.at):
			s.at = at
		if not _free(s.at):
			return
	else:
		return
	arrows.append(s)
	if arrows.size() > MOST:
		arrows.pop_front()


## A bolt of light that flew along `way` ended at `at` by `why`: it breaks on whatever stopped it but a foe, whom it hit, and is over with its way.
func light_ended(at: Vector2, way: Vector2, why: String) -> void:
	if why in ["wall", "pillar"]:
		for px: int in range(-Config.TILE / 2, Config.TILE / 2 + 1):
			var c: Vector2i = Aim.cell_of(at + way * px)
			if Combat.blocks_line(_data, c) or _holds(c):
				debris.shards(at + way * px, Config.SHOT_DRAW_LIFT_PX, way, true)
				return
	if why in ["wall", "pillar", "spent"]:
		debris.shards(at, Config.SHOT_DRAW_LIFT_PX, way, why != "spent")


## Whether arrow `s`, which stopped at `at`, has something to stand in, and then what and where it goes in: the first edge on its way. It stopped a little
## past that, or before it (a guest's picture of it up to a step).
func _strikes(s: Arrow, at: Vector2) -> bool:
	for px: int in range(-Config.TILE / 2, Config.TILE / 2 + 1):
		var c: Vector2i = Aim.cell_of(at + s.way * px)
		if _holds(c):
			s.cell = c
			s.at = at + s.way * px
			if _data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE:
				var trunk: Vector2 = (Vector2(c) + Vector2(0.5, 0.75)) * Config.TILE
				var side: Vector2 = s.way.orthogonal()
				s.at = trunk - s.way * TRUNK + side * clampf((at - trunk).dot(side), -TRUNK, TRUNK) * 0.75
			return true
		if Combat.blocks_line(_data, c):
			return false
	return false


## A charge that the altar's light ended goes to shards there as a bolt does.
func _charges(a: Arena) -> void:
	for h: HereticSim in a.heretics:
		if h.charging():
			_charging[h.id] = h.attack_dir
		elif _charging.has(h.id):
			if a.light_before(h, _charging[h.id]):
				var out: Vector2 = (h.pos - a.safe.center).normalized()
				debris.stopped_by_light(a.safe.center + out * a.safe.radius, Config.SHOT_DRAW_LIFT_PX, a.safe.center)
			_charging.erase(h.id)


static func stay_of(s: Arrow) -> float:
	return stays * (GROUND if s.cell == NONE else 1.0)


func _holds(c: Vector2i) -> bool:
	if not _data.in_bounds(c):
		return false
	return Walls.blocks(_data, c) or _data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE \
			or _data.boss_fight != null and _data.boss_fight.pillar_at(c) >= 0


func _free(at: Vector2) -> bool:
	var c: Vector2i = Aim.cell_of(at)
	return _data.in_bounds(c) and not Movement.is_blocked(_data, c)


## How `s` lies in the picture (radians, clockwise from the right) `k` (0..1) of the way from its flight to where it stands: along the way it flew, or pointing down.
static func lies(s: Arrow, k: float) -> float:
	var flew: float = Ground3D.lies_at(s.way)
	if s.cell != NONE:
		return flew
	var seen: Vector2 = Ground3D.on_screen(s.way) * cos(DOWN) + Vector2(0.0, sin(DOWN) * cos(MapCam.now.angle) / MapCam.now.rise)
	return lerp_angle(flew, seen.angle(), k)


func _lay() -> void:
	var up: float = 1.0 / MapCam.now.rise
	for i: int in arrows.size():
		var s: Arrow = arrows[i]
		var age: float = _clock - s.born
		var k: float = 1.0 if s.cell != NONE else clampf(age / FALLS, 0.0, 1.0)
		var angle: float = lies(s, k)
		var column: int = posmod(roundi(angle / TAU * ShotArt.DIRS), ShotArt.DIRS)
		var stands: bool = s.cell == NONE and k >= 1.0
		var turned: bool = s.foes and not stands
		if not turned:
			angle = TAU * column / ShotArt.DIRS
		var picture: float = STANDS + column + (ShotArt.DIRS if s.foes else 0) if stands else ENEMY if s.foes else float(column)
		var at: Vector2 = s.at if s.cell != NONE else s.from.lerp(s.at, k)
		var high: float = s.high if s.cell != NONE else lerpf(Config.SHOT_DRAW_LIFT_PX, 0.0, k)
		# its middle: back from where it goes in, along the picture
		var back: Vector2 = Vector2.from_angle(angle) * (IN_WALL if s.cell != NONE else BACK * k)
		var turn: Basis = Basis(Vector3.BACK, -angle) if turned else Basis.IDENTITY
		var where: Vector3 = _ground.at(at, high * up) + Vector3(-back.x, back.y * up, 0.0) * Ground3D.PX
		s.place = Transform3D(Basis.from_scale(Vector3(1.0, up, 1.0)) * turn, where)
		s.look = Color(picture, clampf((stay_of(s) - age) / FADE, 0.0, 1.0), FOES if s.foes else MINE_DOWN if stands else MINE, IN_WALL if s.cell != NONE else SIDE)
		multimesh.set_instance_transform(i, s.place)
		multimesh.set_instance_custom_data(i, s.look)
	multimesh.visible_instance_count = arrows.size()


## An arrow in the ground, dot by dot: a column for each of ShotArt.DIRS ways it points, a row for whose it is. Its line is thinned by the shader (STANDS_LINE).
static func standing() -> ImageTexture:
	if _standing != null:
		return _standing
	var side: int = int(SIDE)
	var im: Image = Image.create_empty(side * ShotArt.DIRS, side * 2, false, Image.FORMAT_RGBA8)
	for k: int in ShotArt.DIRS:
		var out: Vector2 = -Vector2.from_angle(TAU * k / ShotArt.DIRS)  # of the ground
		var foot: Vector2i = Vector2i.ONE * (side / 2) - Vector2i((out * BACK).round())
		var dots: Dictionary[Vector2i, int] = {}  # 0, 1: WOOD; 2, 3: the feathers
		for y: int in side:
			for x: int in side:
				var d: Vector2 = Vector2(Vector2i(x, y) - foot)
				var off: float = d.cross(out)
				var end: float = LONG + absf(off) * 0.7
				if absf(off) > 0.4 and absf(off) < 1.75 and d.dot(out) >= end - FEATHER and d.dot(out) <= end - 0.2:
					dots[Vector2i(x, y)] = 2 if (off > 0.0) == (out.x > 0.0) else 3
		var step: Vector2 = out / maxf(absf(out.x), absf(out.y))
		for i: int in roundi((LONG - 0.5) / step.length()) + 1:
			dots[foot + Vector2i((step * i).round())] = 0 if i * step.length() < LONG - FEATHER else 1
		for d: Vector2i in dots:
			for o: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT] as Array[Vector2i]:
				if not dots.has(d + o) and Vector2(d + o - foot).dot(out) > -0.6:
					_dot(im, k, d + o, LINE, LINE)
		for d: Vector2i in dots:
			var c: int = dots[d]
			_dot(im, k, d, WOOD[c] if c < 2 else FEATHERS[c - 2], WOOD[c] if c < 2 else FEATHERS_FOE[c - 2])
	_standing = ImageTexture.create_from_image(im)
	return _standing


static func _dot(im: Image, column: int, at: Vector2i, mine: Color, foes: Color) -> void:
	var side: int = int(SIDE)
	if Rect2i(0, 0, side, side).has_point(at):
		im.set_pixel(column * side + at.x, at.y, mine)
		im.set_pixel(column * side + at.x, side + at.y, foes)
