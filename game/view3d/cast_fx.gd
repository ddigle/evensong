class_name CastFx
extends Node3D
## What the pictures of the choice skills are made of (Casts3D; from the show the human chose them by, docs/loop-look.md R108): light on the
## ground and upright, solids of coloured px, specks. View only, no part of the rules.

const PX: float = Ground3D.PX
const BEAM: String = "res://view3d/casts/beam.gdshader"
const MARK: String = "res://view3d/casts/mark.gdshader"
const GHOST: String = "res://view3d/casts/ghost.gdshader"
const SOLID: String = "res://view3d/casts/solid.gdshader"
const GOLD: Vector3 = Vector3(1.7, 1.15, 0.42)
## share_light: as much of the smaller reach of two lights as they may be apart and still count as in one place. PROVISIONAL.
const NEAR: float = 0.4
## crowded: how near each other (px) two players' skills are in one place, what is left among them of the specks' light (they glow over 1) and of the
## lamps', and how fast (sec) all of it comes and goes. PROVISIONAL (by eye).
const CROWD_PX: float = 240.0
const CROWD_BITS: float = 0.42
const CROWD_LAMPS: float = 0.4
const CROWD_SEC: float = 0.25
## In a picture of whole dots (MapCam.dotted) one player's are held down as a crowd's are, and nothing solid shines brighter than this (what shines most of it is then
## as bright as white): the glow there spreads twice as wide over a body, and the wide dungeons' is added to the picture, where these were made for one that is not.
## The bulwark's end was white over 56% of the picture's middle, 10 to 12% by day in the old one. PROVISIONAL (by eye, tools/desk-check/skills_ma/light.gd).
const DOTS_CROWD: float = 1.0
const DOTS_SHINE: float = 0.6
## The settings' 번쩍임 줄이기 (GameSettings.less_flash), for eyes that bear no flashes: held down in any look, and this much of what is left then. The rings that say
## where it falls, the marks on whoever it hits and the numbers are as ever. PROVISIONAL (by eye).
const LESS: float = 0.5
const LOW: float = 0.7  # ceiling.gdshaderinc's
## What a picture of whole dots holds down is let go for the three ticks it lands in (lands), where no white star says that it struck: a burst is white so far out
## (of its reach), and what comes up out of the ground takes all of the light about it, and cools in so long (sec). PROVISIONAL (by eye, tools/desk-check/skills_ma/light.gd).
const LANDS_SEC: float = 0.05
const LANDS_WIDE: float = 0.4
const ROCK_COOLS: float = 0.2
## There a pillar of light, a wall to look at, lets so much through once it has landed: it stood before those it struck for a third of a second. PROVISIONAL (by eye).
const PILLAR_CLEAR: float = 0.5

## PROVISIONAL (○, by eye): what strikes is sharp, and what heals lets pluses rise. The blows of key 3 and the thief's: their rings break into shards, with
## no flower and no light that floats (1, 2 and R keep their strips: they were read right as they are). All that heals: while it does, green pluses rise
## out of its place, and nothing else has a plus or that green.
const PLUS: PackedStringArray = ["..kkk..", "..kgk..", "kkkgkkk", "kgggggk", "kkkgkkk", "..kgk..", "..kkk.."]
const PLUS_HUES: Dictionary = {"g": Color(0.74, 1.0, 0.5), "k": Color(0.1, 0.24, 0.1)}
## PROVISIONAL (by eye): how many of them there are at once in a place one unit in radius, and at the most; how long one rises (s).
const PLUSES: float = 4.0
const PLUSES_MOST: int = 16
const PLUS_RISES: float = 1.4
const PLUS_ENDS: float = 0.2  # so long before a blow in the same place the last is gone: a plus among shards says both
## Where the picture is of whole dots, lit bits under so many px are flakes (ThiefScenes' husk), of so many and more dust, between them stones (_cube).
const FLAKY: float = 1.5
const DUSTY: float = 3.0
## --test-cast-look: the pictures as they were, the rule with the forest's old green, the rule.
enum Look { OLD, GREEN, RULE }

