class_name Casts3D
extends ThiefScenes
## The choice skills (key 3) in 3D: looks at the arena's casts (ChoiceCasts) and shows each from the tick it began; what comes down comes down
## when the rules say so (Cast.done), so a blow is felt where and when it is seen. View only.

const SWORD: PackedStringArray = [
	"...ggg", "..ggGG", "...ggg", "....kk", "....kk", "....kK", "....kk", "....kk", "g...gg", "ggggGG", ".gggGG", "..gggR", "...bbw", "...bww", "...bww",
	"...bww", "...bbw", "...bww", "...bww", "...bww", "...bbw", "...bww", "...bww", "...bww", "...bbw", "...bww", "...bww", "...bww", "...bbw", "...bww",
	"...bww", "....bw", "....bw", ".....w", ".....w"]
const SWORD_HUES: Dictionary = {"g": Color(0.86, 0.6, 0.2, 0.5), "G": Color(1.0, 0.82, 0.4, 0.8), "k": Color(0.42, 0.26, 0.16, 0.0), "K": Color(0.55, 0.36, 0.2, 0.0),
	"R": Color(1.0, 0.95, 0.8, 1.6), "b": Color(0.72, 0.76, 0.84, 0.5), "w": Color(1.0, 0.97, 0.88, 1.2)}
## The same blade where a dot is small enough for steel (by eye): SWORD's rows that are the hilt, half its breadth under the guard and where the point
## begins (px of SWORD), how high up that is, half its thickness at the ridge, and how broad the line of its edge is.
const HILT_ROWS: int = 12
const BLADE_LAYER: int = 4
const STEEL_TURN: float = 0.3  ## PROVISIONAL: how far it is turned (radians); by the 0.5 of the other looks the shaded face was a strip
const BLADE_WIDE: Vector2 = Vector2(2.3, 1.9)  ## PROVISIONAL
const POINT_AT: float = 5.0  ## PROVISIONAL
const RIDGE: float = 0.9  ## PROVISIONAL
const EDGE_LINE: float = 0.22  ## PROVISIONAL: two dots at the sword's size
const STEEL: Dictionary[StringName, Color] = {&"light": Color(0.93, 0.93, 0.9, 1.0), &"dark": Color(0.46, 0.5, 0.62, 0.4), &"edge": Color(1.0, 0.98, 0.92, 1.4)}  ## PROVISIONAL
const LEAF: Vector3 = Vector3(0.65, 1.3, 0.45)
const NIGHT: Vector3 = Vector3(0.8, 0.65, 1.55)  ## PROVISIONAL (by eye): the forest's, the green being what heals
## PROVISIONAL (by eye): the herd: its kinds, how far behind the first (units), how far off the line (a share of the half width) and how big.
const HERD: Array[Array] = [[&"silver_stag", 0.0, 0.0, 1.5], [&"deer", 1.2, -0.75, 1.15], [&"deer", 1.6, 0.7, 1.15], [&"lamp_fox", 0.7, 0.35, 1.1],
	[&"hare", 0.9, -0.4, 1.2]]
const EARTH: Color = Color(0.42, 0.34, 0.27)
## PROVISIONAL (by eye): the sword's size, how far over its place it hangs and how deep it goes in (units), the last moment it falls in (s).
const BLADE: float = 2.8
const HANGS: float = 3.0
const DEEP: float = 1.2
const FALLS: float = 0.1
## PROVISIONAL (by eye): how the camera shakes (PlayerCamera.add_trauma) at the sword, at each rock and at the last.
const SHAKE_SWORD: float = 0.8
const SHAKE_ROCK: float = 0.18
const SHAKE_LAST: float = 0.4
## PROVISIONAL (○ combat.md §3 "30%까지", to compare): how much of the sun's and the sky's light goes before the sword lands (30% of it is
## left), in how long and how long it stays so (s): the design's 0.3 s before the blow, and a little. The
## warnings on the ground have no light of their own to lose (signs.gdshader), so they stand out the more.
const DARKEST: float = 0.7
const DARK_SEC: float = 0.15
const DARK_STAYS: float = 0.2
const SPIRES: int = 6
## PROVISIONAL (by eye): the last ticks the rocks give cover they flash, so long lit and so long not, before they sink.
const ROCKS_WARN: int = 40
const ROCKS_FLASH: int = 7
## PROVISIONAL (by eye): the light on the place a skill is aimed at.
const AIM_FOE_PX: float = 10.0  # under a marked foe
const AIM_DEEPER_PX: float = 1.5  # the thief's chain: under each so much larger than under the one before
const AIM_HUE: Vector3 = Vector3(0.75, 0.8, 0.9)
## PROVISIONAL (○, by eye): whose place is shown to him who cast it from the press on, not only from when it is on its way (0.6 s and 0.3 s later).
const FROM_PRESS: Array[StringName] = [Skills.ARROW_RAIN, Skills.ROCKFALL]
const FROM_PRESS_INSIDE: float = 0.25  # of the aimed place's own light in it: all of it outshone the ring that comes after: its rim, then the gold one
const FADE_SEC: float = 0.15  # PROVISIONAL (by eye): one the host never had is gone in so long
const FROM_PRESS_LATE: int = 20  # IMPL: so many ticks a session's client waits for the host's word of it
## PROVISIONAL (by eye): the herd: where the light of it begins and ends along the line (px before him, past the last spot, over how many), the
## height and length of a leap (units, px), px a frame of its run.
const HERD_IN: float = 24.0
const HERD_PAST: float = 14.0
const LEAP: float = 0.35
const LEAP_PX: float = 22.0
const STRIDE: float = 16.0
## PROVISIONAL (by eye): the forest: the tree's size and how long it stands (s); the roots round a foe: how wide and thick (units), and how much
## bigger round a leader.
const TREE_BIG: float = 1.25
const SEED: float = 0.7  # the ball of light that flies there, and how high it goes
const SEED_UP: float = 1.0
const TREE_STAYS: float = 0.95
const COIL_WIDE: float = 0.5
const COIL_THICK: float = 0.1
const COIL_LEADER: float = 1.9
## PROVISIONAL (IMPL): in a session the word that a foe is slowed comes after the forest has come up: so long it is waited for (ticks).
const ROOTS_WAIT: int = 40
const THORNS: int = 9  ## PROVISIONAL (by eye), and so are they
const SPLINTER: Color = Color(0.45, 0.31, 0.18)
const BARK: Color = Color(0.34, 0.25, 0.16, 0.0)
const SPROUT: Color = Color(0.5, 0.78, 0.26, 0.5)

