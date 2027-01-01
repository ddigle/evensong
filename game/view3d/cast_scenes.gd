class_name CastScenes
extends CastFx
## The pictures of the choice skills that stand or fall in many places (Casts3D plays them): the paladin's bulwark, the archer's stars, the
## cleric's bell and window, the miner's vein, the herbalist's moon caps. What a blow does shows when the rules' blow falls (Cast.done).
## PROVISIONAL (by eye): every size, count, height and time in here but those the cast itself gives. The cheap picture (View3D.cheap) leaves out the
## specks that come once a star, a crystal or a pane, half the bell's flowers and every crystal's smaller one.

const DOME: String = "res://view3d/casts/dome.gdshader"
const ROSE: String = "res://view3d/casts/rose.gdshader"
const ROSE_FLOOR: String = "res://view3d/casts/rose_floor.gdshader"
const SHIELD: PackedStringArray = [
	".....gg", "..gggGG", "gggbbbG", "gbbbbbG", "gbbbbbG", "gbbbbGw", "gbbbGGw", "gbbGwww", "gbbbGGw", "gbbbbGw", "gbbbbbG", "ggbbbbG", ".gbbbbG", ".ggbbbG",
	"..ggbbG", "...ggbG", "....ggG", "......g"]
const SHIELD_HUES: Dictionary = {"g": Color(0.8, 0.56, 0.2, 0.5), "G": Color(1.0, 0.84, 0.44, 1.0), "b": Color(0.3, 0.42, 0.66, 0.25), "w": Color(1.0, 0.96, 0.82, 1.6)}
const FLOWER: PackedStringArray = [".p.p.", "ppypp", ".pyp.", "..s..", ".ss..", "..s.."]
const PETALS: Array[Color] = [Color(1.0, 0.62, 0.7, 0.6), Color(1.0, 0.95, 0.9, 0.7), Color(1.0, 0.85, 0.35, 0.7)]
const BRASS: Color = Color(0.85, 0.6, 0.24, 0.5)
const BRASS_DARK: Color = Color(0.5, 0.32, 0.14, 0.2)
const BRASS_LIGHT: Color = Color(1.0, 0.86, 0.5, 1.0)
const GLASS: Array[Color] = [Color(0.3, 0.55, 1.0), Color(1.0, 0.38, 0.55), Color(1.0, 0.76, 0.32)]
const STONES: Array[Color] = [Color(0.35, 0.9, 0.95, 1.0), Color(1.0, 0.62, 0.22, 1.0), Color(0.86, 0.95, 1.0, 1.0), Color(0.45, 0.95, 0.6, 1.0)]
const AMBER: Vector3 = Vector3(1.9, 0.85, 0.25)
const SILVER: Vector3 = Vector3(0.62, 1.25, 1.0)
const TEAL: Vector3 = Vector3(0.25, 1.35, 1.15)
## Where the stars come from, seen from where they land.
const STAR_WAY: Vector3 = Vector3(-0.308, 0.941, -0.137)
## The caps in shares of the blow's radius, and how big: the last, in the middle, is the great one.
const CAPS: Array[Vector3] = [Vector3(-0.6, 0.45, 0.6), Vector3(-0.35, -0.65, 0.7), Vector3(0.45, 0.6, 0.65), Vector3(0.7, -0.3, 0.75), Vector3(-0.85, -0.2, 0.5),
	Vector3(0.15, -0.88, 0.55), Vector3(0.0, 0.0, 1.35)]
## What the caps breathe out: two colours as they are. One turned a little for each speck (vary) lost all its green on the way, and pure magenta squares
## looked like a picture that is missing. PROVISIONAL (by eye).
const SPORES: Array[Color] = [Color(0.8, 0.52, 1.6), Color(0.5, 1.15, 1.4)]
const SHIELDS: int = 9
const CRYSTALS: int = 14
## PROVISIONAL (by eye): how high the bell and its size, how high a star waits over its foe and how long it falls (s), the window's width, how
## high its middle and how far behind its place (units), and how much it hides of what is behind it till it flares.
const BELL_HIGH: float = 6.6
const BELL: float = 0.95
const STAR_HIGH: float = 2.4
const STAR_FALLS: float = 0.14
const STAR_WIDE: float = 0.62  # in a picture of whole dots: from point to point (units, 64 dots each)
const HAND_HIGH: float = 1.9  # and what flies up from his hands begins over his head there: he is taller, and it lay on his face
const WINDOW: float = 4.6
const WINDOW_AT: Vector3 = Vector3(0.0, 3.9, -2.4)
const WINDOW_VEIL: float = 0.55
## PROVISIONAL (by eye): how the camera shakes (add_trauma): a small, a middle and a great blow.
const SHAKE_SMALL: float = 0.12
const SHAKE_MIDDLE: float = 0.35
const SHAKE_GREAT: float = 0.6