enum Mark { CIRCLE, SHOCK, CRACKS, POOL, WHEEL, AIM }
enum Beam { PILLAR, SHAFTS, STREAK, SLASH, GLOW, STAR }

## A light in the air. `bright` is its own strength, what is set and eased; it shines with its share of that (share_light).
class Glow:
	extends OmniLight3D
	var bright: float = 0.0:
		set(v):
			bright = v
			light_energy = v * share
	var share: float = 1.0

## One cast's picture.
class Show:
	extends RefCounted
	## Everything of it hangs on this, and goes with it.
	var root: Node3D = Node3D.new()
	var of: ChoiceCasts.Cast
	var done: int = 0
	var sown: bool = false
	var blade: MeshInstance3D
	var ring: MeshInstance3D
	var sky: MeshInstance3D
	var glow: Glow
	var rocks: Array[MeshInstance3D] = []
	var runs: Array[Tween] = []  # spirit_herd: each of the herd's
	var yoke: Node3D
	var mending: GPUParticles3D
	## What has struck it and was shown.
	var seen: int = 0
	## night_forest: whom its roots went round (instance ids).
	var bound: Dictionary[int, bool] = {}

var ground: Ground3D
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## What everything made now hangs on: one node a cast, gone with it (null: this).
var home: Node3D
var _glows: Array[Glow] = []  # those that are lit
## 0: one player's skills at the most, and they shine as they were made; 1: three players' in one place or more, all under a lower ceiling
## (ceiling.gdshaderinc). `lit`: 1 with anybody's at all (DeepWarn: the warnings hide the light they lie on).
var crowd: float = 0.0
var many: float = 0.0  # the same, but for what a picture of whole dots holds down anyway (DOTS_CROWD)
var lit: float = 0.0
## Whether what is made now is made for a picture of whole dots; `for_dots`: false shows it as it was there (tools/desk-check).
static var for_dots: bool = true
static var less: bool = false
static var _mats: Dictionary[String, Material] = {}
## One of each, however many are drawn: the flat sheets the light is on, the specks' cubes and ways of flying.
static var _sheets: Dictionary[String, Mesh] = {}
static var _flights: Dictionary[String, ParticleProcessMaterial] = {}
static var _fades: CurveTexture


static func in_dots() -> bool:
	return for_dots and MapCam.now.dotted


## What the settings leave of a flash.
static func leaves() -> float:
	return LESS if less else 1.0


func put(n: Node3D) -> void:
	var on: Node3D = home if is_instance_valid(home) else self
	on.add_child(n)


## Tween of property `path` of `of` to `to`; ease out unless `how`.
func ease_to(of: Object, path: NodePath, to: Variant, sec: float, how: Tween.TransitionType = Tween.TRANS_CUBIC, way: Tween.EaseType = Tween.EASE_OUT) -> Tween:
	var its: Node = of as Node
	var t: Tween = its.create_tween() if its != null else create_tween()  # it ends with what it changes
	t.tween_property(of, path, to, sec).set_trans(how).set_ease(way)
	return t


## Instance uniform `key` of `n` from `a` to `b`.
func run(n: GeometryInstance3D, key: StringName, a: float, b: float, sec: float, after: float = 0.0, way: Tween.EaseType = Tween.EASE_OUT) -> Tween:
	n.set_instance_shader_parameter(key, a)
	var t: Tween = n.create_tween()  # it ends with what it changes
	if after > 0.0:
		t.tween_interval(after)
	t.tween_method(func(v: float) -> void: n.set_instance_shader_parameter(key, v), a, b, sec).set_trans(Tween.TRANS_CUBIC).set_ease(way)
	return t


func drop(n: Node, sec: float) -> void:
	var t: Tween = n.create_tween()
	t.tween_interval(sec)
	t.tween_callback(n.queue_free)


func shader(path: String) -> ShaderMaterial:
	if not _mats.has(path):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load(path) as Shader
		_mats[path] = m
	return _mats[path] as ShaderMaterial