## The roots round a foe the forest slowed: they go with it till that slow is over.
class Coil:
	extends RefCounted
	var node: MeshInstance3D
	## HereticSim, CreatureSim or BossSim (its `pos`, `slow_pct` and slowed()).
	var whom: WeakRef
	var pct: int = 0
	var way: TickWay = TickWay.new()

## How much of the light is gone now (View3D takes it off).
var dark: float = 0.0
var _dark_to: float = 0.0
var _shows: Dictionary[int, Show] = {}
var _coils: Array[Coil] = []
var _of: Arena  # the arena `_coils` and `_mends` are in
var _mends: Dictionary[int, GPUParticles3D] = {}  # the pluses of what heals on the ground, by the zone's id
var _warm: bool = false
var _aims: Array[MeshInstance3D] = []
var _came: bool = false  # what he pressed has its own ring now
var _way: StringName = &""  # what that is, where it comes down, and the physics frame on which it left his hand (-1: it did not)
var _way_to: Vector2 = Vector2.ZERO
var _let_at: int = -1
## For a picture without it (tools/desk-check).
static var from_press: bool = true
var _no_fight: ChoiceCasts = ChoiceCasts.new(null)  # a session: Main has no arena there
static var _swords: Dictionary[String, ArrayMesh] = {}  # by look
static var _spires: Array[ArrayMesh] = []
static var _teeth: Array[ArrayMesh] = []  # the forest's
static var _coil: ArrayMesh


func setup(p_ground: Ground3D) -> void:
	ground = p_ground


static func sword_mesh() -> ArrayMesh:
	var key: String = by_look("sword")
	if not _swords.has(key):
		_swords[key] = _steel_sword() if MapCam.now.dotted else voxels(SWORD, SWORD_HUES, 2.0, true)
	return _swords[key]


## SWORD's hilt on a blade of flat faces: two a side that meet in one straight ridge, one in the light and one in the shade, and a bright line for the
## edge all the way round the point. In px four to a letter the blade's own px came out as veins in marble.
static func _steel_sword() -> ArrayMesh:
	var hilt: PackedStringArray = SWORD.duplicate()
	for y: int in range(HILT_ROWS, SWORD.size()):
		hilt[y] = ".".repeat(SWORD[y].length())
	var mesh: ArrayMesh = voxels(hilt, SWORD_HUES, 2.0, true)
	var m: Maker = Maker.new()
	var top: float = float(SWORD.size() - HILT_ROWS)
	for face: float in [1.0, -1.0] as Array[float]:  # to the front, to the back
		for side: float in [-1.0, 1.0] as Array[float]:
			var hue: Color = STEEL.light if side < 0.0 else STEEL.dark
			# down the middle, then down the inside of the edge's line, then down the edge
			var ridge: PackedVector3Array = [Vector3(0, top, face * RIDGE), Vector3(0, POINT_AT, face * RIDGE), Vector3(0, EDGE_LINE * 2.5, 0)]
			var line: PackedVector3Array = [Vector3(side * (BLADE_WIDE.x - EDGE_LINE), top, face * 0.1), Vector3(side * (BLADE_WIDE.y - EDGE_LINE), POINT_AT, face * 0.1),
				Vector3(0, EDGE_LINE * 2.5, 0)]
			var edge: PackedVector3Array = [Vector3(side * BLADE_WIDE.x, top, 0), Vector3(side * BLADE_WIDE.y, POINT_AT, 0), Vector3.ZERO]
			for i: int in 2:
				_face(m, ridge[i], line[i], line[i + 1], ridge[i + 1], hue, side * face < 0.0)
				_face(m, line[i], edge[i], edge[i + 1], line[i + 1], STEEL.edge, side * face < 0.0)
	for i: int in m.uv2.size():
		m.uv2[i].y = 2.0 if is_equal_approx(m.col[i].a, STEEL.edge.a / 2.0) else 1.0  # no rim; the edge's line goes on before the player (casts/solid.gdshader)
	var blade: ArrayMesh = m.done()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, blade.surface_get_arrays(0))
	return mesh


## A face of the blade in px of SWORD, the way round that has its light on the outside.
static func _face(m: Maker, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hue: Color, turned_: bool) -> void:
	if turned_:
		m.quad(b * PX, a * PX, d * PX, c * PX, hue)
	else:
		m.quad(a * PX, b * PX, c * PX, d * PX, hue)


