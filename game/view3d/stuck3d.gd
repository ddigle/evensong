class_name Stuck3D
extends MultiMeshInstance3D
## View only: an arrow that met a wall, a tree or a pillar stays in it a while, and one that flew its whole way stands in the ground: the fight leaves its
## traces, and he sees by them where he shot past (docs/design/combat.md, "박힌 화살"). The crossbows' too, darker than any that still flies. Nothing else
## knows of them: nobody picks one up, none is saved or sent. A guest sees them by the ends of the shots he is told of anyway.
## Through a camera of whole dots (MapCam.dotted) it draws all that flies as well, four times as fine (ShotArt's "fine", fine_arrow.gdshader,
## fine_flight.gdshader): the arrows, the holy light, the thrown bottles, what a strike brings down out of the sky, a loose roof's stones and a
## boss's pillar's, what the corrupted saint throws and the leader's fire.
## All that stand in one draw (stuck.gdshader). What it stood in gone, it goes too. A warning on the ground lies over them: the flat game's by that shader, a wide
## dungeon's (DeepWarn) for being drawn after them.

## PROVISIONAL (to be seen: 4 and 8): how long one stays, the last of it fading (seconds). Static, for the films.
static var stays: float = 8.0
## Of that, one in the ground: it looks like one to pick up (eight of eight asked said so, however it was drawn), and is gone before many go for it.
const GROUND: float = 0.5
const FADE: float = 1.0
## The most at once: then the oldest goes. PROVISIONAL.
const MOST: int = 24
const FLYING: int = 96  # and of those that fly: any more are not drawn. PROVISIONAL (a full fight had 14 at once; a strike brings seven, a pillar or a loose roof eight)
## PROVISIONAL (by eye): how light they are beside one that flies, which shines by itself; a foe's darker still, from the moment it stands.
const MINE: float = 0.85
const FOES: float = 0.5
## The player's own in the ground, that has less of a dark line round it to stand out by (DARK, FAINT). By eye on the old floors and the drawn ones.
const MINE_DOWN: float = 1.35
## How far (px) from its picture's middle toward its point it shows in a wall: the rest is inside.
const IN_WALL: float = 3.0
## In the ground it has a picture of its own (standing()): the flying one, its point cut off, was taken for a hammer, a bone or an axe. BACK: px from where it
## goes in to the picture's middle.
const BACK: float = 8.0
## It leans one of two ways, for dots that fall clean: two up for one aside, or one for one, and never stands upright (a brush, or a spade). Of each: how many
## dots of its shaft are seen, and from which of them a barb of two dots grows to each side. The gaps between them say that they are feathers.
const LEANS: Array[Vector4i] = [Vector4i(16, 9, 11, 13), Vector4i(13, 7, 9, 11)]
const BARBS_LEFT: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(-2, 0)]
const BARBS_RIGHT: Array[Array] = [[Vector2i(1, -1), Vector2i(1, -2)], [Vector2i(0, -1), Vector2i(0, -2)]]
## PROVISIONAL (by eye): one whose way is over goes on so far (px) and so long (seconds) till it stands, pointing down by so much (radians).
const FALLS_PX: float = 8.0
const FALLS: float = 0.1
const DOWN: float = 0.95
## A trunk is thinner than its tile: so far (px) from its middle an arrow stands in it.
const TRUNK: float = 4.0
## A crossbow's that a swing knocked out of the air (Swat) goes over and over off to a side, KNOCKED_PX in KNOCKED seconds and KNOCKED_UP px higher on its way
## than one that falls, lies there and is gone LIES seconds after the blow. PROVISIONAL (by eye).
const KNOCKED: float = 0.36
const KNOCKED_PX: float = 24.0
const KNOCKED_UP: float = 9.0
const LIES: float = 1.4
const FLAT: float = 0.3  # so much off the level it lies in the picture (radians)
## How much higher than it flew (px) one after another stands in a wall: shots along one line do not lie on each other.
const UNEVEN: Array[float] = [0.0, 2.0, -2.0, 1.0, -1.0]
const SIDE: float = 27.0  # stuck.gdshader's CELL
const ENEMY: float = 32.0  # its picture; from STANDS on standing()'s: the player's, then the foes'
const STANDS: float = 64.0
## Of the fine sheet alone, its cells after the arrows' four rows: the potions (Potions.Effect; ShotArt.FLASK_FRAMES turns each), the heretics' fire, the holy
## light, the rocks (each shape's turns), what a root spits, what the corrupted saint throws.
const FLASKS: int = 4 * ShotArt.DIRS
const BOMBS: int = FLASKS + 3 * ShotArt.FLASK_FRAMES
const LIGHTS: int = 5 * ShotArt.DIRS
const LIGHT_FRAMES: int = 8
const ROCKS: int = LIGHTS + LIGHT_FRAMES
const ROCK_SHAPES: int = 3
const ROCK_TURNS: int = 4
const SPITS: int = ROCKS + ROCK_SHAPES * ROCK_TURNS
const SPIT_FRAMES: int = 8
const CLOTS: int = SPITS + SPIT_FRAMES
const CLOT_FRAMES: int = 4
const BALLS: int = ShotArt.DIRS * 6  # the seventh row: the leader's ball of fire
const BALL_FRAMES: int = 8
const BALL_STEP_PX: float = 5.5  # of its way for each picture: three ticks
const BLAZES: int = 3  # its trail's colours (fine_tail.gdshaderinc), in the place of Arrow.charm
## What one leaves behind it in the air (fine_tail.gdshaderinc), and how wide that is drawn (px).
enum Trail { NONE, FLAME, LIGHT, RAIN, ROCK, SLIME, WISP, CLOT }
## The element on the weapon it left is told with it: so many times one more than its place in Element.ALL. An arrow has a WISP for it alone, the holy light's tail
## ends in its colour; a skill's has none.
const CHARMED: int = 8
const AIR: float = 48.0
## PROVISIONAL (by eye): px the holy light goes for each of its frames, and the fire for each of its; ticks for each of a falling rock's turns.
const LIGHT_STEP_PX: float = 7.0
const SPIT_STEP_PX: float = 6.0
const BURN_STEP_PX: float = 12.0
const ROCK_TICKS: int = 4
## The same: ticks for each of a clot's frames, and how many dots of what it drags behind it come out of it in one; and how far over where it lands its middle is (px).
const CLOT_TICKS: int = 4
const CLOT_DRAGS: float = 9.0
const CLOT_HALF: float = 5.0
## Out of the sky (px): how far over the ground an arrow's middle is as its point touches it, and a rock's; and how much higher than the first (of its height)
## each of the next three begins, that they do not come down as one.
const ARROW_HALF: float = 7.5
const ROCK_HALF: float = 4.0
const LATER: float = 0.12
const WOOD: Array[Color] = [Color("ce965e"), Color("ae7344")]  # as the flying ones have them: the shaft, and it between the feathers
const FEATHERS: Array[Color] = [Color("f9edd5"), Color("f1ddb3")]
const FEATHERS_FOE: Array[Color] = [Color("c42a24"), Color("8f1a1a")]
const LINE: Color = Color("19100f")
## How much there is of the dark line round one in the ground, on the side away from the light and on the other: only what one can touch has all of it, all round
## (eight of eight asked wanted to pick the arrow up), and these are the floor's. PROVISIONAL (by eye), and so is its shade on the ground.
const DARK: float = 0.7
const FAINT: float = 0.3
const HOLE: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
const SHADE: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2)]