## A light in the air. The cheap picture (the Surface's) has none: what glows glows by itself.
func lamp(at: Vector3, hue: Color, energy: float, reach: float, sec: float = 0.0, shadow: bool = false) -> Glow:
	var l: Glow = Glow.new()
	l.light_color = hue
	l.bright = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.shadow_enabled = shadow
	l.visible = not View3D.cheap()
	l.position = at
	put(l)
	l.add_to_group(View3D.DEEDS)
	_glows.append(l)
	l.tree_exiting.connect(_glows.erase.bind(l))
	if sec > 0.0:
		ease_to(l, ^"bright", 0.0, sec, Tween.TRANS_QUAD, Tween.EASE_IN)
		drop(l, sec)
	return l


## Of the lights that hang near each other all together are as bright as the brightest: one alone is as it was, and five players' skills in one place light
## its ground and those on it no more than one of them. The farther apart, the less it counts, so that nothing flickers for what goes on across the room.
func share_light() -> void:
	for l: Glow in _glows:
		var sum: float = 0.0
		var most: float = 0.0
		for o: Glow in _glows:
			var reach: float = minf(l.omni_range, o.omni_range)
			var its: float = o.bright * smoothstep(reach, reach * NEAR, l.position.distance_to(o.position))
			sum += its
			most = maxf(most, its)
		l.share = (most / sum if sum > 0.0 else 1.0) * lerpf(1.0, CROWD_LAMPS, crowd) * leaves()
	for l: Glow in _glows:
		l.bright = l.bright


## Light on the ground round world px `at`.
## `sheets`: the shaders that know of it; `list`: the skills that go on.
func crowded(list: Array[ChoiceCasts.Cast], sheets: Array[String], delta: float) -> void:
	var most: int = 0
	for c: ChoiceCasts.Cast in list:
		var who: Dictionary[int, bool] = {}
		for o: ChoiceCasts.Cast in list:
			if o.from.distance_to(c.from) <= CROWD_PX:
				who[o.owner_id] = true
		most = maxi(most, who.size())
	many = move_toward(many, clampf((most - 1) / 2.0, 0.0, 1.0), delta / CROWD_SEC)
	crowd = maxf(many, 1.0 if less else DOTS_CROWD if in_dots() else 0.0)
	lit = move_toward(lit, minf(most, 1.0), delta / CROWD_SEC)
	for path: String in sheets:
		shader(path).set_shader_parameter(&"crowd", crowd)
		shader(path).set_shader_parameter(&"low", LOW * leaves())
	var left: float = lerpf(1.0, CROWD_BITS, crowd) * leaves()
	_bit_mat(false).albedo_color = Color(left, left, left)
	if MapCam.now.dotted:
		View3D.bit_look(View3D.Bit.EMBER).set_shader_parameter(&"much", left)  # nothing else throws these (_cube)
		View3D.bit_look(View3D.Bit.PLUS).set_shader_parameter(&"much", lerpf(1.0, CROWD_BITS, many))  # no glow to hold down: it is to be read


func mark(kind: Mark, at: Vector2, reach: float, hue: Vector3) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = _sheet("ground")
	n.scale = Vector3(1.0, 1.0, 1.0 / Ground3D.A) * reach * 2.1  # round in the flat map's px, as the rules' circle is
	n.material_override = shader(MARK)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = ground.at(at) + Vector3(0.0, 0.04, 0.0)
	n.set_instance_shader_parameter(&"kind", kind)
	n.set_instance_shader_parameter(&"reach", reach)
	n.set_instance_shader_parameter(&"hue", hue)
	put(n)
	n.set_instance_shader_parameter(&"mid", n.global_position)
	return n


static func plain() -> Look:
	var asked: int = CliOptions.current().test_cast_look
	return asked as Look if asked >= 0 else Look.RULE


## `n` as bright as it lands, then as all the others in `cools` (sec). Less of it among several players' skills, and none with 번쩍임 줄이기.
func lands(n: GeometryInstance3D, much: float = 1.0, cools: float = LANDS_SEC) -> void:
	if in_dots() and not less:
		run(n, &"hot", much * (1.0 - many), 0.0, cools, LANDS_SEC)