## Makes what the first cast would stop the game for: the meshes and, small and out of sight under the ground, one of each thing drawn.
func ready_all() -> void:
	_warm = true
	if _spires.is_empty():
		for i: int in SPIRES:
			_spires.append(spire(1.0, 0.2, Color(0.3, 0.23, 0.2, 0.0), Color(0.84, 0.73, 0.59, 0.0), i + 1))
			_teeth.append(spire(1.0, 0.17, BARK, Color(0.74, 0.56, 0.34, 0.0), i + 11))
	var at: Vector2 = Vector2.ZERO if View3D.live == null else View3D.live.main.player.position
	var one: Array[Node3D] = [mark(Mark.CIRCLE, at, 0.1, Vector3.ZERO), beam(Beam.PILLAR, over(at), Vector2(0.1, 0.1), Vector3.ZERO),
		solid(sword_mesh(), over(at, -1.0), 0.02), solid(_spires[0], over(at, -1.0), 0.02), bits(over(at, -1.0), 2, Color.BLACK, 0.2, {"size": 0.1}),
		bits(over(at, -1.0), 2, Color.BLACK, 0.2, {"size": 0.1, "solid": true, "box": Vector3.ONE * 0.1}),
		bits(over(at, -1.0), 2, Color.BLACK, 0.2, {"size": 0.1, "ring": 0.1}), mend(at, 0.1)]  # from a ring they fly by another shader than out of a box
	one[-1].position.y -= 1.5
	for r: Array in HERD:
		var kind: StringName = r[0]
		if one.all(func(n: Node3D) -> bool: return (n as GeometryInstance3D).material_override != _ghost(kind)):
			one.append(_card(kind, 0.02))
			one[-1].position = over(at, -1.0)
	one.append_array(ready_scenes())
	one.append(solid(_coil_mesh(), over(at, -1.0), 0.02))
	one.append(_tree(over(at, -1.0)))
	for n: Node3D in one:
		drop(n, 0.5)


## `a`: the arena shown (null: none). `open`: key 3 is in use here, so its things are made ahead.
func follow(a: Arena, open: bool, delta: float) -> void:
	if open and not _warm:
		ready_all()
	dark = move_toward(dark, _dark_to, delta * DARKEST / (DARK_SEC if _dark_to > 0.0 else DARK_SEC * 0.5))
	if a != _of:
		for c: Coil in _coils:
			c.node.queue_free()
		_coils.clear()
		for p: GPUParticles3D in _mends.values():
			p.queue_free()
		_mends.clear()
		_of = a
	var on: Dictionary[int, bool] = {}
	if a != null:
		for c: ChoiceCasts.Cast in a.casts.list:
			on[c.id] = true
			_go(c, a)
	_hold_on()
	_mend_zones(a)
	share_light()
	crowded(a.casts.list if a != null else [] as Array[ChoiceCasts.Cast], [BEAM, MARK, DOME, ROSE_FLOOR, SOLID], delta)
	for id: int in _shows.keys():
		if not on.has(id):
			if _shows[id].of.guess and a != null:
				_goes_out(_shows[id])
			else:
				_shows[id].root.queue_free()  # over, or gone before its time (another map, a fight that ended)
			_shows.erase(id)
			_dark_to = 0.0


## A guest's own that his host never had (he was struck there as his hand came down) goes out, all of it at once.
func _goes_out(s: Show) -> void:
	for n: Node in s.root.find_children("*", "GeometryInstance3D", true, false):
		var bits_: GPUParticles3D = n as GPUParticles3D
		if bits_ != null:
			bits_.emitting = false
			continue
		var one: GeometryInstance3D = n
		for key: StringName in [&"there", &"gone"] as Array[StringName]:
			var now_: Variant = one.get_instance_shader_parameter(key)
			var from: float = now_ if now_ is float else float(key == &"there")
			run(one, key, from, float(key == &"gone"), FADE_SEC)
	if s.glow != null and is_instance_valid(s.glow):
		ease_to(s.glow, ^"bright", 0.0, FADE_SEC)
	drop(s.root, FADE_SEC)


## The blessing and the mist heal all the while: the pluses rise out of them, wherever they go.
func _mend_zones(a: Arena) -> void:
	var on: Dictionary[int, bool] = {}
	if a != null and plain() != Look.OLD:
		for z: Arena.Zone in a.zones:
			if Sent.flies(z):
				continue
			on[z.id] = true
			if not _mends.has(z.id):
				_mends[z.id] = mend(z.pos, z.radius * PX)
			_mends[z.id].position = over(z.pos, 0.2)
	for id: int in _mends.keys():
		if not on.has(id):
			still(_mends[id])
			_mends.erase(id)


## Whether the skill player `p` pressed has a place that is shown till its own ring is there (FROM_PRESS). To a guest far off the host's word of that comes when he
## is done with it (an arrow rain 200 ms away: 2 or 3 ticks after), so once out of his hand it is waited for whatever he does.
func _on_its_way(p: Player, a: Arena) -> bool:
	if not from_press:
		return false
	if p.action_anim >= 0 and FROM_PRESS.has(p.action_skill):
		_way = p.action_skill
		_way_to = p.action_target
		if p.action_tick < Skills.impact_tick(_way):
			_came = false
			_let_at = -1
			return true
		if _let_at < 0:
			_let_at = Engine.get_physics_frames() - (p.action_tick - Skills.impact_tick(_way))
	if _let_at < 0:
		return false
	_came = _came or a == null or not a.casts.mirror or Engine.get_physics_frames() - _let_at > FROM_PRESS_LATE \
		or a.strikes.any(func(s: Arena.Strike) -> bool: return s.pos.distance_to(_way_to) < 2.0)
	return not _came