static var _made: Dictionary[String, ArrayMesh] = {}


## What ready_all() makes ahead of these: the meshes, and one of each material they alone use.
func ready_scenes() -> Array[Node3D]:
	var low: Vector3 = over(Vector2.ZERO, -1.0) if View3D.live == null else over(View3D.live.main.player.position, -1.0)
	var out: Array[Node3D] = [solid(shield_mesh(), low, 0.02), solid(bell_mesh(), low, 0.02), solid(tongue_mesh(), low, 0.02), solid(cap_mesh(), low, 0.02),
		_dome(low, 0.02), _window(low, 0.02), _window_floor(low, 0.02)]
	for i: int in STONES.size():
		out.append(solid(stone_mesh(i), low, 0.02))
	for i: int in PETALS.size():
		out.append(solid(flower_mesh(i), low, 0.02))
	return out


# --- meshes, each made once ----------------------------------------------------------------------------------------------------------------

static func shield_mesh() -> ArrayMesh:
	var key: String = by_look("shield")
	if not _made.has(key):
		_made[key] = voxels(SHIELD, SHIELD_HUES, 2.0, true)
	return _made[key]


static func bell_mesh() -> ArrayMesh:
	if not _made.has("bell"):
		var p: PackedVector2Array = [Vector2(1.45, 0.0), Vector2(1.62, 0.1), Vector2(1.5, 0.34), Vector2(1.5, 0.44), Vector2(1.2, 0.8), Vector2(1.02, 1.35),
			Vector2(0.98, 1.45), Vector2(0.94, 1.9), Vector2(0.8, 2.2), Vector2(0.4, 2.42), Vector2(0.3, 2.5), Vector2(0.32, 2.75), Vector2(0.01, 2.8)]
		_made["bell"] = turned(p, [BRASS_DARK, BRASS_LIGHT, BRASS, BRASS_LIGHT, BRASS, BRASS, BRASS_LIGHT, BRASS, BRASS, BRASS_LIGHT, BRASS_DARK, BRASS_DARK,
			BRASS_DARK], 24, 0.0, 1, true)
	return _made["bell"]


static func tongue_mesh() -> ArrayMesh:
	if not _made.has("tongue"):
		var p: PackedVector2Array = [Vector2(0.01, -0.35), Vector2(0.3, -0.1), Vector2(0.26, 0.2), Vector2(0.08, 0.4), Vector2(0.06, 1.8)]
		var ivory: Color = Color(1.0, 0.95, 0.82, 1.0)
		_made["tongue"] = turned(p, [ivory, ivory, ivory, BRASS_DARK, BRASS_DARK], 8)
	return _made["tongue"]


static func cap_mesh() -> ArrayMesh:
	if not _made.has("cap"):
		var stem: Color = Color(0.75, 0.86, 0.8, 0.35)
		var gill: Color = Color(0.5, 1.0, 0.85, 1.5)
		var cap: Color = Color(0.1, 0.48, 0.5, 0.5)
		var top: Color = Color(0.3, 0.86, 0.78, 0.8)
		var p: PackedVector2Array = [Vector2(0.34, 0.0), Vector2(0.24, 0.25), Vector2(0.2, 0.95), Vector2(0.24, 1.3), Vector2(1.02, 1.12), Vector2(1.14, 1.2),
			Vector2(1.04, 1.5), Vector2(0.72, 1.82), Vector2(0.3, 2.0), Vector2(0.01, 2.04)]
		_made["cap"] = turned(p, [stem, stem, stem, gill, gill, Color(0.7, 1.0, 0.9, 1.6), cap, cap, top, top], 16, 0.02, 3, true)
	return _made["cap"]


## A crystal one unit high.
static func stone_mesh(i: int) -> ArrayMesh:
	var key: String = "stone_%d" % (i % STONES.size())
	if not _made.has(key):
		var hue: Color = STONES[i % STONES.size()]
		var p: PackedVector2Array = [Vector2(0.13, 0.0), Vector2(0.18, 0.25), Vector2(0.155, 0.74), Vector2(0.01, 1.0)]
		_made[key] = turned(p, [hue.darkened(0.45), hue, hue.lightened(0.2), hue.lightened(0.75)], 6, 0.1, i + 1)
	return _made[key]