## A ring that runs out from `at`: a blow's, in shards. `whole`: nothing is struck by it.
func shock(at: Vector2, reach: float, hue: Vector3, sec: float = 0.55, whole: bool = false) -> MeshInstance3D:
	var n: MeshInstance3D = mark(Mark.SHOCK, at, reach, hue)
	n.set_instance_shader_parameter(&"points", 0.0 if whole or plain() == Look.OLD else maxf(2.0 * roundf(PI * reach), 8.0))
	run(n, &"grow", 0.05, 1.0, sec)
	run(n, &"there", 1.0, 0.0, sec * 0.6, sec * 0.4)
	drop(n, sec + 0.05)
	return n


## The ground splits as wide as a blow.
func cracked(at: Vector2, reach: float, hue: Vector3, stays: float) -> void:
	var n: MeshInstance3D = mark(Mark.CRACKS, at, reach, hue)
	run(n, &"grow", 0.2, 1.0, 0.2)
	run(n, &"there", 1.0, 0.0, 0.4, stays)
	drop(n, stays + 0.45)


## Pluses rise out of the ground round `at` till they are told to stop (still).
func mend(at: Vector2, reach: float) -> GPUParticles3D:
	var green: Color = PLUS_HUES["g"] if MapCam.now.dotted else Color.WHITE  # the voxels have it of themselves
	return bits(over(at, 0.2), clampi(roundi(PLUSES * reach), 2, PLUSES_MOST), Color(green.r * 1.3, green.g * 1.3, green.b * 1.3), PLUS_RISES, {"stay": true, "burst": 0.0, "g": 0.0, "slow": 0.6,
		"fast": 1.1, "spread": 4.0, "box": Vector3(reach * 0.62, 0.05, reach * 0.62 / Ground3D.A), "vary": 0.0, "plus": true})


## One unit across: "ground" lies, "foot" stands on its place, "middle" stands round it, "ball" is a unit in radius.
static func _sheet(which: String) -> Mesh:
	if not _sheets.has(which):
		if which == "ground":
			var flat: PlaneMesh = PlaneMesh.new()
			flat.size = Vector2.ONE
			_sheets[which] = flat
		elif which == "ball":
			var ball: SphereMesh = SphereMesh.new()
			ball.radius = 1.0
			ball.height = 2.0
			_sheets[which] = ball
		else:
			var q: QuadMesh = QuadMesh.new()
			q.size = Vector2.ONE
			q.center_offset = Vector3(0.0, 0.5 if which == "foot" else 0.0, 0.0)
			_sheets[which] = q
	return _sheets[which]


## Upright light with its foot at `foot`.
func beam(kind: Beam, foot: Vector3, size: Vector2, hue: Vector3) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = _sheet("middle" if kind in [Beam.SLASH, Beam.GLOW, Beam.STAR] else "foot")
	n.scale = Vector3(size.x, size.y, 1.0)
	n.material_override = shader(BEAM)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = foot
	n.rotation.y = MapCam.now.yaw
	n.set_instance_shader_parameter(&"kind", kind)
	n.set_instance_shader_parameter(&"size", size)
	n.set_instance_shader_parameter(&"hue", hue)
	put(n)
	return n


## A star of four points in whole dots, square to the look, its middle at `at`.
func star(at: Vector3, wide: float, hue: Vector3) -> MeshInstance3D:
	var n: MeshInstance3D = beam(Beam.STAR, at, Vector2(wide, wide), hue)
	n.rotation.x = -MapCam.now.angle
	return n


func pillar(foot: Vector3, wide: float, high: float, hue: Vector3, sec: float) -> void:
	var n: MeshInstance3D = beam(Beam.PILLAR, foot, Vector2(wide, high), hue)
	run(n, &"grow", 0.0, 1.0, sec * 0.15)
	run(n, &"there", 1.0, 0.0, sec * 0.8, sec * 0.2, Tween.EASE_IN)
	if in_dots():
		run(n, &"clear", PILLAR_CLEAR if less else 0.0, PILLAR_CLEAR, LANDS_SEC, LANDS_SEC)
	drop(n, sec + 0.05)