## Shows where the skill player `p` holds back would come down with the cursor at `mouse` (SkillAim), or where the one he pressed will (FROM_PRESS):
## nothing when there is none. `a`: his map's fight, in a session the host's or this machine's mirror (Main.arena_here; null: none there).
func show_aim(p: Player, a: Arena, mouse: Vector2) -> void:
	var here: bool = p != null and is_instance_valid(p) and p.data != null and (a == null or p.data == a.data)
	var id: StringName = p.aim.skill(p) if here else &""
	var at: Vector2 = Vector2.ZERO if id.is_empty() else Skills.point_for(p, id, Skills.on_ground(p, id, mouse))
	var pressed: bool = here and id.is_empty() and _on_its_way(p, a)
	if pressed:
		id = _way
		at = _way_to
	var c: ChoiceCasts.Cast = null if id.is_empty() else (_no_fight if a == null else a.casts).plan(id, p, at)
	var ends: PackedVector2Array = [] if c == null else c.spots
	var strip: bool = c != null and c.dir != Vector2.ZERO
	var many: int = mini(ends.size(), 1) if strip or c != null and c.marks.is_empty() else ends.size()  # the bell tolls thrice in one place
	while _aims.size() < many or _aims.is_empty() and (SkillAim.on or here and FROM_PRESS.has(Skills.kit_skill(p.class_id(), Skills.Slot.SIGNATURE))):
		home = null
		_aims.append(mark(Mark.AIM, Vector2.ZERO, 1.0, AIM_HUE))
	for i: int in _aims.size():
		var n: MeshInstance3D = _aims[i]
		n.visible = i < many
		if i >= many:
			continue
		var wide: float = (c.radius if c.radius > 0.0 else AIM_FOE_PX + (AIM_DEEPER_PX * i if c.skill == Thief.CHAIN else 0.0)) * PX
		var along_: Vector2 = (ends[-1] - ends[0]) * PX if strip else Vector2.ZERO
		var mid: Vector2 = (ends[0] + ends[-1]) / 2.0 if strip else ends[i]
		n.scale = Vector3(absf(along_.x) + wide * 2.1, 1.0, (absf(along_.y) + wide * 2.1) / Ground3D.A)
		n.position = over(mid, 0.04)
		n.set_instance_shader_parameter(&"mid", n.global_position)
		n.set_instance_shader_parameter(&"reach", wide)
		n.set_instance_shader_parameter(&"grow", FROM_PRESS_INSIDE if pressed else 1.0)
		n.set_instance_shader_parameter(&"along", along_)
		n.set_instance_shader_parameter(&"cut", (c.reach - (mid - c.from).dot(c.dir)) * PX if strip else 1000.0)


func _go(c: ChoiceCasts.Cast, a: Arena) -> void:
	if not _shows.has(c.id):
		_shows[c.id] = Show.new()
		_shows[c.id].of = c
		_shows[c.id].done = c.missed if c.cover == 0 else 0  # what stands is put up all the same
		add_child(_shows[c.id].root)
		home = _shows[c.id].root
		match c.skill:
			Skills.JUDGEMENT: _hang(c, _shows[c.id])
			Skills.SPIRIT_HERD: _run_out(c, _shows[c.id])
			Skills.NIGHT_FOREST: _seeded(c)
			Skills.BULWARK: bulwark_up(c, _shows[c.id])
			Skills.STAR_RAIN: stars_out(c, _shows[c.id])
			Skills.EVENING_BELL: bell_down(c, _shows[c.id])
			Skills.ROSE_WINDOW: window_opens(c, _shows[c.id])
			Skills.BRIGHT_VEIN: vein_runs(c, _shows[c.id])
			Skills.MOON_CAPS: caps_thrown(c, _shows[c.id])
			Thief.CHAIN: chain_out(c, _shows[c.id])
	var s: Show = _shows[c.id]
	home = s.root
	while s.done < c.done:
		s.done += 1
		match c.skill:
			Skills.JUDGEMENT: _fall(c, s)
			Skills.UPHEAVAL: _rise(c, s)
			Skills.SPIRIT_HERD: _pass(c, s)
			Skills.NIGHT_FOREST: _bloom_out(c, s, a)
			Skills.BULWARK: bulwark_flung(c, s)
			Skills.STAR_RAIN: star_lands(c, s)
			Skills.EVENING_BELL: bell_tolls(c, s)
			Skills.ROSE_WINDOW: window_breaks(c, s)
			Skills.BRIGHT_VEIN: vein_breaks(c, s, a)
			Skills.MOON_CAPS: caps_up(c, s)
			Thief.CHAIN: chain_cuts(c, s)
	if c.skill == Skills.STAR_RAIN:
		stars_wait(c, s)
	elif c.skill == Thief.CHAIN:
		chain_runs(c, s)
	elif c.skill == Skills.SPIRIT_HERD:
		for run_: Tween in s.runs:
			if run_.is_valid():
				run_.set_speed_scale(c.pace)  # with the blows, which a guest's own are not to run ahead of
	elif c.skill == Skills.BULWARK:
		bulwark_struck(c, s)
	elif c.skill == Skills.UPHEAVAL:
		_rocks_stand(c, s)
	elif c.skill == Skills.ROSE_WINDOW:
		window_waits(c, s)
	elif c.skill == Skills.NIGHT_FOREST:
		if not s.sown and c.age >= Sent.TICKS and s.done == 0:
			s.sown = true
			_sprout(c)
		if a.casts.mirror and s.done > 0 and c.age < c.lands_at(0) + ROOTS_WAIT:
			_roots_out(c, s, a)
	home = null
	if c.skill == Skills.JUDGEMENT and s.done == 0:
		var left: float = float(c.lands_at(0) - c.age) / Config.NET_TICK_RATE
		if left <= DARK_SEC + DARK_STAYS and CliOptions.current().test_choice_dark:
			_dark_to = DARKEST
		var down: float = clampf(1.0 - left / FALLS, 0.0, 1.0)
		s.blade.position.y = over(c.spots[0]).y + lerpf(HANGS + 0.8 * minf(c.age / 12.0, 1.0), -DEEP * 0.5, down * down)