class Arrow:
	extends RefCounted
	var at: Vector2  # where it goes in (world px on the ground), and how high over it
	var high: float
	var way: Vector2
	var foes: bool
	var cell: Vector2i  # what it stands in; NONE: the ground
	var born: float
	var from: Vector2  # one that comes down: from here
	var turns: float  # one knocked away: how far it turns on its way (radians)
	var place: Transform3D  # as it is drawn now (_lay), and stuck.gdshader's INSTANCE_CUSTOM: a run without a window keeps neither
	var look: Color
	var picture: float = -1.0  # of one that flies: its cell of the fine sheet; and how far it has flown (dots), which way (radians, in the picture)
	var flown: float = 0.0
	var late: Vector2  # how far it is drawn from where the tick has it
	var angle: float = 0.0
	var trail: Trail = Trail.NONE
	var charm: int = -1  # in Element.ALL: what is on the weapon it left; -1: nothing

const NONE: Vector2i = Vector2i(-1, -1)

static var _look: ShaderMaterial
static var _fine: ShaderMaterial
static var _flight: ShaderMaterial
static var _standing: ImageTexture

var arrows: Array[Arrow] = []
var flying: Array[Arrow] = []  # as they are drawn now: none but in whole dots
## The way of each that flies (x, y, px high), by what it is, its id and which of several; and those of the last frame.
var _ways: Dictionary[Vector3i, TickWay] = {}
var _had: Dictionary[Vector3i, TickWay] = {}
var _between: bool = true  # false: a guest's (TickWay.on)
enum Flies { BOLT, SPIT, BOMB, SHOT, FLASK, RISE, FALL, STONE, LOB, CLOT, FIRE }
var debris: Debris3D  # what flies as one stops (null: nothing)
var _ground: Ground3D
var _data: WorldData
var _arena: Arena
var _shots: Dictionary[int, Arena.Shot] = {}
var _bolts: Dictionary[int, BossFight.Bolt] = {}
var _charging: Dictionary[int, Vector2] = {}  # which way
var _left: Dictionary[int, Vector3] = {}  # by a strike's or a zone's id: _left_at
var _clock: float = 0.0
var _stood: int = 0
var _air: MultiMeshInstance3D = MultiMeshInstance3D.new()  # those that fly