## `n` bits flying from `at`: hue over 1 glows. `o`: up (speed up), out (sideways), box (Vector3), g (gravity), size (px), solid (lit stone),
## ring (units: they start on a circle so wide, not in the box).
func bits(at: Vector3, n: int, hue: Color, life: float, o: Dictionary = {}) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = maxi(n / 2, 1) if View3D.cheap() else n
	p.lifetime = life
	p.one_shot = not o.has("stay")
	p.explosiveness = _num(o, "burst", 0.95)
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-14, -4, -14), Vector3(28, 24, 28))
	var way: Vector3 = o.get("dir", Vector3.UP)
	p.rotation.y = MapCam.now.yaw  # a flat box lies across the look; `dir` is the view's own
	way = way.rotated(Vector3.UP, -MapCam.now.yaw).snappedf(0.25)  # so that there are not endlessly many
	p.process_material = _flight(hue, way, o)
	p.draw_pass_1 = _plus() if o.has("plus") else _cube(_num(o, "size", 1.6), o.has("solid"))
	p.position = at
	put(p)
	if p.one_shot:
		p.finished.connect(p.queue_free)
		p.restart()
	return p


## How specks of `hue` and `o` fly toward `way`: made once for all that fly so.
static func _flight(hue: Color, way: Vector3, o: Dictionary) -> ParticleProcessMaterial:
	var rest: Dictionary = o.duplicate()
	rest.erase("dir")  # `way`, rounded
	var key: String = "%s %s %s" % [hue, way, rest]
	if _flights.has(key):
		return _flights[key]
	if _fades == null:
		var c: Curve = Curve.new()
		c.add_point(Vector2(0.0, 1.0))
		c.add_point(Vector2(0.6, 0.9))
		c.add_point(Vector2(1.0, 0.0))
		_fades = CurveTexture.new()
		_fades.curve = c
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	var box: Vector3 = o.get("box", Vector3(0.2, 0.2, 0.2))
	m.emission_box_extents = box
	if o.has("ring"):
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		m.emission_ring_axis = Vector3.UP
		m.emission_ring_height = box.y
		m.emission_ring_radius = _num(o, "ring", 1.0)
		m.emission_ring_inner_radius = _num(o, "ring", 1.0) * 0.8
	m.direction = way
	m.spread = _num(o, "spread", 60.0)
	m.initial_velocity_min = _num(o, "slow", 1.0)
	m.initial_velocity_max = _num(o, "fast", 6.0)
	var wind: Vector3 = o.get("wind", Vector3.ZERO)
	m.gravity = Vector3(0.0, _num(o, "g", -9.0), 0.0) + wind
	m.damping_min = _num(o, "damp", 0.0)
	m.damping_max = _num(o, "damp", 0.0)
	m.radial_accel_min = _num(o, "radial", 0.0)
	m.radial_accel_max = _num(o, "radial", 0.0)
	m.scale_min = 0.9 if o.has("plus") else 0.6  # a small one is no plus any more
	m.scale_max = 1.3 if o.has("plus") else 1.5
	m.scale_curve = _fades
	m.color = hue
	m.hue_variation_min = -_num(o, "vary", 0.02)
	m.hue_variation_max = _num(o, "vary", 0.02)
	_flights[key] = m
	return m


static func _cube(px: float, lit: bool) -> Mesh:
	if MapCam.now.dotted:
		return Debris3D._fine(View3D.Bit.EMBER if not lit else View3D.Bit.ASH if px < FLAKY else View3D.Bit.CHIP if px < DUSTY else View3D.Bit.DUST)
	var key: String = "cube %.1f %s" % [px, lit]
	if not _sheets.has(key):
		var b: BoxMesh = BoxMesh.new()
		b.size = Vector3.ONE * px * PX
		b.material = _bit_mat(lit)
		_sheets[key] = b
	return _sheets[key]


static func _plus() -> Mesh:
	if MapCam.now.dotted:
		return Debris3D._fine(View3D.Bit.PLUS)
	if not _sheets.has("plus"):
		var m: ArrayMesh = voxels(PLUS, PLUS_HUES, 1.0)
		m.surface_set_material(0, _bit_mat(false))
		_sheets["plus"] = m
	return _sheets["plus"]


