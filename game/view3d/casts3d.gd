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
const SILVER: Vector3 = Vector3(0.62, 1.25, 1.0)
const LEAF: Vector3 = Vector3(0.65, 1.3, 0.45)
const FLOWER: PackedStringArray = [".p.p.", "ppypp", ".pyp.", "..s..", ".ss..", "..s.."]
const PETALS: Array[Color] = [Color(1.0, 0.62, 0.7, 0.6), Color(1.0, 0.95, 0.9, 0.7), Color(1.0, 0.85, 0.35, 0.7)]
## The herd: its kinds, how far behind the first (units), how far off the line (a share of the half width) and how big.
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
static var _flowers: Array[ArrayMesh] = []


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
		elif c.skill == Skills.SPIRIT_HERD:
			_run_out(c)
		elif c.skill == Skills.NIGHT_FOREST:
			_sprout(c)
	var s: Show = _shows[c.id]
	home = s.root
	while s.done < c.done:
		s.done += 1
		match c.skill:
			Skills.JUDGEMENT: _fall(c, s)
			Skills.UPHEAVAL: _rise(c, s)
			Skills.SPIRIT_HERD: _pass(c, s)
			Skills.NIGHT_FOREST: _bloom_out(c)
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


# --- the herd of spirits ------------------------------------------------------------------------------------------------------------------

## The beasts of the wood as lights, out of the air behind him: the first of them is over each spot when the rules' blow falls there.
func _run_out(c: ChoiceCasts.Cast) -> void:
	shock(c.from, 2.0, SILVER, 0.5)
	bits(over(c.from, 0.3), 30, Color(0.8, 2.0, 1.6), 0.9, {"box": Vector3(1.4, 0.3, 1.0), "g": 1.0, "slow": 0.2, "fast": 1.2, "burst": 0.3})
	for r: Array in HERD:
		var kind: StringName = r[0]
		var behind: float = r[1]
		var off: float = r[2]
		var big: float = r[3]
		_spirit(c, kind, behind / PX, off * c.radius, big)


func _spirit(c: ChoiceCasts.Cast, kind: StringName, behind: float, off: float, big: float) -> void:
	var cell: Vector2 = Vector2(CreatureView.cell_size(kind))
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = Cards3D.unit()
	n.material_override = _ghost(kind)
	var turn: float = -1.0 if c.dir.x < 0.0 else 1.0  # the running sheet looks east
	n.scale = Vector3(cell.x * PX, cell.y * PX / cos(MapCam.now.angle), 1.0) * big
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_instance_shader_parameter(&"hue", SILVER * 0.8)
	n.set_instance_shader_parameter(&"flip", turn < 0.0)
	n.set_instance_shader_parameter(&"there", 0.0)
	put(n)
	var trail: GPUParticles3D = bits(over(c.from, 0.5), int(26 * big), Color(0.7, 1.9, 1.5), 0.5, {"stay": true, "burst": 0.0, "g": 0.4, "slow": 0.0, "fast": 0.7,
		"box": Vector3(0.5, 0.4, 0.1) * big})
	var glow: OmniLight3D = lamp(over(c.from, 1.2), Color(0.55, 1.0, 0.82), 2.6, 4.5) if off == 0.0 else null
	var far: float = c.from.distance_to(c.spots[c.spots.size() - 1])
	var fast: float = Skills.num_f(c.skill, "step_px") * Config.NET_TICK_RATE / c.every  # px a second, the blow's own
	var start: float = c.from.distance_to(c.spots[0]) - fast * c.delay / Config.NET_TICK_RATE  # so that it is on the first spot in time
	var way: float = far - start + behind
	var run_: Callable = func(gone: float) -> void:
		var along: float = start + gone - behind
		var here: Vector2 = c.from + c.dir * along + c.dir.orthogonal() * off
		n.position = over(here, absf(sin(along / 22.0 + off)) * 0.35)
		trail.position = n.position + Vector3(0.0, 0.5 * big, -0.05)
		if glow != null:
			glow.position = n.position + Vector3(0.0, 1.2, 0.5)
		n.set_instance_shader_parameter(&"cell", Vector4(float(int(gone / 16.0) % CreatureSim.WALK_FRAMES) * cell.x, cell.y, cell.x, cell.y))
		n.set_instance_shader_parameter(&"there", clampf((along + 24.0) / 24.0, 0.0, 1.0) * clampf((far + 14.0 - along) / 24.0, 0.0, 1.0))
	run_.call(0.0)
	var t: Tween = home.create_tween()  # it goes with the cast
	t.tween_method(run_, 0.0, way + 14.0, (way + 14.0) / fast)
	t.tween_callback(func() -> void:
		n.queue_free()
		if glow != null:
			glow.queue_free()
		still(trail))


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
	bits(over(at + out * c.radius * 0.4, 0.4), 12, Color(1.0, 2.4, 1.9), 0.5, {"dir": Vector3(out.x, 0.6, out.y), "slow": 1.5, "fast": 5.0, "spread": 35.0})
	_shake(at, SHAKE_ROCK * 0.7)


# --- the forest of a night ----------------------------------------------------------------------------------------------------------------