static func flower_mesh(i: int) -> ArrayMesh:
	var key: String = by_look("flower_%d" % (i % PETALS.size()))
	if not _made.has(key):
		_made[key] = voxels(FLOWER, {"p": PETALS[i % PETALS.size()], "y": Color(1.0, 0.75, 0.3, 1.6), "s": Color(0.45, 0.6, 0.25, 0.3)}, 1.0)
	return _made[key]


## A thin thing whose length is its y lies along `way`, its flat side to the camera.
static func along(n: Node3D, way: Vector3) -> void:
	var big: Vector3 = n.scale
	var side: Vector3 = way.cross(MapCam.now.turned(Vector3(0.0, sin(MapCam.now.angle), cos(MapCam.now.angle)))).normalized()
	n.basis = Basis(side, way, side.cross(way)).scaled_local(big)


static func seconds(ticks: int) -> float:
	return float(ticks) / Config.NET_TICK_RATE


# --- the bulwark --------------------------------------------------------------------------------------------------------------------------

func _dome(at: Vector3, reach: float) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = _sheet("ball")
	n.material_override = shader(DOME)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at
	n.scale = Vector3(1.0, 1.0, 1.0 / Ground3D.A) * reach  # its foot is the rules' circle
	n.set_instance_shader_parameter(&"hue", GOLD * 0.5)
	put(n)
	return n


