class_name Casts3D
extends CastFx
## The choice skills (key 3) in 3D: looks at the arena's casts (ChoiceCasts) and shows each from the tick it began; what comes down comes down
## when the rules say so (Cast.done), so a blow is felt where and when it is seen. View only.

const SWORD: PackedStringArray = [
	"...ggg", "..ggGG", "...ggg", "....kk", "....kk", "....kK", "....kk", "....kk", "g...gg", "ggggGG", ".gggGG", "..gggR", "...bbw", "...bww", "...bww",
	"...bww", "...bbw", "...bww", "...bww", "...bww", "...bbw", "...bww", "...bww", "...bww", "...bbw", "...bww", "...bww", "...bww", "...bbw", "...bww",
	"...bww", "....bw", "....bw", ".....w", ".....w"]
const SWORD_HUES: Dictionary = {"g": Color(0.86, 0.6, 0.2, 0.5), "G": Color(1.0, 0.82, 0.4, 0.8), "k": Color(0.42, 0.26, 0.16, 0.0), "K": Color(0.55, 0.36, 0.2, 0.0),
	"R": Color(1.0, 0.95, 0.8, 1.6), "b": Color(0.72, 0.76, 0.84, 0.5), "w": Color(1.0, 0.97, 0.88, 1.2)}
const AMBER: Vector3 = Vector3(1.9, 0.85, 0.25)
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

## One cast's picture.
class Show:
	extends RefCounted
	## Everything of it hangs on this, and goes with it.
	var root: Node3D = Node3D.new()
	var done: int = 0
	var blade: MeshInstance3D
	var ring: MeshInstance3D
	var sky: MeshInstance3D
	var glow: OmniLight3D
	var rocks: Array[MeshInstance3D] = []

## How much of the light is gone now (View3D takes it off).
var dark: float = 0.0
var _dark_to: float = 0.0
var _shows: Dictionary[int, Show] = {}
var _warm: bool = false
static var _sword: ArrayMesh
static var _spires: Array[ArrayMesh] = []


func setup(p_ground: Ground3D) -> void:
	ground = p_ground


## Makes what the first cast would stop the game for: the meshes and, small and out of sight under the ground, one of each thing drawn.
func ready_all() -> void:
	_warm = true
	if _sword == null:
		_sword = voxels(SWORD, SWORD_HUES, 2.0, true)
		for i: int in SPIRES:
			_spires.append(spire(1.0, 0.2, Color(0.3, 0.23, 0.2, 0.0), Color(0.68, 0.57, 0.45, 0.0), i + 1))
	var at: Vector2 = Vector2.ZERO if View3D.live == null else View3D.live.main.player.position
	var one: Array[Node3D] = [mark(Mark.CIRCLE, at, 0.1, Vector3.ZERO), beam(Beam.PILLAR, over(at), Vector2(0.1, 0.1), Vector3.ZERO),
		solid(_sword, over(at, -1.0), 0.02), solid(_spires[0], over(at, -1.0), 0.02), bits(over(at, -1.0), 2, Color.BLACK, 0.2, {"size": 0.1}),
		bits(over(at, -1.0), 2, Color.BLACK, 0.2, {"size": 0.1, "solid": true, "box": Vector3.ONE * 0.1})]
	for n: Node3D in one:
		drop(n, 0.5)


## `a`: the arena shown (null: none). `open`: key 3 is in use here, so its things are made ahead.
func follow(a: Arena, open: bool, delta: float) -> void:
	if open and not _warm:
		ready_all()
	dark = move_toward(dark, _dark_to, delta * DARKEST / (DARK_SEC if _dark_to > 0.0 else DARK_SEC * 0.5))
	var on: Dictionary[int, bool] = {}
	if a != null:
		for c: ChoiceCasts.Cast in a.casts.list:
			on[c.id] = true
			_go(c)
	for id: int in _shows.keys():
		if not on.has(id):
			_shows[id].root.queue_free()  # over, or gone before its time (another map, a fight that ended)
			_shows.erase(id)
			_dark_to = 0.0


func _go(c: ChoiceCasts.Cast) -> void:
	if not _shows.has(c.id):
		_shows[c.id] = Show.new()
		add_child(_shows[c.id].root)
		home = _shows[c.id].root
		if c.skill == Skills.JUDGEMENT:
			_hang(c, _shows[c.id])
	var s: Show = _shows[c.id]
	home = s.root
	while s.done < c.done:
		s.done += 1
		match c.skill:
			Skills.JUDGEMENT: _fall(c, s)
			Skills.UPHEAVAL: _rise(c, s)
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
	s.sky = beam(Beam.SHAFTS, over(at) + Vector3(0, 0, -1.0), Vector2(c.radius * PX * 2.2, 13.0), GOLD * 0.35)
	run(s.sky, &"there", 0.0, 1.0, sec * 0.8)
	s.blade = solid(_sword, over(at, HANGS), BLADE)
	s.blade.rotation = Vector3(0.0, 0.5, 0.0)
	look(s.blade, 1.0, GOLD * 0.7)
	s.blade.set_instance_shader_parameter(&"grain", 0.08)
	run(s.blade, &"gone", 1.0, 0.0, sec * 0.55)
	s.glow = lamp(over(at, 4.0), Color(1.0, 0.8, 0.45), 0.0, 10.0)
	ease_to(s.glow, ^"light_energy", 3.0, sec * 0.8)
	bits(over(at, 4.0), 40, Color(2.4, 1.7, 0.7), sec, {"box": Vector3(1.2, 2.8, 0.5), "g": 0.0, "radial": -7.0, "slow": 0.0, "fast": 0.4, "spread": 180.0, "burst": 0.2})


## It goes in: the ring breaks into light, the ground cracks, and the sword stands a moment and falls to sparks.
func _fall(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	_dark_to = 0.0
	_shake(at, SHAKE_SWORD)
	s.blade.position.y = over(at, -DEEP).y
	s.glow.light_energy = 13.0
	s.glow.position = over(at, 2.2)
	shock(at, wide * 1.12, GOLD * 1.5, 0.45)
	shock(at, wide * 0.65, Vector3(1.8, 1.6, 1.2), 0.3)
	pillar(over(at) + Vector3(0, 0, -0.6), 2.4, 13.0, GOLD * 0.8, 0.45)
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
	ease_to(s.glow, ^"light_energy", 0.0, 1.0, Tween.TRANS_QUAD)
	drop(s.glow, 1.05)
	melt(s.blade, 0.45, 0.4)


# --- the upheaval -------------------------------------------------------------------------------------------------------------------------

## The next spot's rocks break out of the ground, higher from one to the next, the last the highest; all sink back a while after it.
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
	ease_to(s.glow, ^"light_energy", 0.0, 0.8, Tween.TRANS_QUAD)
	drop(s.glow, 0.85)
	for rock: MeshInstance3D in s.rocks:
		var t: Tween = rock.create_tween()
		t.tween_interval(0.5 + rng.randf() * 0.15)
		t.tween_property(rock, ^"position:y", rock.position.y - 3.4, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(rock.queue_free)


## Less of it for one who stands far off (Feel's rule).
static func _shake(at: Vector2, much: float) -> void:
	var v: View3D = View3D.live
	if v == null or v.main.player == null:
		return
	var off: float = v.main.player.position.distance_to(at)
	PlayerCamera.add_trauma(much * clampf(1.0 - off / Config.SHAKE_NEAR_PX, 0.0, 1.0))