# --- the judgement ------------------------------------------------------------------------------------------------------------------------

## A ring of light closes on the ground, as wide as the blow, and a sword as tall as a house comes out of the air over it.
func _hang(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[0]
	var sec: float = float(c.delay) / Config.NET_TICK_RATE
	s.ring = mark(Mark.CIRCLE, at, c.radius * PX, GOLD)
	run(s.ring, &"grow", 0.0, 1.0, sec * 0.7)
	run(s.ring, &"turn", 0.0, 0.8, sec * 3.0)
	s.sky = beam(Beam.SHAFTS, over(at) + MapCam.now.turned(Vector3(0, 0, -1.0)), Vector2(c.radius * PX * 2.2, 13.0), GOLD * 0.35)
	run(s.sky, &"there", 0.0, 1.0, sec * 0.8)
	s.blade = solid(sword_mesh(), over(at, HANGS), BLADE)
	s.blade.rotation = Vector3(0.0, (STEEL_TURN if MapCam.now.dotted else 0.5) + MapCam.now.yaw, 0.0)
	look(s.blade, 1.0, GOLD * 0.7)
	s.blade.set_instance_shader_parameter(&"grain", 0.0 if MapCam.now.dotted else 0.08)  # steel has none
	s.blade.set_instance_shader_parameter(&"slim", 1.0 if MapCam.now.dotted else 0.0)
	run(s.blade, &"gone", 1.0, 0.0, sec * 0.55)
	s.glow = lamp(over(at, 4.0), Color(1.0, 0.8, 0.45), 0.0, 10.0)
	ease_to(s.glow, ^"bright", 3.0, sec * 0.8)
	if MapCam.now.dotted:  # it hangs in the blade itself, whose smooth faces it left dark round it
		s.blade.layers = BLADE_LAYER
		s.glow.light_cull_mask &= ~BLADE_LAYER
	bits(over(at, 4.0), 40, Color(2.4, 1.7, 0.7), sec, {"box": Vector3(1.2, 2.8, 0.5), "g": 0.0, "radial": -7.0, "slow": 0.0, "fast": 0.4, "spread": 180.0, "burst": 0.2})


## It goes in: the ring breaks into light, the ground cracks, and the sword stands a moment and falls to sparks.
func _fall(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	_dark_to = 0.0
	_shake(at, SHAKE_SWORD)
	s.blade.position.y = over(at, -DEEP).y
	s.glow.bright = 13.0
	s.glow.position = over(at, 2.2)
	shock(at, wide * 1.12, GOLD * 1.5, 0.45)
	shock(at, wide * 0.65, Vector3(1.8, 1.6, 1.2), 0.3)
	pillar(over(at) + MapCam.now.turned(Vector3(0, 0, -0.6)), 2.4, 13.0, GOLD * 0.8, 0.45)
	run(s.sky, &"there", 1.0, 0.0, 0.4)
	drop(s.sky, 0.45)
	run(s.ring, &"there", 1.0, 0.0, 0.3)
	drop(s.ring, 0.35)
	var cracks: MeshInstance3D = mark(Mark.CRACKS, at, wide, GOLD * 1.4)
	run(cracks, &"grow", 0.2, 1.0, 0.2)
	run(cracks, &"there", 1.0, 0.0, 0.7, 0.4)
	drop(cracks, 1.15)
	bits(over(at, 0.3), 80, Color(3.0, 2.0, 0.7), 0.9, {"box": Vector3(0.6, 0.2, 0.6), "slow": 2.0, "fast": 7.5, "spread": 72.0})
	bits(over(at, 0.2), 36, Color(0.4, 0.34, 0.26), 0.8, {"box": Vector3(0.8, 0.2, 0.8), "slow": 2.0, "fast": 5.5, "g": -14.0, "size": 2.4, "solid": true})
	dust(over(at, 0.2), 26, Vector3(1.2, 0.1, 1.0))
	ease_to(s.glow, ^"bright", 0.0, 1.0, Tween.TRANS_QUAD)
	drop(s.glow, 1.05)
	melt(s.blade, 0.45, 0.4)


# --- the upheaval -------------------------------------------------------------------------------------------------------------------------

## The next spot's rocks break out of the ground, higher from one to the next, the last the highest; they stand while they give cover (_rocks_stand).
func _rise(c: ChoiceCasts.Cast, s: Show) -> void:
	var i: int = s.done - 1
	var last: bool = s.done == c.spots.size()
	var at: Vector2 = c.spots[i]
	var wide: float = c.radius * PX
	var glow: MeshInstance3D = mark(Mark.CRACKS, at, wide * (1.5 if last else 1.15), AMBER * 1.3)
	run(glow, &"grow", 0.2, 1.0, 0.12)
	run(glow, &"there", 1.0, 0.0, 0.7, 0.4)
	drop(glow, 1.15)
	var many: int = 5 if last else 3
	for j: int in many:
		var a: float = TAU * j / many + rng.randf()
		var r: float = 0.0 if j == 0 else wide * rng.randf_range(0.45, 0.9)
		var high: float = (3.0 if last else 1.2 + 0.18 * i) * (1.0 if j == 0 else rng.randf_range(0.4, 0.65))
		var rock: MeshInstance3D = solid(_spires[rng.randi() % SPIRES], over(at + Vector2(cos(a), sin(a) * Ground3D.A) * r / PX, -high), high)
		rock.rotation = Vector3(sin(a) * r * 0.2, rng.randf() * TAU, c.dir.x * -0.22 - cos(a) * r * 0.16)
		ease_to(rock, ^"position:y", rock.position.y + high - 0.1, 0.12 + rng.randf() * 0.05, Tween.TRANS_BACK)
		lands(rock, 1.0, ROCK_COOLS)
		s.rocks.append(rock)
	if s.glow == null:
		s.glow = lamp(over(at, 0.8), Color(1.0, 0.6, 0.25), 7.0, 5.0)
	s.glow.position = over(at, 0.8)  # one light that runs with them
	bits(over(at, 0.2), 14, EARTH, 0.7, {"box": Vector3(0.5, 0.1, 0.4), "slow": 2.0, "fast": 6.5, "spread": 45.0, "g": -16.0, "size": 2.6, "solid": true})
	if not View3D.cheap():
		bits(over(at, 0.2), 9, Color(3.0, 1.2, 0.3), 0.6, {"box": Vector3(0.5, 0.1, 0.4), "slow": 2.0, "fast": 6.0, "spread": 40.0})
	if last:
		dust(over(at, 0.1), 20, Vector3(1.0, 0.05, 0.7))
	_shake(at, SHAKE_LAST if last else SHAKE_ROCK)
	if not last:
		return
	shock(at, wide * 2.0, AMBER * 1.1, 0.4)
	ease_to(s.glow, ^"bright", 0.0, 0.8, Tween.TRANS_QUAD)
	drop(s.glow, 0.85)


## What broke on them chips them; shortly before their cover ends they flash, and with it they sink back.
func _rocks_stand(c: ChoiceCasts.Cast, s: Show) -> void:
	while s.seen < c.broken.size():
		var here: Vector2 = c.broken[s.seen]
		s.seen += 1
		bits(over(here, 0.5), 14, EARTH, 0.5, {"slow": 1.0, "fast": 4.5, "spread": 80.0, "g": -14.0, "size": 2.2, "solid": true})
		_shake(here, SHAKE_SMALL)
	var left: int = c.cover_left()
	if left > ROCKS_WARN:
		return
	if left > 0:
		for rock: MeshInstance3D in s.rocks:
			look(rock, 0.0, AMBER * 1.2 if left / ROCKS_FLASH % 2 == 1 else Vector3.ZERO)
		return
	for rock: MeshInstance3D in s.rocks:
		look(rock, 0.0)
		ease_to(rock, ^"position:y", rock.position.y - 3.4, 0.45 + rng.randf() * 0.1, Tween.TRANS_QUAD, Tween.EASE_IN)
		drop(rock, 0.56)
	if not s.rocks.is_empty():
		dust(over(c.spots[c.spots.size() / 2], 0.1), 16, Vector3(2.0, 0.05, 0.6))
	s.rocks.clear()


# --- the herd of spirits ------------------------------------------------------------------------------------------------------------------

## The beasts of the wood as lights, out of the air behind him: the first of them is over each spot when the rules' blow falls there.
func _run_out(c: ChoiceCasts.Cast, s: Show) -> void:
	shock(c.from, 2.0, SILVER, 0.5, true)
	bits(over(c.from, 0.3), 30, Color(0.8, 2.0, 1.6), 0.9, {"box": Vector3(1.4, 0.3, 1.0), "g": 1.0, "slow": 0.2, "fast": 1.2, "burst": 0.3})
	for r: Array in HERD:
		var kind: StringName = r[0]
		var behind: float = r[1]
		var off: float = r[2]
		var big: float = r[3]
		s.runs.append(_spirit(c, kind, behind / PX, off * c.radius, big))


func _spirit(c: ChoiceCasts.Cast, kind: StringName, behind: float, off: float, big: float) -> Tween:
	var cell: Vector2 = Vector2(CreatureView.cell_size(kind))
	var n: MeshInstance3D = _card(kind, big)
	var look_: int = way_of(MapCam.now.in_picture(c.dir))
	var row: float = float(RigData.sheet_row(look_)) * cell.y
	n.set_instance_shader_parameter(&"flip", 1.0 if RigData.is_mirrored(look_) else 0.0)
	var trail: GPUParticles3D = bits(over(c.from, 0.5), int(26 * big), Color(0.7, 1.9, 1.5), 0.5, {"stay": true, "burst": 0.0, "g": 0.4, "slow": 0.0, "fast": 0.7,
		"box": Vector3(0.5, 0.4, 0.1) * big})
	var glow: Glow = lamp(over(c.from, 1.2), Color(0.55, 1.0, 0.82), 2.6, 4.5) if off == 0.0 else null
	var far: float = c.from.distance_to(c.spots[c.spots.size() - 1])
	var fast: float = Skills.num_f(c.skill, "step_px") * Config.NET_TICK_RATE / c.every  # px a second, the blow's own
	var start: float = c.from.distance_to(c.spots[0]) - fast * c.delay / Config.NET_TICK_RATE  # so that it is on the first spot in time
	var way: float = far - start + behind
	var run_: Callable = func(gone: float) -> void:
		var along: float = start + gone - behind
		var here: Vector2 = c.from + c.dir * along + c.dir.orthogonal() * off
		n.position = over(here, absf(sin(along / LEAP_PX + off)) * LEAP)
		trail.position = n.position + MapCam.now.turned(Vector3(0.0, 0.5 * big, -0.05))
		if glow != null:
			glow.position = n.position + MapCam.now.turned(Vector3(0.0, 1.2, 0.5))
		n.set_instance_shader_parameter(&"cell", Vector4(float(int(gone / STRIDE) % CreatureSim.WALK_FRAMES) * cell.x, row, cell.x, cell.y))
		n.set_instance_shader_parameter(&"there", clampf((along + HERD_IN) / HERD_IN, 0.0, 1.0) * clampf((far + HERD_PAST - along) / HERD_IN, 0.0, 1.0))
	run_.call(0.0)
	var t: Tween = home.create_tween()  # it goes with the cast
	t.tween_method(run_, 0.0, way + HERD_PAST, (way + HERD_PAST) / fast)
	t.tween_callback(func() -> void:
		n.queue_free()
		if glow != null:
			glow.queue_free()
		still(trail))
	return t


## One of the herd, not seen yet.
func _card(kind: StringName, big: float) -> MeshInstance3D:
	var cell: Vector2 = Vector2(CreatureView.cell_size(kind))
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = Cards3D.unit()
	n.material_override = _ghost(kind)
	n.rotation.y = MapCam.now.yaw
	n.scale = Vector3(cell.x * PX, cell.y * PX / cos(MapCam.now.angle), 1.0) * big
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_instance_shader_parameter(&"hue", SILVER * 0.8)
	n.set_instance_shader_parameter(&"there", 0.0)
	put(n)
	return n


static func _ghost(kind: StringName) -> ShaderMaterial:
	var id: String = "ghost_" + kind
	if not _mats.has(id):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load(GHOST) as Shader
		m.set_shader_parameter(&"sheet", CreatureView.sheet(kind, 0, true))
		_mats[id] = m
	return _mats[id] as ShaderMaterial


## They pass a spot: light runs out over the ground to both sides, the way the foes are thrown.
func _pass(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[s.done - 1]
	shock(at, c.radius * PX, SILVER * 0.8, 0.35)
	var out: Vector2 = c.dir.orthogonal() * (1.0 if s.done % 2 == 0 else -1.0)  # one side after the other: half the specks to fly
	if not View3D.cheap():
		bits(over(at + out * c.radius * 0.4, 0.4), 12, Color(1.0, 2.4, 1.9), 0.5, {"dir": Vector3(out.x, 0.6, out.y), "slow": 1.5, "fast": 5.0, "spread": 35.0})
	_shake(at, SHAKE_ROCK * 0.7)


# --- the forest of a night ----------------------------------------------------------------------------------------------------------------

## A seed flies from his hand, and a ring as wide as the blow comes up round where it will land.
func _seeded(c: ChoiceCasts.Cast) -> void:
	_thrown(c, _wood_hue() * 1.4, SEED, SEED_UP, seconds(Sent.TICKS))
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	var sec: float = seconds(c.delay)
	var ring: MeshInstance3D = mark(Mark.CIRCLE, at, wide, _wood_hue())
	ring.set_instance_shader_parameter(&"points", 5.0)
	run(ring, &"grow", 0.0, 1.0, sec * 0.8)
	run(ring, &"there", 1.0, 0.0, 0.6, sec + 0.4)
	drop(ring, sec + 1.1)


## It lands and the ground stirs, roots running out in the ring.
func _sprout(c: ChoiceCasts.Cast) -> void:
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	var sec: float = seconds(maxi(c.lands_at(0) - c.age, 1))
	dust(over(at, 0.1), 12, Vector3(0.8, 0.1, 0.6))
	for i: int in 5:
		var a: float = TAU * i / 5.0 + 0.4
		_root(at, Vector2(cos(a), sin(a)) * wide * rng.randf_range(0.7, 0.95), sec)


## The tree stands there at once, the flowers open, and whoever it met drags its roots about.
func _bloom_out(c: ChoiceCasts.Cast, s: Show, a: Arena) -> void:
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	_shake(at, SHAKE_LAST)
	shock(at, wide * 1.1, _wood_hue() * 1.3, 0.45)
	var tree: MeshInstance3D = _tree(over(at))
	ease_to(tree, ^"scale", Vector3.ONE * TREE_BIG, 0.22, Tween.TRANS_BACK)
	ease_to(tree, ^"rotation:y", 0.8, 0.9)
	var shrink: Tween = tree.create_tween()
	shrink.tween_interval(TREE_STAYS)
	shrink.tween_property(tree, ^"scale", Vector3.ONE * 0.02, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	shrink.tween_callback(tree.queue_free)
	var glow: Glow = lamp(over(at, 2.0) + MapCam.now.turned(Vector3(0, 0, 1.2)), Color(0.7, 1.0, 0.5) if _wood_hue() == LEAF else Color(0.75, 0.66, 1.0), 6.0, 7.0)
	ease_to(glow, ^"bright", 0.0, 1.2, Tween.TRANS_QUAD)
	drop(glow, 1.25)
	_roots_out(c, s, a)
	if plain() != Look.OLD:
		_thorns(at, wide)
		return
	for i: int in 3:
		var many: int = 5 + i * 4
		for j: int in many:
			var turn: float = TAU * j / many + rng.randf() * 0.4
			var f: MeshInstance3D = solid(flower_mesh(i), over(beside(at, Vector2(cos(turn), sin(turn)) * wide * (0.35 + 0.28 * i) * rng.randf_range(0.9, 1.05))), 0.01)
			look(f, 1.0)
			ease_to(f, ^"scale", Vector3.ONE * rng.randf_range(0.7, 1.0), 0.3, Tween.TRANS_BACK)
			melt(f, 0.5, 0.8 + rng.randf() * 0.3)
	bits(over(at, 2.6), 70, Color(1.9, 1.1, 1.25), 1.5, {"box": Vector3(1.2, 0.8, 0.9), "slow": 0.6, "fast": 3.0, "spread": 180.0, "g": -2.0, "size": 1.8, "damp": 1.0})


static func _wood_hue() -> Vector3:
	return NIGHT if plain() == Look.RULE else LEAF


## Teeth of root break out all round the tree, leaning outward, and the ground and splinters fly.
func _thorns(at: Vector2, wide: float) -> void:
	cracked(at, wide, _wood_hue() * 1.2, 0.5)
	for i: int in THORNS:
		var a: float = TAU * (i + rng.randf() * 0.5) / THORNS
		var high: float = rng.randf_range(0.8, 1.35)
		var foot: Vector3 = over(beside(at, Vector2(cos(a), sin(a) / Ground3D.A) * wide * rng.randf_range(0.5, 0.75)))
		var n: MeshInstance3D = solid(_teeth[i % _teeth.size()], foot + Vector3(0.0, -high, 0.0), high)
		n.rotation = Vector3(sin(a) * 0.45, 0.0, -cos(a) * 0.45)
		look(n, 0.0, _wood_hue() * 0.3)
		ease_to(n, ^"position:y", foot.y - 0.06, 0.12, Tween.TRANS_BACK)
		melt(n, 0.3, 0.7 + rng.randf() * 0.2)
	bits(over(at, 0.4), 40, SPLINTER, 0.8, {"box": Vector3(1.0, 0.2, 1.0), "slow": 3.0, "fast": 8.0, "spread": 70.0, "g": -14.0, "size": 2.4, "solid": true})
	dust(over(at, 0.1), 16, Vector3(wide * 0.7, 0.05, wide * 0.7))


## Its roots go to everyone it met that is slowed by now, once each.
func _roots_out(c: ChoiceCasts.Cast, s: Show, a: Arena) -> void:
	var at: Vector2 = c.spots[0]
	for h: HereticSim in a.heretics:
		if h.slowed() and _first(c, s, h):
			_bind(at, h, h.pos, h.slow_pct, 1.0)
	for q: CreatureSim in a.hunted():
		if q.slowed() and _first(c, s, q):
			_bind(at, q, q.pos, q.slow_pct, 1.0)
	if a.boss != null and a.boss.sim != null and a.boss.sim.slowed() and _first(c, s, a.boss.sim):
		_bind(at, a.boss.sim, a.boss.sim.pos, a.boss.sim.slow_pct, COIL_LEADER)


static func _first(c: ChoiceCasts.Cast, s: Show, foe: Object) -> bool:
	var it: int = foe.get_instance_id()
	var yes: bool = c.met.has(it) and not s.bound.has(it)
	if yes:
		s.bound[it] = true
	return yes


func _tree(at: Vector3) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = Solids3D.mesh(&"tree_3")
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # it stands for a moment
	n.position = at
	n.scale = Vector3.ONE * 0.02
	n.set_instance_shader_parameter(&"tree_tall", -1.0)  # bark
	put(n)
	return n


func _root(at: Vector2, off: Vector2, sec: float) -> void:
	var pts: PackedVector3Array = []
	for i: int in 11:
		var k: float = i / 10.0
		var side: Vector2 = off.orthogonal().normalized() * sin(k * 7.0) * 0.25 * k
		pts.append(over(beside(at, off * k + side), 0.08 + 0.25 * absf(sin(k * 9.0)) * (1.0 - k * 0.5)))
	_grow(pts, 0.17, sec)


## A root runs from the tree to `whom` at `there`, and up round it: that part goes with it while the slow of `pct` lasts (_hold_on).
func _bind(at: Vector2, whom: Object, there: Vector2, pct: int, big: float) -> void:
	var pts: PackedVector3Array = []
	for i: int in 8:
		pts.append(over(at.lerp(there, i / 7.0), 0.06 + 0.16 * absf(sin(i * 1.4))))
	_grow(pts, COIL_THICK, 0.2)
	for held: Coil in _coils:
		if held.whom.get_ref() == whom:
			held.pct = pct  # another forest's: the same roots hold on
			return
	var was: Node3D = home
	home = null  # it outlives the cast's picture
	var c: Coil = Coil.new()
	c.node = solid(_coil_mesh(), over(there), big)
	c.whom = weakref(whom)
	c.pct = pct
	look(c.node, 0.8)
	run(c.node, &"grown", 0.0, 1.0, 0.25)
	_coils.append(c)
	home = was


static func _coil_mesh() -> ArrayMesh:
	if _coil == null:
		var pts: PackedVector3Array = []
		for i: int in 16:
			var turn: float = i * 0.7
			var r: float = COIL_WIDE - i * 0.012
			pts.append(Vector3(cos(turn) * r, 0.08 + i * 0.06, sin(turn) * r))
		_coil = vine(pts, COIL_THICK, BARK, SPROUT)
	return _coil


## The roots go where their foes go, and let go of one that is dead, gone or no longer slowed by them.
func _hold_on() -> void:
	var left: Array[Coil] = []
	for c: Coil in _coils:
		var s: Object = c.whom.get_ref()
		if s == null:
			c.node.queue_free()
			continue
		var on: bool = s.call(&"slowed")
		var pct: int = s.get(&"slow_pct")
		if not on or pct < c.pct:
			melt(c.node, 0.3)
			continue
		var at: Vector2 = s.get(&"pos")
		c.node.position = over(c.way.over(at, _of == null or not _of.casts.mirror, Cards3D.GLIDE_MAX_PX))
		left.append(c)
	_coils = left


func _grow(pts: PackedVector3Array, thick: float, sec: float) -> void:
	var v: MeshInstance3D = solid(vine(pts, thick, BARK, SPROUT), Vector3.ZERO)
	look(v, 0.8)
	run(v, &"grown", 0.0, 1.0, sec)
	run(v, &"gone", 0.0, 1.0, 0.4, sec + 0.9)
	drop(v, sec + 1.35)