func _init() -> void:
	name = &"Stuck3D"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	_air.name = &"Air"
	_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_air)


func setup(data: WorldData, ground: Ground3D) -> void:
	_data = data
	_ground = ground
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = View3D.shader("res://view3d/stuck.gdshader")
		_look.set_shader_parameter(&"arrows", ShotArt.sheet("arrow"))
		_look.set_shader_parameter(&"standing", standing())
		_look.set_shader_parameter(&"enemy", HereticArt.texture(HereticArt.text(HereticArt.fx_row("bolt"), "file")))
		_fine = _dotted("res://view3d/fine_arrow.gdshader")
		_flight = _dotted("res://view3d/fine_flight.gdshader")
	multimesh = many(MOST, _look, SIDE)
	_air.multimesh = many(FLYING, _flight, AIR)
	(_air.multimesh.mesh as QuadMesh).subdivide_depth = 1  # its middle row goes to the ground's height (fine_arrow.gdshaderinc)
	_flight.set_shader_parameter(&"reach", AIR / 2.0 * Ground3D.PX)


static func _dotted(by: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader(by)
	m.set_shader_parameter(&"fine", ShotArt.sheet("fine"))
	m.set_shader_parameter(&"dots", MapCam.DOTS_PX)
	return m


static func many(count: int, look: ShaderMaterial, side: float) -> MultiMesh:
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2.ONE * side * Ground3D.PX
	q.material = look
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = count
	mm.visible_instance_count = 0
	return mm


## The frame's look at arena `a`: what flew the last time and flies no more stands where it stopped. `view`: whose pictures of the shots may stand aside.
func follow(a: Arena, flat: Flat3D, delta: float, view: CombatView = null) -> void:
	_clock += delta
	if a != _arena:
		_arena = a
		_shots.clear()
		_bolts.clear()
		_charging.clear()
		_ways.clear()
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
			if b.stopped_by == "struck":
				knocked(b)
			else:
				ended(b.pos, b.dir, b.stopped_by, true)
			if b.stopped_by == "light" and debris != null and a.safe != null:
				debris.stopped_by_light(b.pos, Config.SHOT_DRAW_LIFT_PX, a.safe.center)
		_bolts = bolts
		if debris != null:
			_charges(a)
	arrows = arrows.filter(func(s: Arrow) -> bool: return _clock - s.born < stay_of(s) and (s.cell == NONE or _holds(s.cell)))
	_see_flying(a, view)
	visible = not arrows.is_empty() or not flying.is_empty()
	if not visible:
		return
	material_override = _fine if MapCam.now.dotted else null
	if flat != null and MapCam.now.dotted:
		flat.tell_signs([_fine] as Array[ShaderMaterial])
	elif flat != null:
		_look.set_shader_parameter(&"signs", flat.signs.get_texture())
		_look.set_shader_parameter(&"flat_at", flat.corner)
		_look.set_shader_parameter(&"flat_size", Vector2(flat.size))
	_lay()


## Whether what flies is drawn here, not by CombatView and HereticKindsView.
static func draws() -> bool:
	return MapCam.now.dotted


func _see_flying(a: Arena, view: CombatView) -> void:
	flying.clear()
	if a == null or not draws():
		_ways.clear()
		return
	_between = not a.casts.mirror
	_had = _ways
	_ways = {}
	for b: BossFight.Bolt in a.bolts:  # first: if there are too many, he sees those that come at him
		var aside: Vector2 = view.aside_of_bolt(b) if view != null else Vector2.ZERO
		_flies(Vector3i(Flies.BOLT, b.id, 0), b.pos + MapCam.now.on_map(aside * Vector2(1.0, 0.0)), ENEMY + ShotArt.column_of(b.dir), Config.SHOT_DRAW_LIFT_PX - aside.y)
	for b: BossFight.Bolt in a.spits:
		var aside: Vector2 = view.aside_of_bolt(b) if view != null else Vector2.ZERO
		_trails(_flies(Vector3i(Flies.SPIT, b.id, 0), b.pos + MapCam.now.on_map(aside * Vector2(1.0, 0.0)), SPITS + int(b.pos.distance_to(b.origin) / SPIT_STEP_PX) % SPIT_FRAMES,
			Config.SHOT_DRAW_LIFT_PX - aside.y), Trail.SLIME, b.dir, b.pos - b.origin)
	if a.boss != null and a.boss.saintly():
		var hands: Dictionary[int, Vector3] = {}
		if view != null and view.boss_view != null:
			hands = view.boss_view.thrown
		_clots(a.boss, hands)
	elif a.boss != null:
		var bolts: BossFightView = view.boss_view if view != null else null
		for b: BossFight.Bolt in a.boss.bolts:
			var aside: Vector2 = bolts.aside_of(b, b.pos) if bolts != null else Vector2.ZERO
			var far: Vector2 = b.pos - b.origin
			var one: Arrow = _flies(Vector3i(Flies.FIRE, b.id, 0), b.pos + MapCam.now.on_map(aside * Vector2(1.0, 0.0)),
				BALLS + (int(far.length() / BALL_STEP_PX) + b.id) % BALL_FRAMES, Config.SHOT_DRAW_LIFT_PX - aside.y)
			_trails(one, Trail.FLAME, b.dir, far)
			if one != null:
				one.charm = BLAZES
	for f: Arena.Flask in a.bombs:
		var aside: Vector2 = view.aside_of_bomb(f) if view != null else Vector2.ZERO
		_flies(Vector3i(Flies.BOMB, f.id, 0), f.pos + MapCam.now.on_map(aside * Vector2(1.0, 0.0)), BOMBS + int(f.pos.distance_to(f.origin) / BURN_STEP_PX) % ShotArt.FLASK_FRAMES,
			CombatView.flask_lift(f.progress()) - aside.y)
	for s: Arena.Shot in a.shots:
		var aside: Vector2 = view.aside_of(s) if view != null else Vector2.ZERO
		var light: bool = s.kind != Combat.Kind.ARROW
		var one: Arrow = _flies(Vector3i(Flies.SHOT, s.id, 0), s.pos + MapCam.now.on_map(aside * Vector2(1.0, 0.0)),
			LIGHTS + int(s.pos.distance_to(s.origin) / LIGHT_STEP_PX) % LIGHT_FRAMES if light else ShotArt.column_of(s.dir), Config.SHOT_DRAW_LIFT_PX - aside.y)
		var charm: int = Element.ALL.find(Element.of(s.item)) if not s.pierce else -1  # by what it is of: a friend's is told that much
		if light or s.pierce or charm >= 0:
			_trails(one, Trail.LIGHT if light else Trail.FLAME if s.pierce else Trail.WISP, s.dir, s.pos - s.origin)
		if one != null:
			one.charm = charm
	for f: Arena.Flask in a.flasks:
		if Potions.effect_of(f.item) >= 0:
			var aside: Vector2 = view.aside_of_flask(f) if view != null else Vector2.ZERO
			_flies(Vector3i(Flies.FLASK, f.id, 0), f.pos + MapCam.now.on_map(aside * Vector2(1.0, 0.0)), FLASKS + Potions.effect_of(f.item) * ShotArt.FLASK_FRAMES + ShotArt.turned(f),
				CombatView.flask_lift(f.progress()) - aside.y)
	for s: Arena.Strike in a.strikes:
		_rises(s)
		_falls(s)
	for p: BossFight.Pillar in LooseRoofView.falling(a.roof):
		_stones(p)
	if a.boss != null:
		for p: BossFight.Pillar in a.boss.pillars:
			if p.falling >= 0 and not p.fallen:
				_stones(p)
	for z: Arena.Zone in a.zones:
		_lobbed(z)
	for id: int in _left.keys():
		if not a.strikes.any(func(s: Arena.Strike) -> bool: return s.id == id) and not a.zones.any(func(z: Arena.Zone) -> bool: return z.id == id):
			_left.erase(id)


## Where thing `id` (a strike, a zone) left him who let it go (Sent.leaves): as it was when it was first seen.
func _left_at(id: int, by: int, thrown: bool) -> Vector3:
	if not _left.has(id):
		_left[id] = Sent.leaves(by, thrown)
	return _left[id]


## What the corrupted saint throws, on its way onto its circle (SaintView.blob_at), or the demon: fire, the leader's (borrowed till it has its own).
## `hands`: BossFightView.thrown.
func _clots(f: BossFight, hands: Dictionary[int, Vector3]) -> void:
	var fire: bool = f.id == BossSim.DEMON
	for c: BossFight.Circle in f.circles:
		var from: Vector3 = hands.get(c.id, Vector3.INF)
		var now: Vector3 = SaintView.blob_at(c, from)
		if now == Vector3.INF:
			continue
		var one: Arrow = _flies(Vector3i(Flies.CLOT, c.id, 0), Vector2(now.x, now.y), (BALLS + c.age / CLOT_TICKS % BALL_FRAMES) if fire else (CLOTS + c.age / CLOT_TICKS % CLOT_FRAMES), now.z + CLOT_HALF)
		if one == null:
			return
		var step: Vector3 = SaintView.blob_at(c, from, 1) - now
		one.trail = Trail.FLAME if fire else Trail.CLOT
		if fire:
			one.charm = BLAZES
		one.angle = (Ground3D.on_screen(MapCam.now.in_picture(Vector2(step.x, step.y))) - Vector2(0.0, step.z)).angle()
		one.flown = SaintView.blob_ticks(c, from) * CLOT_DRAGS


## The arrows of a rain go up from the bow before they come down.
func _rises(s: Arena.Strike) -> void:
	if s.kind != Arena.StrikeKind.ARROWS or s.age > Sent.TICKS:
		return
	var from: Vector3 = _left_at(s.id, s.owner_id, false)
	if from == Vector3.INF:
		return
	var at: Vector2 = Vector2(from.x, from.y)
	for i: int in Sent.ARROWS:
		var since: int = s.age - i * Sent.BEHIND
		if since < 0:
			return
		var step: Vector2 = at.direction_to(s.pos) * Sent.ON_PX + MapCam.now.on_map(Vector2((i - (Sent.ARROWS - 1) / 2.0) * Sent.APART_PX, 0.0))
		var way: float = (Ground3D.on_screen(MapCam.now.in_picture(step)) + Vector2(0.0, -Sent.UP_PX)).angle()
		var one: Arrow = _flies(Vector3i(Flies.RISE, s.id, i), at + step * since, posmod(roundi(way / TAU * ShotArt.DIRS), ShotArt.DIRS), from.z + Sent.UP_PX * since)
		if one == null:
			return
		one.trail = Trail.RAIN
		one.angle = way


## The bottle of a mist on its way to where that will be.
func _lobbed(z: Arena.Zone) -> void:
	if not Sent.flies(z):
		return
	var from: Vector3 = _left_at(z.id, z.owner_id, true)
	if from == Vector3.INF:
		return
	var f: Arena.Flask = Arena.Flask.new()
	f.origin = Vector2(from.x, from.y)
	f.target = z.pos
	var t: float = float(z.age) / Sent.TICKS
	f.pos = f.origin.lerp(f.target, t)
	_flies(Vector3i(Flies.LOB, z.id, 0), f.pos, FLASKS + Potions.Effect.HEAL * ShotArt.FLASK_FRAMES + ShotArt.turned(f), from.z * (1.0 - t) + Config.THROW_ARC_PX * sin(t * PI))


## One that flies `high` px over `at`, as cell `picture` of the fine sheet has it; null: there are too many.
func _flies(who: Vector3i, at: Vector2, picture: float, high: float) -> Arrow:
	if flying.size() >= FLYING:
		return null
	var s: Arrow = Arrow.new()
	_ways[who] = _had[who] if _had.has(who) else TickWay.new()
	var now: Vector3 = _ways[who].on(Vector3(at.x, at.y, high), _between)
	s.at = Vector2(now.x, now.y)
	s.late = s.at - at
	s.picture = picture
	s.high = now.z
	flying.append(s)
	return s


## `one` (null: none), which flies along `way` and has come `far` on the map, leaves `what` behind it.
func _trails(one: Arrow, what: Trail, way: Vector2, far: Vector2) -> void:
	if one != null:
		one.trail = what
		one.angle = Ground3D.lies_at(way)
		one.flown = Ground3D.on_screen(MapCam.now.in_picture(far + one.late)).length() * MapCam.DOTS_PX


## What strike `s` brings down, each onto its spot of the circle.
func _falls(s: Arena.Strike) -> void:
	var drop: int = CombatView.fall_offset(s.left())
	if drop < 0:
		return
	var arrows_fall: bool = s.kind == Arena.StrikeKind.ARROWS
	var spots: Array[Vector2i] = CombatView.fall_spots(s.radius)
	for i: int in spots.size():
		var high: float = drop * (1.0 + LATER * (i % 4))
		var one: Arrow = _flies(Vector3i(Flies.FALL, s.id, i), s.pos + Vector2(spots[i]), float(ShotArt.DIRS / 4), high + ARROW_HALF) if arrows_fall else \
			_flies(Vector3i(Flies.FALL, s.id, i), s.pos + Vector2(spots[i]), float(ROCKS + i % ROCK_SHAPES * ROCK_TURNS + (i + s.left() / ROCK_TICKS) % ROCK_TURNS), high + ROCK_HALF)
		if one == null:
			return
		one.trail = Trail.RAIN if arrows_fall else Trail.ROCK
		one.angle = PI / 2.0


## The stones of `p` (a boss's pillar, or a loose roof as one), which comes down.
func _stones(p: BossFight.Pillar) -> void:
	for i: int in BossFightView.PEBBLES.size():
		var one: Arrow = _flies(Vector3i(Flies.STONE, p.tile.x << 16 | p.tile.y, i), LeaderArt.rock_place(p, i), float(ROCKS + i % ROCK_SHAPES * ROCK_TURNS + (i + p.falling / ROCK_TICKS) % ROCK_TURNS),
			LeaderArt.rock_high(p, i) + ROCK_HALF)
		if one == null:
			return
		one.trail = Trail.ROCK
		one.angle = PI / 2.0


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


## A swing knocked `b` out of the air.
func knocked(b: BossFight.Bolt) -> void:
	var s: Arrow = Arrow.new()
	s.way = b.dir
	s.foes = true
	s.born = _clock
	s.cell = NONE
	s.from = b.pos
	s.at = b.pos + b.knocked * KNOCKED_PX
	if not _free(s.at):
		s.at = b.pos
	var side: float = 1.0 if MapCam.now.in_picture(b.knocked).x >= 0.0 else -1.0
	s.turns = side * TAU + angle_difference(Ground3D.lies_at(b.dir), side * FLAT)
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
	if s.turns != 0.0:
		return LIES
	return stays * (GROUND if s.cell == NONE else 1.0)


func _holds(c: Vector2i) -> bool:
	if not _data.in_bounds(c):
		return false
	return Walls.blocks(_data, c) or _data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE \
			or _data.boss_fight != null and _data.boss_fight.pillar_at(c) >= 0


func _free(at: Vector2) -> bool:
	var c: Vector2i = Aim.cell_of(at)
	return _data.in_bounds(c) and not Movement.is_blocked(_data, c)


## How `s` lies in the picture (radians, clockwise from the right) `k` (0..1) of the way from its flight to where it stands: along the way it flew, or pointing down,
## as steep as standing() has it, so that the last of its fall is what then stands there.
static func lies(s: Arrow, k: float) -> float:
	var flew: float = Ground3D.lies_at(s.way)
	if s.cell != NONE:
		return flew
	var seen: Vector2 = Ground3D.on_screen(MapCam.now.in_picture(s.way)) * cos(DOWN) + Vector2(0.0, sin(DOWN) * cos(MapCam.now.angle) / MapCam.now.rise)
	return lerp_angle(flew, _leans(seen).angle(), k)


func _lay() -> void:
	var up: float = 1.0 / MapCam.now.rise
	for i: int in arrows.size():
		var s: Arrow = arrows[i]
		var age: float = _clock - s.born
		var k: float = 1.0 if s.cell != NONE else clampf(age / FALLS, 0.0, 1.0)
		if s.turns != 0.0:
			_lay_knocked(i, s, age, up)
			continue
		var angle: float = lies(s, k)
		var column: int = posmod(roundi(angle / TAU * ShotArt.DIRS), ShotArt.DIRS)
		var stands: bool = s.cell == NONE and k >= 1.0
		var turned: bool = s.foes and not stands and not MapCam.now.dotted
		if not turned:
			angle = TAU * column / ShotArt.DIRS
		var picture: float = STANDS + column + (ShotArt.DIRS if s.foes else 0) if stands else _picture(s, column)
		var at: Vector2 = s.at if s.cell != NONE else s.from.lerp(s.at, k)
		var high: float = s.high if s.cell != NONE else lerpf(Config.SHOT_DRAW_LIFT_PX, 0.0, k)
		# its middle: back from where it goes in, along the picture
		var back: Vector2 = Vector2.from_angle(angle) * (IN_WALL if s.cell != NONE else BACK * k)
		var rises: float = 1.0 / cos(MapCam.now.angle) if MapCam.now.dotted else up  # a picture dot for dot is not foreshortened
		var where: Vector3 = _ground.at(at, high * up) + MapCam.now.turned(Vector3(-back.x, back.y * rises, 0.0)) * Ground3D.PX
		s.place = Transform3D(faces(up, angle if turned else 0.0), where)
		s.look = Color(picture, clampf((stay_of(s) - age) / FADE, 0.0, 1.0), FOES if s.foes else MINE_DOWN if stands else MINE, IN_WALL if s.cell != NONE else SIDE)
		multimesh.set_instance_transform(i, s.place)
		multimesh.set_instance_custom_data(i, s.look)
	for i: int in flying.size():
		var s: Arrow = flying[i]
		s.place = Transform3D(faces(up, 0.0), _ground.at(s.at, s.high * up))
		s.look = Color(s.picture, s.flown, s.angle, float(s.trail + CHARMED * (s.charm + 1)))
		_air.multimesh.set_instance_transform(i, s.place)
		_air.multimesh.set_instance_custom_data(i, s.look)
	multimesh.visible_instance_count = arrows.size()
	_air.multimesh.visible_instance_count = flying.size()


## Which picture `s` has as it flies along `column`'s way: a crossbow's has one for all of them, but in whole dots.
static func _picture(s: Arrow, column: int) -> float:
	return ENEMY + (column if MapCam.now.dotted else 0) if s.foes else float(column)


## A picture's stand before the camera, itself turned by `angle`.
static func faces(up: float, angle: float) -> Basis:
	return Basis(Vector3.UP, MapCam.now.yaw) * Basis.from_scale(Vector3(1.0, up, 1.0)) * Basis(Vector3.BACK, -angle)


## Arrow `s`, the `i`th, `age` seconds after it was knocked away: it turns as it goes, bright till it lies.
func _lay_knocked(i: int, s: Arrow, age: float, up: float) -> void:
	var k: float = clampf(age / KNOCKED, 0.0, 1.0)
	var angle: float = Ground3D.lies_at(s.way) + s.turns * k
	var high: float = lerpf(Config.SHOT_DRAW_LIFT_PX, 2.0, k * k) + KNOCKED_UP * 4.0 * k * (1.0 - k)
	s.place = Transform3D(faces(up, 0.0 if MapCam.now.dotted else angle), _ground.at(s.from.lerp(s.at, k), high * up))
	s.look = Color(_picture(s, posmod(roundi(angle / TAU * ShotArt.DIRS), ShotArt.DIRS)), clampf((LIES - age) / (LIES - KNOCKED), 0.0, 1.0), lerpf(1.0, FOES, k * k), SIDE)
	multimesh.set_instance_transform(i, s.place)
	multimesh.set_instance_custom_data(i, s.look)


## An arrow in the ground, dot by dot: a column for each of ShotArt.DIRS ways it points, a row for whose it is. Dark round it as DARK
## says, and at its foot the hole it stands in and its shade.
static func standing() -> ImageTexture:
	if _standing != null:
		return _standing
	var side: int = int(SIDE)
	var im: Image = Image.create_empty(side * ShotArt.DIRS, side * 2, false, Image.FORMAT_RGBA8)
	for k: int in ShotArt.DIRS:
		var out: Vector2 = -_leans(Vector2.from_angle(TAU * k / ShotArt.DIRS))  # of the ground, as drawn
		var foot: Vector2i = Vector2i.ONE * (side / 2) + Vector2i((Vector2.from_angle(TAU * k / ShotArt.DIRS) * BACK).round())  # as _lay puts it
		var flat: bool = absf(out.x) > absf(out.y)
		var lean: int = 1 if is_equal_approx(absf(out.x), absf(out.y)) else 0
		var of: Vector4i = LEANS[lean]
		var dots: Dictionary[Vector2i, int] = {}  # 0, 1: WOOD; 2, 3: the feathers. As if it leant left and stood steep (_turned)
		for i: int in [of.y, of.z, of.w] as Array[int]:
			for b: Vector2i in BARBS_LEFT:
				dots[_shaft(lean, i) + b] = 3
			for b: Vector2i in BARBS_RIGHT[lean]:
				dots[_shaft(lean, i) + b] = 2
		for i: int in of.x:
			dots[_shaft(lean, i)] = 0 if i < of.y else 1
		var drawn: Dictionary[Vector2i, int] = {}
		for d: Vector2i in dots:
			drawn[foot + _turned(d, out, flat)] = dots[d]
		var dark: Dictionary[Vector2i, float] = {}
		for d: Vector2i in SHADE:
			dark[foot + d] = FAINT
		for d: Vector2i in drawn:
			for o: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT] as Array[Vector2i]:
				if Vector2(d + o - foot).dot(out) > -0.6 and (o == Vector2i.DOWN or o == Vector2i.RIGHT or not dark.has(d + o)):
					dark[d + o] = DARK if o == Vector2i.DOWN or o == Vector2i.RIGHT else FAINT
		for d: Vector2i in HOLE:
			dark[foot + d] = DARK
		for d: Vector2i in dark:
			_dot(im, k, d, Color(LINE, dark[d]), Color(LINE, dark[d]))
		for d: Vector2i in drawn:
			var c: int = drawn[d]
			_dot(im, k, d, WOOD[c] if c < 2 else FEATHERS[c - 2], WOOD[c] if c < 2 else FEATHERS_FOE[c - 2])
	_standing = ImageTexture.create_from_image(im)
	return _standing