static func _bit_mat(lit: bool) -> StandardMaterial3D:
	var id: String = "bits_lit" if lit else "bits"
	if not _mats.has(id):
		var s: StandardMaterial3D = StandardMaterial3D.new()
		s.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
		s.vertex_color_use_as_albedo = true
		s.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_mats[id] = s
	return _mats[id] as StandardMaterial3D


static func _num(o: Dictionary, key: String, other: float) -> float:
	var v: float = o.get(key, other)
	return v


func dust(at: Vector3, n: int, box: Vector3, hue: Color = Color(0.5, 0.42, 0.33)) -> void:
	bits(at, n, hue, 0.9, {"box": box, "size": 3.4, "g": 0.6, "slow": 0.6, "fast": 2.6, "spread": 85.0, "damp": 2.0, "solid": true})


func solid(m: Mesh, at: Vector3, big: float = 1.0) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = m
	n.material_override = shader(SOLID)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at
	n.scale = Vector3.ONE * big
	put(n)
	return n


func look(n: GeometryInstance3D, glow: float, rim: Vector3 = Vector3.ZERO, tint: Vector3 = Vector3.ONE) -> void:
	n.set_instance_shader_parameter(&"glow", minf(glow, DOTS_SHINE * leaves()) if in_dots() or less else glow)
	n.set_instance_shader_parameter(&"rim", rim)
	n.set_instance_shader_parameter(&"tint", tint)


## `n` falls apart into light and is gone.
func melt(n: GeometryInstance3D, sec: float, after: float = 0.0) -> void:
	run(n, &"gone", 0.0, 1.0, sec, after, Tween.EASE_IN)
	drop(n, sec + after + 0.05)


## Less of it for one who stands far off (Feel's rule).
static func _shake(at: Vector2, much: float) -> void:
	var v: View3D = View3D.live
	if v == null or v.main.player == null:
		return
	var off: float = v.main.player.position.distance_to(at)
	PlayerCamera.add_trauma(much * clampf(1.0 - off / Config.SHAKE_NEAR_PX, 0.0, 1.0))


class Maker:
	var pos: PackedVector3Array = []
	var nrm: PackedVector3Array = []
	var col: PackedColorArray = []
	var uv2: PackedVector2Array = []

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, hue: Color, hue2: Color = Color(-1, 0, 0), along: float = 0.0) -> void:
		var low: Color = hue2 if hue2.r >= 0.0 else hue
		tri(a, b, c, hue, hue, low, along)
		tri(a, c, d, hue, low, low, along)

	func tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, along: float = 0.0) -> void:
		var n: Vector3 = (c - a).cross(b - a).normalized()
		for v: Vector3 in [a, b, c] as Array[Vector3]:
			pos.append(v)
			nrm.append(n)
			uv2.append(Vector2(along, 0.0))
		for h: Color in [ca, cb, cc] as Array[Color]:
			col.append(Color(h.srgb_to_linear(), h.a / 2.0))  # a mesh keeps 0 to 1 only: the shader doubles it

	## Round, not faceted: corners in one place share the way they face.
	func smooth() -> void:
		var sum: Dictionary[Vector3, Vector3] = {}
		for i: int in pos.size():
			var k: Vector3 = pos[i].snappedf(0.001)
			sum[k] = sum.get(k, Vector3.ZERO) + nrm[i]
		for i: int in pos.size():
			nrm[i] = sum[pos[i].snappedf(0.001)].normalized()

	func done() -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m