## A seed lands and the ground stirs: a ring as wide as the blow, roots running out in it.
func _sprout(c: ChoiceCasts.Cast) -> void:
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	var sec: float = float(c.delay) / Config.NET_TICK_RATE
	var ring: MeshInstance3D = mark(Mark.CIRCLE, at, wide, LEAF)
	ring.set_instance_shader_parameter(&"points", 5.0)
	run(ring, &"grow", 0.0, 1.0, sec * 0.8)
	run(ring, &"there", 1.0, 0.0, 0.6, sec + 0.4)
	drop(ring, sec + 1.1)
	dust(over(at, 0.1), 12, Vector3(0.8, 0.1, 0.6))
	for i: int in 5:
		var a: float = TAU * i / 5.0 + 0.4
		_root(at, Vector2(cos(a), sin(a)) * wide * rng.randf_range(0.7, 0.95), sec)


## The tree stands there at once, the flowers open, and whoever it met drags its roots about.
func _bloom_out(c: ChoiceCasts.Cast) -> void:
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	_shake(at, SHAKE_LAST)
	shock(at, wide * 1.1, LEAF * 1.3, 0.45)
	var tree: MeshInstance3D = MeshInstance3D.new()
	tree.mesh = Solids3D.mesh(&"tree_3")
	tree.position = over(at)
	tree.scale = Vector3.ONE * 0.02
	put(tree)
	ease_to(tree, ^"scale", Vector3.ONE * 1.25, 0.22, Tween.TRANS_BACK)
	ease_to(tree, ^"rotation:y", 0.8, 0.9)
	var shrink: Tween = tree.create_tween()
	shrink.tween_interval(0.95)
	shrink.tween_property(tree, ^"scale", Vector3.ONE * 0.02, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	shrink.tween_callback(tree.queue_free)
	var glow: OmniLight3D = lamp(over(at, 2.0) + Vector3(0, 0, 1.2), Color(0.7, 1.0, 0.5), 6.0, 7.0)
	ease_to(glow, ^"light_energy", 0.0, 1.2, Tween.TRANS_QUAD)
	drop(glow, 1.25)
	for i: int in 3:
		var many: int = 5 + i * 4
		for j: int in many:
			var a: float = TAU * j / many + rng.randf() * 0.4
			var f: MeshInstance3D = solid(_flower(i), over(beside(at, Vector2(cos(a), sin(a)) * wide * (0.35 + 0.28 * i) * rng.randf_range(0.9, 1.05))), 0.01)
			look(f, 1.0)
			ease_to(f, ^"scale", Vector3.ONE * rng.randf_range(0.7, 1.0), 0.3, Tween.TRANS_BACK)
			melt(f, 0.5, 0.8 + rng.randf() * 0.3)
	bits(over(at, 2.6), 70, Color(1.9, 1.1, 1.25), 1.5, {"box": Vector3(1.2, 0.8, 0.9), "slow": 0.6, "fast": 3.0, "spread": 180.0, "g": -2.0, "size": 1.8, "damp": 1.0})
	var v: View3D = View3D.live
	if v == null:
		return
	var a_: Arena = v.main.arenas[v.main.current_map]
	for h: HereticSim in a_.heretics:
		if h.alive() and c.met.has(h.get_instance_id()):
			_bind(at, h.pos)


static func _flower(i: int) -> ArrayMesh:
	while _flowers.size() < PETALS.size():
		_flowers.append(voxels(FLOWER, {"p": PETALS[_flowers.size()], "y": Color(1.0, 0.75, 0.3, 1.6), "s": Color(0.45, 0.6, 0.25, 0.3)}, 1.0))
	return _flowers[i % _flowers.size()]


func _root(at: Vector2, off: Vector2, sec: float) -> void:
	var pts: PackedVector3Array = []
	for i: int in 11:
		var k: float = i / 10.0
		var side: Vector2 = off.orthogonal().normalized() * sin(k * 7.0) * 0.25 * k
		pts.append(over(beside(at, off * k + side), 0.08 + 0.25 * absf(sin(k * 9.0)) * (1.0 - k * 0.5)))
	_grow(pts, 0.17, sec)


## A root runs from the tree to `whom` and up round it.
func _bind(at: Vector2, whom: Vector2) -> void:
	var pts: PackedVector3Array = []
	for i: int in 7:
		pts.append(over(at.lerp(whom, i / 7.0), 0.06 + 0.16 * absf(sin(i * 1.4))))
	for i: int in 16:
		var a: float = i * 0.7
		var r: float = 0.5 - i * 0.012
		pts.append(over(whom, 0.08 + i * 0.06) + Vector3(cos(a) * r, 0.0, sin(a) * r))
	_grow(pts, 0.1, 0.2)


func _grow(pts: PackedVector3Array, thick: float, sec: float) -> void:
	var v: MeshInstance3D = solid(vine(pts, thick, Color(0.34, 0.25, 0.16, 0.0), Color(0.5, 0.78, 0.26, 0.5)), Vector3.ZERO)
	look(v, 0.8)
	run(v, &"grown", 0.0, 1.0, sec)
	run(v, &"gone", 0.0, 1.0, 0.4, sec + 0.9)
	drop(v, sec + 1.35)


## Less of it for one who stands far off (Feel's rule).
static func _shake(at: Vector2, much: float) -> void:
	var v: View3D = View3D.live
	if v == null or v.main.player == null:
		return
	var off: float = v.main.player.position.distance_to(at)
	PlayerCamera.add_trauma(much * clampf(1.0 - off / Config.SHAKE_NEAR_PX, 0.0, 1.0))