## The way one in the ground that points `way` in the picture is drawn: two dots for one, or one for one (LEANS), and never straight up or down.
static func _leans(way: Vector2) -> Vector2:
	var w: Vector2 = way.abs()
	var by: Vector2 = Vector2.ONE if minf(w.x, w.y) >= 0.75 * maxf(w.x, w.y) else Vector2(2.0, 1.0) if w.x > w.y else Vector2(1.0, 2.0)
	return (by * Vector2(-1.0 if way.x < 0.0 else 1.0, -1.0 if way.y < 0.0 else 1.0)).normalized()


## Dot `i` of a shaft that leans left by LEANS[`lean`], from where it goes in.
static func _shaft(lean: int, i: int) -> Vector2i:
	return Vector2i(-i if lean == 1 else -(i + 1) / 2, -i)


## Dot `d` of one that leans left and stands steep, for one whose shaft goes `out` of the ground (`flat`: more aside than up).
static func _turned(d: Vector2i, out: Vector2, flat: bool) -> Vector2i:
	var t: Vector2i = Vector2i(d.y, d.x) if flat else d
	return Vector2i(-t.x if out.x > 0.0 else t.x, -t.y if out.y > 0.0 else t.y)


static func _dot(im: Image, column: int, at: Vector2i, mine: Color, foes: Color) -> void:
	var side: int = int(SIDE)
	if Rect2i(0, 0, side, side).has_point(at):
		im.set_pixel(column * side + at.x, at.y, mine)
		im.set_pixel(column * side + at.x, side + at.y, foes)