## A picture of letters as px that are cubes: its foot in the middle of the lowest row. `pal`: letter -> colour (its alpha: how much it glows).
static func voxels(rows: PackedStringArray, pal: Dictionary, deep: float = 2.0, half: bool = false) -> ArrayMesh:
	var full: PackedStringArray = []
	for r: String in rows:  # `half`: the left half with the middle column last
		full.append(r + r.substr(0, r.length() - 1).reverse() if half else r)
	var one: float = PX
	if MapCam.now.dotted:
		full = _finer(_finer(full))
		one /= 4.0
	var w: int = full[0].length()
	var h: int = full.size()
	var m: Maker = Maker.new()
	var at: Callable = func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < w and y < h and pal.has(full[y][x])
	var z: float = deep / 2.0 * PX
	var lap: float = one * 0.02 if MapCam.now.dotted else 0.0  # plates of unlike sizes meet without a gap between them
	for r: Rect2i in _plates(full, pal, MapCam.now.dotted):
		var hue: Color = pal[full[r.position.y][r.position.x]]
		var dark: Color = Color(hue.darkened(0.25), hue.a)
		var l: float = (r.position.x - w / 2.0) * one
		var r2: float = l + r.size.x * one
		var t: float = (h - r.position.y) * one
		var b: float = t - r.size.y * one
		m.quad(Vector3(l, t, z), Vector3(r2 + lap, t, z), Vector3(r2 + lap, b - lap, z), Vector3(l, b - lap, z), hue)
		m.quad(Vector3(r2 + lap, t, -z), Vector3(l, t, -z), Vector3(l, b - lap, -z), Vector3(r2 + lap, b - lap, -z), hue)
		for run: Vector2i in _bare(r.position.x, r.size.x, func(x: int) -> bool: return at.call(x, r.position.y - 1)):
			var from: float = (run.x - w / 2.0) * one
			var to: float = from + run.y * one
			m.quad(Vector3(from, t, -z), Vector3(to, t, -z), Vector3(to, t, z), Vector3(from, t, z), Color(hue.lightened(0.2), hue.a))
		for run: Vector2i in _bare(r.position.x, r.size.x, func(x: int) -> bool: return at.call(x, r.end.y)):
			var from: float = (run.x - w / 2.0) * one
			var to: float = from + run.y * one
			m.quad(Vector3(from, b, z), Vector3(to, b, z), Vector3(to, b, -z), Vector3(from, b, -z), dark)
		for run: Vector2i in _bare(r.position.y, r.size.y, func(y: int) -> bool: return at.call(r.position.x - 1, y)):
			var from: float = (h - run.x) * one
			var to: float = from - run.y * one
			m.quad(Vector3(l, from, -z), Vector3(l, from, z), Vector3(l, to, z), Vector3(l, to, -z), dark)
		for run: Vector2i in _bare(r.position.y, r.size.y, func(y: int) -> bool: return at.call(r.end.x, y)):
			var from: float = (h - run.x) * one
			var to: float = from - run.y * one
			m.quad(Vector3(r2, from, z), Vector3(r2, from, -z), Vector3(r2, to, -z), Vector3(r2, to, z), dark)
	return m.done()


## The letters of `rows` that `pal` has as rectangles of one letter each, or one by one: fine ones by themselves were thirty thousand corners a shield.
static func _plates(rows: PackedStringArray, pal: Dictionary, wide: bool) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var taken: PackedByteArray = []
	var w: int = rows[0].length()
	taken.resize(w * rows.size())
	for y: int in rows.size():
		for x: int in w:
			var c: String = rows[y][x]
			if taken[y * w + x] != 0 or not pal.has(c):
				continue
			var n: int = 1
			while wide and x + n < w and rows[y][x + n] == c and taken[y * w + x + n] == 0:
				n += 1
			var row: String = rows[y].substr(x, n)
			var k: int = 1
			while wide and y + k < rows.size() and rows[y + k].substr(x, n) == row:
				k += 1
			for j: int in k:
				for i: int in n:
					taken[(y + j) * w + x + i] = 1
			out.append(Rect2i(x, y, n, k))
	return out


## Of the `n` from `from` on, the stretches (where, how many) that have none beside them.
static func _bare(from: int, n: int, beside: Callable) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in range(from, from + n):
		if beside.call(i):
			continue
		if not out.is_empty() and out[-1].x + out[-1].y == i:
			out[-1].y += 1
		else:
			out.append(Vector2i(i, 1))
	return out