## Shields come up round him, a dome of light over them.
func bulwark_up(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	s.ring = mark(Mark.WHEEL, at, wide, GOLD * 0.6)
	run(s.ring, &"grow", 0.0, 1.0, 0.3)
	run(s.ring, &"turn", 0.0, 1.6, seconds(c.delay))
	s.glow = lamp(over(at, 2.0), Color(1.0, 0.84, 0.5), 0.0, 8.0)
	ease_to(s.glow, ^"bright", 2.4, 0.4)
	for i: int in SHIELDS:
		var a: float = TAU * i / SHIELDS
		var foot: Vector3 = over(beside(at, Vector2(cos(a), sin(a) / Ground3D.A) * wide * 0.93))
		var n: MeshInstance3D = solid(shield_mesh(), foot + Vector3(0.0, -2.2, 0.0), 1.1)
		n.rotation.y = PI / 2.0 - a
		look(n, 0.7, GOLD * 0.35)
		n.set_instance_shader_parameter(&"grain", 0.1)
		s.rocks.append(n)
		var t: Tween = n.create_tween()
		t.tween_interval(i * 0.02)
		t.tween_property(n, ^"position:y", foot.y + 0.1, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	dust(over(at, 0.1), 20, Vector3(wide, 0.05, wide))
	s.sky = _dome(over(at), wide)
	run(s.sky, &"there", 0.0, 1.0, 0.3, 0.12)
	_shake(at, SHAKE_MIDDLE)


## What broke on it since the last look: the dome rings where it was hit.
func bulwark_struck(c: ChoiceCasts.Cast, s: Show) -> void:
	while s.seen < c.broken.size():
		var here: Vector2 = c.broken[s.seen]
		s.seen += 1
		var off: Vector2 = here - Combat.body_point(c.spots[0])
		var way: Vector3 = Vector3(off.x, 0.35 * c.radius, off.y).normalized()  # in the dome's own shape, which is drawn out to the north and south
		var dome: MeshInstance3D = s.sky
		if s.done == 0 and is_instance_valid(dome):
			var ring: Callable = func(v: float) -> void: dome.set_instance_shader_parameter(&"hit", Vector4(way.x, way.y, way.z, v))
			dome.create_tween().tween_method(ring, 1.0, 0.0, 0.45)
		bits(over(here, 0.3), 20, Color(3.0, 1.9, 0.7), 0.45, {"dir": Vector3(way.x, way.y, way.z / Ground3D.A).normalized(), "slow": 1.0, "fast": 5.0, "spread": 70.0})
		_shake(here, SHAKE_SMALL)


## The shields fly out and the dome bursts.
func bulwark_flung(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	_shake(at, SHAKE_GREAT)
	shock(at, wide * 1.15, GOLD * 1.5, 0.4)
	var from: Dictionary = {"box": Vector3(1.2, 0.4, 1.2), "slow": 3.0, "fast": 7.0, "spread": 88.0, "radial": 8.0}
	if in_dots():  # out of the dome, not out of him
		from["ring"] = wide * 0.8
	bits(over(at, 0.6), 70, Color(3.0, 2.0, 0.7), 0.8, from)
	run(s.sky, &"there", 1.0, 0.0, 0.2)
	ease_to(s.sky, ^"scale", s.sky.scale * 1.5, 0.22)
	drop(s.sky, 0.25)
	for n: MeshInstance3D in s.rocks:
		var way: Vector3 = ((n.position - over(at)) * Vector3(1, 0, 1)).normalized()
		look(n, 1.6, GOLD)
		ease_to(n, ^"position", n.position + way * 2.2 + Vector3(0.0, 0.4, 0.0), 0.4)
		ease_to(n, ^"rotation:x", -0.7, 0.4)
		melt(n, 0.3, 0.15)
	run(s.ring, &"there", 1.0, 0.0, 0.3)
	drop(s.ring, 0.35)
	s.glow.bright = 8.0
	ease_to(s.glow, ^"bright", 0.0, 0.7)
	drop(s.glow, 0.75)


# --- the rain of stars ----------------------------------------------------------------------------------------------------------------------

## An arrow of light goes up, and a star comes out over each of his foes.
func stars_out(c: ChoiceCasts.Cast, s: Show) -> void:
	var bow: Vector3 = _left_him(c, false, 1.4)
	var up: MeshInstance3D = beam(Beam.STREAK, bow, Vector2(0.4, 4.0), SILVER * 1.6)
	up.rotation.z = PI - 0.12
	ease_to(up, ^"position", bow + Vector3(0.0, 14.6, 0.0) + MapCam.now.turned(Vector3(1.2, 0.0, 0.0)), 0.3, Tween.TRANS_QUAD, Tween.EASE_IN)
	drop(up, 0.32)
	bits(over(c.from, HAND_HIGH if in_dots() else 1.6), 20, Color(1.0, 2.2, 1.7), 0.6, {"slow": 1.0, "fast": 5.0, "spread": 25.0})
	_star_each(c, s)


## One over each. A guest's own have to be as many as the host says (he hit one more in the meantime).
func _star_each(c: ChoiceCasts.Cast, s: Show) -> void:
	while s.rocks.size() > c.spots.size():
		var one: MeshInstance3D = s.rocks.pop_back()
		if is_instance_valid(one):
			one.queue_free()
	for i: int in range(s.rocks.size(), c.spots.size()):
		var n: MeshInstance3D
		if in_dots():
			n = star(over(c.spots[i], STAR_HIGH), STAR_WIDE, SILVER)
			var whole: Vector3 = n.scale
			n.scale = whole * 0.1
			ease_to(n, ^"scale", whole, 0.25, Tween.TRANS_BACK)
		else:
			n = solid(stone_mesh(2), over(c.spots[i], STAR_HIGH), 0.02)
			look(n, 2.2, SILVER)
			ease_to(n, ^"scale", Vector3(1.5, 0.7, 1.5), 0.25, Tween.TRANS_BACK)
		s.rocks.append(n)


## Each waits over its foe wherever that walks, and falls just before its blow.
func stars_wait(c: ChoiceCasts.Cast, s: Show) -> void:
	if s.rocks.size() != c.spots.size():
		_star_each(c, s)
	for i: int in range(s.done, s.rocks.size()):
		var left: float = seconds(c.lands_at(i) - c.age)
		var up: float = clampf(left / STAR_FALLS, 0.0, 1.0)
		var n: MeshInstance3D = s.rocks[i]
		n.position = over(c.spots[i], 0.2 + (STAR_HIGH - 0.2) * up)
		if n.material_override == shader(SOLID):
			n.rotation.y = c.age * 0.12


func star_lands(c: ChoiceCasts.Cast, s: Show) -> void:
	var i: int = s.done - 1
	var at: Vector2 = c.spots[i]
	s.rocks[i].queue_free()
	var tail: MeshInstance3D = beam(Beam.STREAK, over(at), Vector2(0.5, 5.0), SILVER * 1.7)
	along(tail, MapCam.now.turned(STAR_WAY))
	run(tail, &"there", 1.0, 0.0, 0.25)
	drop(tail, 0.28)
	shock(at, 1.1, SILVER * 1.4, 0.3)
	if not View3D.cheap():
		bits(over(at, 0.4), 14, Color(1.0, 2.4, 1.9), 0.5, {"slow": 1.5, "fast": 5.0, "spread": 60.0})
	if s.glow == null:
		s.glow = lamp(over(at, 1.0), Color(0.6, 1.0, 0.85), 0.0, 4.5)
	s.glow.position = over(at, 1.0)  # one light that goes from star to star
	s.glow.bright = 6.0
	_shake(at, SHAKE_SMALL)
	if s.done == c.spots.size():
		ease_to(s.glow, ^"bright", 0.0, 0.4)
		drop(s.glow, 0.45)


# --- the evening bell ------------------------------------------------------------------------------------------------------------------------

## The bell comes down out of the sky behind him, and swings so that its tongue strikes on each toll's tick.
func bell_down(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[0]
	s.ring = mark(Mark.WHEEL, at, c.radius * PX, GOLD * 0.5)
	run(s.ring, &"grow", 0.0, 1.0, seconds(c.delay))
	run(s.ring, &"turn", 0.0, 1.2, seconds(c.lands_at(c.spots.size() - 1)))
	s.sky = beam(Beam.SHAFTS, over(at) + MapCam.now.turned(Vector3(0, 0, -1.6)), Vector2(8.0, 13.0), GOLD * 0.3)
	run(s.sky, &"there", 0.0, 1.0, 0.5)
	s.glow = lamp(over(at, 3.4), Color(1.0, 0.8, 0.46), 0.0, 10.0)
	ease_to(s.glow, ^"bright", 2.4, 0.5)
	s.yoke = Node3D.new()
	put(s.yoke)
	s.yoke.position = over(at, BELL_HIGH + 5.0) + MapCam.now.turned(Vector3(0, 0, -1.3))
	s.yoke.rotation.y = MapCam.now.yaw
	for m: ArrayMesh in [bell_mesh(), tongue_mesh()] as Array[ArrayMesh]:
		var n: MeshInstance3D = solid(m, Vector3(0.0, -2.8 * BELL, 0.0), BELL)
		n.reparent(s.yoke, false)
		look(n, 0.45 if s.rocks.is_empty() else 1.4, GOLD * 0.35 if s.rocks.is_empty() else Vector3.ZERO)
		s.rocks.append(n)
	ease_to(s.yoke, ^"position:y", over(at, BELL_HIGH).y, seconds(c.delay) * 0.8, Tween.TRANS_BACK)
	var swing: Tween = s.yoke.create_tween()
	for i: int in c.spots.size():
		var way: float = 1.0 if i % 2 == 0 else -1.0
		swing.tween_interval(maxf(seconds(c.delay if i == 0 else c.every) - 0.4, 0.01))
		swing.tween_property(s.yoke, ^"rotation:z", -0.3 * way, 0.2).set_trans(Tween.TRANS_SINE)
		swing.tween_property(s.yoke, ^"rotation:z", 0.5 * way, 0.2).set_trans(Tween.TRANS_SINE)


func bell_tolls(c: ChoiceCasts.Cast, s: Show) -> void:
	var i: int = s.done - 1
	var last: bool = s.done == c.spots.size()
	var at: Vector2 = c.spots[i]
	var wide: float = c.radius * PX
	_shake(at, SHAKE_GREAT if last else SHAKE_MIDDLE)
	shock(at, wide * 1.05, GOLD * (1.0 + i * 0.25), 0.6)
	var air: MeshInstance3D = beam(Beam.GLOW, s.yoke.position + MapCam.now.turned(Vector3(0.0, -2.2, 1.2)), Vector2(6.0, 6.0), GOLD * 0.45)
	run(air, &"there", 1.0, 0.0, 0.5)
	drop(air, 0.55)
	s.glow.bright = 10.0 if last else 6.5
	ease_to(s.glow, ^"bright", 0.0 if last else 2.4, 0.6)
	bits(s.yoke.position + MapCam.now.turned(Vector3(0.0, -2.4, 0.4)), 24, Color(2.6, 1.8, 0.7), 1.0, {"box": Vector3(0.7, 0.1, 0.5), "dir": Vector3.DOWN, "slow": 0.5, "fast": 4.0,
		"spread": 80.0, "g": -2.0})
	if plain() == Look.OLD:
		_flowers_of_light(at, wide * (0.35 + 0.27 * i), (6 + i * 3) / (2 if View3D.cheap() else 1))
	else:
		cracked(at, wide, GOLD * 1.2, 0.35)
	if not last:
		return
	var rise: Tween = s.yoke.create_tween()
	rise.tween_interval(0.35)
	rise.tween_property(s.yoke, ^"position:y", s.yoke.position.y + 6.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	for n: MeshInstance3D in s.rocks:
		run(n, &"gone", 0.0, 1.0, 0.6, 0.45)  # its yoke takes it away
	drop(s.yoke, 1.2)
	for n: MeshInstance3D in [s.sky, s.ring] as Array[MeshInstance3D]:
		run(n, &"there", 1.0, 0.0, 0.7)
		drop(n, 0.75)
	drop(s.glow, 0.7)


func _flowers_of_light(at: Vector2, r: float, n: int) -> void:
	for i: int in n:
		var a: float = TAU * i / n + rng.randf() * 0.4
		var f: MeshInstance3D = solid(flower_mesh(1 + i % 2), over(beside(at, Vector2(cos(a), sin(a) / Ground3D.A) * r * rng.randf_range(0.85, 1.1))), 0.01)
		look(f, 1.2)
		ease_to(f, ^"scale", Vector3.ONE * rng.randf_range(0.8, 1.1), 0.3, Tween.TRANS_BACK)
		melt(f, 0.5, 0.6 + rng.randf() * 0.3)


# --- the rose window -------------------------------------------------------------------------------------------------------------------------

func _window(at: Vector3, wide: float) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = _sheet("middle")
	n.scale = Vector3(wide, wide, 1.0)
	n.material_override = shader(ROSE)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at
	n.rotation = Vector3(-0.32, MapCam.now.yaw, 0.0)  # it leans to the viewer
	n.set_instance_shader_parameter(&"size", wide)
	put(n)
	return n


func _window_floor(at: Vector3, reach: float) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = _sheet("ground")
	n.scale = Vector3(1.0, 1.0, 1.0 / Ground3D.A) * reach * 2.1
	n.material_override = shader(ROSE_FLOOR)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at
	n.set_instance_shader_parameter(&"reach", reach)
	put(n)
	n.set_instance_shader_parameter(&"mid", n.global_position)
	return n


## The window is drawn in the air behind its place; its light lies on the ground the whole time, and its nine petals burn one after another: the
## last when the blow comes.
func window_opens(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[0]
	var sec: float = seconds(c.delay)
	s.blade = _window(over(at) + MapCam.now.turned(WINDOW_AT), WINDOW)
	s.blade.set_instance_shader_parameter(&"there", WINDOW_VEIL)
	run(s.blade, &"drawn", 0.0, 1.0, 0.4)
	run(s.blade, &"lit", 0.0, 9.0, sec, 0.0, Tween.EASE_IN_OUT)
	s.ring = _window_floor(over(at, 0.05), c.radius * PX)
	run(s.ring, &"fall", 0.0, 1.0, 0.45)
	s.sky = beam(Beam.SHAFTS, over(at), Vector2(c.radius * PX * 1.8, WINDOW_AT.y + 1.0), GOLD * 0.35)
	along(s.sky, MapCam.now.turned(WINDOW_AT).normalized())
	run(s.sky, &"there", 0.0, 1.0, 0.5)
	s.glow = lamp(over(at, 2.0), Color(1.0, 0.72, 0.62), 0.0, 6.5)
	ease_to(s.glow, ^"bright", 3.0, 0.5)
	bits(over(c.from, HAND_HIGH if in_dots() else 1.4), 20, Color(2.4, 1.8, 0.8), 0.7, {"slow": 1.0, "fast": 5.0, "spread": 40.0, "g": 0.0})
	if plain() != Look.OLD:
		s.mending = mend(at, c.radius * PX)


## Its pluses are gone when the blow comes.
func window_waits(c: ChoiceCasts.Cast, s: Show) -> void:
	if s.mending != null and seconds(c.lands_at(0) - c.age) <= PLUS_ENDS + 0.05:
		still(s.mending, PLUS_ENDS)
		s.mending = null


func window_breaks(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[0]
	var mid: Vector3 = s.blade.position
	_shake(at, SHAKE_GREAT)
	s.blade.set_instance_shader_parameter(&"there", 1.0)
	run(s.blade, &"flare", 1.0, 3.2, 0.1)
	run(s.blade, &"gone", 0.0, 1.0, 0.45, 0.08, Tween.EASE_IN)
	drop(s.blade, 0.55)
	shock(at, c.radius * PX * 1.12, GOLD * 1.5, 0.45)
	pillar(over(at), 1.8, 8.0, GOLD * 0.7, 0.35)
	for hue: Color in GLASS.slice(0, 1 if View3D.cheap() else GLASS.size()):
		bits(mid, 24, Color(hue.r, hue.g, hue.b) * 2.2, 1.2, {"box": Vector3(1.6, 1.6, 0.2), "dir": MapCam.now.turned(Vector3(0.0, 0.2, 1.0)), "slow": 0.6, "fast": 4.0, "spread": 60.0, "g": -5.0,
			"size": 2.2})
	for n: MeshInstance3D in [s.ring, s.sky] as Array[MeshInstance3D]:
		run(n, &"there", 1.0, 0.0, 0.6)
		drop(n, 0.65)
	s.glow.bright = 9.0
	ease_to(s.glow, ^"bright", 0.0, 0.7)
	drop(s.glow, 0.75)


# --- the bright vein -------------------------------------------------------------------------------------------------------------------------

## His pick is in the ground: light runs out in its cracks.
func vein_runs(c: ChoiceCasts.Cast, s: Show) -> void:
	s.ring = mark(Mark.CRACKS, c.spots[0], c.radius * PX, Vector3(0.3, 0.9, 1.0))
	run(s.ring, &"grow", 0.0, 1.0, seconds(c.delay))
	shock(c.spots[0], 1.6, AMBER, 0.3)
	s.glow = lamp(over(c.spots[0], 1.2), Color(0.8, 0.95, 1.0), 0.0, 8.0)
	ease_to(s.glow, ^"bright", 3.0, seconds(c.delay))


## Crystals break out all round him, and a light comes to him out of each foe it met: his endurance.
func vein_breaks(c: ChoiceCasts.Cast, s: Show, a_: Arena) -> void:
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	_shake(at, SHAKE_GREAT)
	shock(at, wide * 1.05, Vector3(1.0, 1.7, 1.8), 0.45)
	for i: int in CRYSTALS:
		var a: float = i * 2.4 + 0.6
		var r: float = wide * (0.3 + 0.62 * float(i) / CRYSTALS)
		var foot: Vector3 = over(beside(at, Vector2(cos(a), sin(a) / Ground3D.A) * r))
		for j: int in 1 if View3D.cheap() else 2:
			var high: float = (0.9 + 0.5 * rng.randf()) * (1.0 if j == 0 else 0.6)
			var n: MeshInstance3D = solid(stone_mesh(i), foot + Vector3(0.28 * j, -high, 0.1 * j), high)
			n.rotation = Vector3(sin(a) * 0.3, rng.randf() * TAU, -cos(a) * 0.3 - 0.35 * j)
			look(n, 0.9, SILVER * 0.4)
			ease_to(n, ^"position:y", foot.y - 0.06, 0.14, Tween.TRANS_BACK)
			melt(n, 0.25, 0.4 + r * 0.05)
		if i % 2 == 0 and not View3D.cheap():
			var hue: Color = STONES[i % STONES.size()]
			bits(foot + Vector3(0.0, 0.3, 0.0), 8, Color(hue.r, hue.g, hue.b) * 2.4, 0.6, {"slow": 1.5, "fast": 5.0, "spread": 45.0})
	s.glow.bright = 9.0
	ease_to(s.glow, ^"bright", 0.0, 0.8)
	drop(s.glow, 0.85)
	run(s.ring, &"there", 1.0, 0.0, 0.6, 0.2)
	drop(s.ring, 0.85)
	for foe: Vector2 in met_at(c, a_):
		_drawn_home(foe, c.owner_id, at)


## Where the heretics and the leader stand that cast `c` met (the dying too).
static func met_at(c: ChoiceCasts.Cast, a: Arena) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for h: HereticSim in a.heretics:
		if c.met.has(h.get_instance_id()):
			out.append(h.pos)
	if a.boss != null and a.boss.sim != null and c.met.has(a.boss.sim.get_instance_id()):
		out.append(a.boss.sim.pos)
	return out


## A light flies from `foe` to the player with instance id `whom`, wherever he goes (to `at` without him).
func _drawn_home(foe: Vector2, whom: int, at: Vector2) -> void:
	var from: Vector3 = over(foe, 0.9)
	var n: MeshInstance3D = beam(Beam.GLOW, from, Vector2(0.9, 0.9), Vector3(1.2, 2.2, 2.4))
	var high: float = rng.randf_range(0.8, 1.6)
	var fly: Callable = func(k: float) -> void:
		var p: Player = Creatures.player_of(whom)
		var to: Vector3 = over(at if p == null else p.position, 0.9)
		n.position = from.lerp(to, k * k) + Vector3(0.0, sin(k * PI) * high, 0.0)
	var t: Tween = n.create_tween()
	t.tween_interval(0.12)
	t.tween_method(fly, 0.0, 1.0, 0.45)
	t.tween_callback(n.queue_free)


# --- the moon caps ---------------------------------------------------------------------------------------------------------------------------

## A ball of spores flies from his hand, and the ground shimmers as wide as the caps will reach.
func caps_thrown(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[0]
	var sec: float = seconds(c.delay)
	s.ring = mark(Mark.POOL, at, c.radius * PX, TEAL * 0.8)
	run(s.ring, &"grow", 0.0, 1.0, sec)
	s.sky = mark(Mark.CIRCLE, at, c.radius * PX, TEAL * 0.7)
	s.sky.set_instance_shader_parameter(&"points", 7.0)
	run(s.sky, &"grow", 0.0, 1.0, sec)
	_thrown(c, TEAL * 1.4, 1.2, 1.8, sec)


## What lies in his hand flies to where skill `c` will be, in `sec`, `up` units high: a ball of light, `big` across.
func _thrown(c: ChoiceCasts.Cast, hue: Vector3, big: float, up: float, sec: float) -> void:
	var from: Vector3 = _left_him(c, true, 1.2)
	var n: MeshInstance3D = beam(Beam.GLOW, from, Vector2(big, big), hue)
	var to: Vector3 = over(c.spots[0], 0.1)
	var fly: Callable = func(k: float) -> void: n.position = from.lerp(to, k) + Vector3(0.0, sin(k * PI) * up, 0.0)
	n.create_tween().tween_method(fly, 0.0, 1.0, sec)
	drop(n, sec + 0.02)


## Where what he sends out with `c` leaves him (Sent.leaves); where nobody can say, `up` units over his feet.
func _left_him(c: ChoiceCasts.Cast, thrown: bool, up: float) -> Vector3:
	var from: Vector3 = Sent.leaves(c.owner_id, thrown) if in_dots() else Vector3.INF
	return over(c.from, up) if from == Vector3.INF else over(Vector2(from.x, from.y), from.z * PX)


## The caps are up at once, breathe out their poison and are gone: nothing of it stays on the ground.
func caps_up(c: ChoiceCasts.Cast, s: Show) -> void:
	var at: Vector2 = c.spots[0]
	var wide: float = c.radius * PX
	_shake(at, SHAKE_MIDDLE)
	lands(shock(at, wide * 1.08, TEAL * 1.5, 0.5, true), LANDS_WIDE)
	for i: int in CAPS.size():
		var k: float = CAPS[i].z
		var n: MeshInstance3D = solid(cap_mesh(), over(beside(at, Vector2(CAPS[i].x, CAPS[i].y / Ground3D.A) * wide * 0.9), -0.05), 0.02)
		n.rotation.y = rng.randf() * TAU
		look(n, 0.8, TEAL * 0.35)
		var t: Tween = n.create_tween()
		t.tween_interval(0.03 * (CAPS.size() - 1 - i))
		t.tween_property(n, ^"scale", Vector3(0.75, 1.35, 0.75) * k, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(n, ^"scale", Vector3(1.25, 0.72, 1.25) * k, 0.12).set_trans(Tween.TRANS_SINE)
		t.tween_property(n, ^"scale", Vector3.ONE * k, 0.18).set_trans(Tween.TRANS_SINE)
		melt(n, 0.4, 0.75 + rng.randf() * 0.2)
	for hue: Color in SPORES:
		bits(over(at, 1.2), 35, hue, 1.4, {"box": Vector3(wide * 0.6, 0.3, wide * 0.6), "g": 0.3, "slow": 0.4, "fast": 2.6, "spread": 80.0, "damp": 1.2, "vary": 0.0})
	dust(over(at, 0.1), 16, Vector3(wide * 0.6, 0.05, wide * 0.6))
	s.glow = lamp(over(at, 2.0), Color(0.5, 0.95, 1.0), 6.0, 7.0)
	ease_to(s.glow, ^"bright", 0.0, 1.1)
	drop(s.glow, 1.15)
	for n: MeshInstance3D in [s.ring, s.sky] as Array[MeshInstance3D]:
		run(n, &"there", 1.0, 0.0, 0.6)
		drop(n, 0.65)