## `rows` with four letters for each, its steps cut into finer ones: finer.gdshaderinc's rule.
static func _finer(rows: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	var w: int = rows[0].length()
	for y: int in rows.size():
		var up: String = ""
		var low: String = ""
		for x: int in w:
			var c: String = rows[y][x]
			var n: String = rows[y - 1][x] if y > 0 else "."
			var s: String = rows[y + 1][x] if y + 1 < rows.size() else "."
			var a: String = rows[y][x - 1] if x > 0 else "."
			var e: String = rows[y][x + 1] if x + 1 < w else "."
			up += (n if n == a and n != e and a != s else c) + (n if n == e and n != a and e != s else c)
			low += (s if s == a and s != e and a != n else c) + (s if s == e and s != a and e != n else c)
		out.append(up)
		out.append(low)
	return out


## What each look has a mesh of its own of is kept under (voxels).
static func by_look(key: String) -> String:
	return key + " fine" if MapCam.now.dotted else key


## A turned solid: `profile` rows of (radius, height) from the foot up (units), a colour for each row. `soft`: lit round, no facets.
static func turned(profile: PackedVector2Array, hues: PackedColorArray, sides: int, wild: float = 0.0, seed_: int = 1, soft: bool = false) -> ArrayMesh:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = seed_
	var rings: Array[PackedVector3Array] = []
	for i: int in profile.size():
		var ring: PackedVector3Array = []
		for s: int in sides:
			var a: float = TAU * s / sides
			var k: float = profile[i].x * (1.0 + r.randf_range(-wild, wild))
			ring.append(Vector3(cos(a) * k, profile[i].y * (1.0 + r.randf_range(-wild, wild) * 0.3), sin(a) * k))
		rings.append(ring)
	var m: Maker = Maker.new()
	for i: int in range(1, rings.size()):
		for s: int in sides:
			var e: int = (s + 1) % sides
			m.quad(rings[i][e], rings[i][s], rings[i - 1][s], rings[i - 1][e], hues[i], hues[i - 1])
	if soft:
		m.smooth()
	return m.done()


## A tooth of rock, `high` units, that leans.
static func spire(high: float, wide: float, low: Color, top: Color, seed_: int) -> ArrayMesh:
	var p: PackedVector2Array = [Vector2(wide, 0.0), Vector2(wide * 0.82, high * 0.3), Vector2(wide * 0.55, high * 0.62), Vector2(wide * 0.24, high * 0.88), Vector2(0.01, high)]
	return turned(p, [low, low.lerp(top, 0.35), low.lerp(top, 0.7), top, top.lightened(0.15)], 6, 0.2, seed_)


## A vine through `pts`; the solid shader's `grown` runs along it.
static func vine(pts: PackedVector3Array, thick: float, low: Color, tip: Color) -> ArrayMesh:
	var m: Maker = Maker.new()
	var n: int = pts.size()
	for i: int in n - 1:
		var k: float = float(i) / n
		var way: Vector3 = (pts[i + 1] - pts[i]).normalized()
		var side: Vector3 = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		var up: Vector3 = side.cross(way)
		var a: float = thick * (1.0 - k * 0.8)
		var b: float = thick * (1.0 - (k + 1.0 / n) * 0.8)
		for s: int in 5:
			var u: Vector3 = side * cos(TAU * s / 5.0) + up * sin(TAU * s / 5.0)
			var v: Vector3 = side * cos(TAU * (s + 1) / 5.0) + up * sin(TAU * (s + 1) / 5.0)
			m.quad(pts[i + 1] + v * b, pts[i + 1] + u * b, pts[i] + u * a, pts[i] + v * a, low.lerp(tip, k), Color(-1, 0, 0), k)
	return m.done()


## No more of them; what flies ends its way, all of it within `sec` (0: in its own time).
func still(p: GPUParticles3D, sec: float = 0.0) -> void:
	p.emitting = false
	if sec > 0.0:
		p.speed_scale = p.lifetime / sec
	drop(p, sec if sec > 0.0 else p.lifetime + 0.1)


## Where the 3D view has world px `at`, `up` units over the ground.
func over(at: Vector2, up: float = 0.0) -> Vector3:
	return ground.at(at) + Vector3(0.0, up, 0.0)


## World px that lie `off` units (x, z) from world px `from`.
static func beside(from: Vector2, off: Vector2) -> Vector2:
	return from + Vector2(off.x, off.y * Ground3D.A) / PX
