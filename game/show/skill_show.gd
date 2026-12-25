class_name SkillShow
extends Fx
## Skill show (branch feat/skill-show, not for main): two pictured skills a class, each as a function that plays it once.

const SKILLS: PackedStringArray = ["judgement", "bulwark", "star_rain", "spirit_herd", "evening_bell", "rose_window", "dawn_wings", "upheaval", "bright_vein",
	"night_forest", "moon_caps"]
const CLASS_OF: Dictionary[String, String] = {"judgement": "paladin", "bulwark": "paladin", "star_rain": "archer", "spirit_herd": "archer",
	"evening_bell": "cleric", "rose_window": "cleric", "dawn_wings": "cleric", "upheaval": "miner", "bright_vein": "miner", "night_forest": "herbalist", "moon_caps": "herbalist"}

const SWORD: PackedStringArray = [
	"...ggg", "..ggGG", "...ggg", "....kk", "....kk", "....kK", "....kk", "....kk", "g...gg", "ggggGG", ".gggGG", "..gggR", "...bbw", "...bww", "...bww",
	"...bww", "...bbw", "...bww", "...bww", "...bww", "...bbw", "...bww", "...bww", "...bww", "...bbw", "...bww", "...bww", "...bww", "...bbw", "...bww",
	"...bww", "....bw", "....bw", ".....w", ".....w"]
const SWORD_HUES: Dictionary = {"g": Color(0.86, 0.6, 0.2, 0.5), "G": Color(1.0, 0.82, 0.4, 0.8), "k": Color(0.42, 0.26, 0.16, 0.0), "K": Color(0.55, 0.36, 0.2, 0.0),
	"R": Color(1.0, 0.95, 0.8, 1.6), "b": Color(0.72, 0.76, 0.84, 0.5), "w": Color(1.0, 0.97, 0.88, 1.2)}
const SHIELD: PackedStringArray = [
	".....gg", "..gggGG", "gggbbbG", "gbbbbbG", "gbbbbbG", "gbbbbGw", "gbbbGGw", "gbbGwww", "gbbbGGw", "gbbbbGw", "gbbbbbG", "ggbbbbG", ".gbbbbG", ".ggbbbG",
	"..ggbbG", "...ggbG", "....ggG", "......g"]
const SHIELD_HUES: Dictionary = {"g": Color(0.8, 0.56, 0.2, 0.5), "G": Color(1.0, 0.84, 0.44, 1.0), "b": Color(0.3, 0.42, 0.66, 0.25), "w": Color(1.0, 0.96, 0.82, 1.6)}
const ARROW: PackedStringArray = ["w.w", "www", "w.w", ".g.", ".g.", ".g.", ".g.", ".g.", ".g.", ".g.", "www", ".w."]
const ARROW_HUES: Dictionary = {"w": Color(0.86, 1.0, 0.94, 1.4), "g": Color(0.5, 0.8, 0.66, 0.7)}
const FLOWER: PackedStringArray = [".p.p.", "ppypp", ".pyp.", "..s..", ".ss..", "..s.."]

## Where all of the star rain comes from, seen from where it lands.
const STAR_WAY: Vector3 = Vector3(-0.308, 0.941, -0.137)
const SILVER: Vector3 = Vector3(0.62, 1.25, 1.0)
const LEAF: Vector3 = Vector3(0.65, 1.3, 0.45)
const AMBER: Vector3 = Vector3(1.9, 0.85, 0.25)
const TEAL: Vector3 = Vector3(0.25, 1.35, 1.15)

static var _feathers: Dictionary[Vector2i, ArrayMesh] = {}

var from: Vector2  # the player's feet (world px)
var to: Vector2  # the middle of the foes


func play(what: String) -> void:
	ready_all()
	from = main.player.sim_position
	to = beside(from, Vector2(6.6, 0.4))
	match what:
		"judgement": await judgement()
		"bulwark": await bulwark()
		"star_rain": await star_rain()
		"spirit_herd": await spirit_herd()
		"evening_bell": await evening_bell()
		"rose_window": await rose_window()
		"dawn_wings": await dawn_wings()
		"upheaval": await upheaval()
		"bright_vein": await bright_vein()
		"night_forest": await night_forest()
		"moon_caps": await moon_caps()


## Foes in a loose ring round world px `at`, `wide` units out.
func crowd(at: Vector2, n: int, wide: float, turn: float = 0.4) -> void:
	var kinds: Array[StringName] = [HereticSim.KNIFE, HereticSim.CROSSBOW, HereticSim.KNIFE, HereticSim.PRIEST, HereticSim.FLAGELLANT, HereticSim.KNIFE]
	for i: int in n:
		var a: float = TAU * i / n + turn
		foe(beside(at, Vector2(cos(a), sin(a)) * wide * rng.randf_range(0.75, 1.1)), kinds[i % kinds.size()])


# --- paladin -----------------------------------------------------------------------------------------------------------------------------

## 심판의 검: a sword of light as tall as a house falls from the sky and stands in the cracked ground.
func judgement() -> void:
	crowd(to, 6, 2.3)
	ease_to(self, ^"push", Vector3(3.8, 1.9, 0.0), 0.7)
	await wait(0.55)
	held = true
	pose(RigData.Anim.SWORD, to)
	dim_to = 0.32
	var ring: MeshInstance3D = mark(Mark.CIRCLE, to, 3.7, GOLD)
	run(ring, &"grow", 0.0, 1.0, 0.7)
	run(ring, &"turn", 0.0, 1.2, 2.6)
	var sky: MeshInstance3D = beam(Beam.SHAFTS, over(to) + Vector3(0, 0, -1.5), Vector2(8.5, 15.0), GOLD * 0.4)
	run(sky, &"there", 0.0, 1.0, 0.6)
	bits(over(to, 0.1), 60, Color(2.2, 1.6, 0.6), 1.2, {"box": Vector3(3.2, 0.1, 3.0), "g": 2.0, "slow": 0.3, "fast": 1.4, "spread": 10.0, "burst": 0.1})
	var glow: OmniLight3D = lamp(over(to, 5.0), Color(1.0, 0.8, 0.45), 0.0, 13.0)
	ease_to(glow, ^"light_energy", 3.5, 0.6)
	await wait(0.55)
	var blade: MeshInstance3D = solid(voxels(SWORD, SWORD_HUES, 2.0, true), over(to, 2.6), 3.5)
	blade.rotation = Vector3(0.0, 0.5, 0.0)
	look(blade, 1.0, GOLD * 0.7)
	blade.set_instance_shader_parameter(&"grain", 0.08)
	run(blade, &"gone", 1.0, 0.0, 0.35)
	ease_to(blade, ^"position:y", blade.position.y + 0.5, 0.5)
	bits(over(to, 5.0), 60, Color(2.4, 1.7, 0.7), 0.7, {"box": Vector3(1.6, 3.6, 0.6), "g": 0.0, "radial": -8.0, "slow": 0.0, "fast": 0.4, "spread": 180.0, "burst": 0.2})
	await wait(0.6)
	ease_to(blade, ^"position:y", blade.position.y + 1.6, 0.2)
	await wait(0.2)
	ease_to(blade, ^"position:y", over(to, -1.5).y, 0.12, Tween.TRANS_QUAD, Tween.EASE_IN)
	await wait(0.12)
	# it lands
	shake(1.0)
	pulse = 2.6
	glow.light_energy = 16.0
	ease_to(glow, ^"light_energy", 4.0, 0.7)
	ease_to(glow, ^"position:y", over(to, 2.5).y, 0.2)
	strike(to, 72.0)
	shock(to, 6.4, GOLD * 1.5, 0.6)
	shock(to, 3.6, Vector3(1.8, 1.6, 1.2), 0.35)
	pillar(over(to) + Vector3(0, 0, -0.6), 3.4, 15.0, GOLD * 0.9, 0.6)
	run(sky, &"there", 1.0, 0.0, 0.8)
	var cracks: MeshInstance3D = mark(Mark.CRACKS, to, 5.2, GOLD * 1.4)
	run(cracks, &"grow", 0.1, 1.0, 0.3)
	run(ring, &"there", 1.0, 0.0, 0.4)
	drop(ring, 0.5)
	bits(over(to, 0.3), 110, Color(3.0, 2.0, 0.7), 1.1, {"box": Vector3(0.8, 0.2, 0.8), "slow": 2.5, "fast": 9.0, "spread": 72.0})
	bits(over(to, 0.2), 50, Color(0.4, 0.34, 0.26), 0.9, {"box": Vector3(1.0, 0.2, 1.0), "slow": 2.0, "fast": 6.5, "g": -14.0, "size": 2.6, "solid": true})
	dust(over(to, 0.2), 40, Vector3(1.6, 0.1, 1.2))
	zoom = 1.4
	ease_to(self, ^"zoom", 0.0, 0.8)
	await wait(1.0)
	bits(over(to, 2.5), 90, Color(2.4, 1.7, 0.7), 1.6, {"box": Vector3(0.9, 3.4, 0.3), "g": 1.4, "slow": 0.2, "fast": 1.0, "spread": 180.0, "burst": 0.3})
	melt(blade, 0.9)
	run(cracks, &"there", 1.0, 0.0, 1.0, 0.2)
	ease_to(glow, ^"light_energy", 0.0, 1.0)
	held = false
	dim_to = 1.0
	await wait(1.3)


## 빛의 성벽: nine tower shields rise in a ring, take what is shot at them, and are flung outward as one blow.
func bulwark() -> void:
	to = from
	crowd(to, 9, 5.6, 0.2)
	await wait(0.6)
	held = true
	pose(RigData.Anim.MAGIC, beside(from, Vector2(0.0, 3.0)))
	dim_to = 0.45
	var ring: MeshInstance3D = mark(Mark.WHEEL, to, 3.2, GOLD * 0.7)
	run(ring, &"grow", 0.0, 1.0, 0.5)
	run(ring, &"turn", 0.0, 2.0, 4.0)
	var glow: OmniLight3D = lamp(over(to, 2.2), Color(1.0, 0.84, 0.5), 0.0, 9.0, 0.0, true)
	ease_to(glow, ^"light_energy", 3.0, 0.5)
	var hub: Node3D = Node3D.new()
	hub.position = over(to)
	add_child(hub)
	var m: ArrayMesh = voxels(SHIELD, SHIELD_HUES, 2.0, true)
	var shields: Array[MeshInstance3D] = []
	for i: int in 9:
		var a: float = TAU * i / 9.0
		var s: MeshInstance3D = solid(m, Vector3(cos(a) * 2.7, -2.6, sin(a) * 2.7), 1.45)
		s.reparent(hub, false)
		s.rotation.y = PI / 2.0 - a
		look(s, 0.7, GOLD * 0.35)
		s.set_instance_shader_parameter(&"grain", 0.1)
		shields.append(s)
		var t: Tween = create_tween()
		t.tween_interval(i * 0.045)
		t.tween_property(s, ^"position:y", 0.12, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		dust(over(beside(to, Vector2(cos(a), sin(a)) * 2.7), 0.1), 4, Vector3(0.4, 0.05, 0.2))
	shake(0.3)
	await wait(0.6)
	var dome: MeshInstance3D = MeshInstance3D.new()
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 3.15
	ball.height = 6.3
	dome.mesh = ball
	dome.material_override = shader("res://show/dome.gdshader")
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.position = over(to)
	dome.set_instance_shader_parameter(&"hue", GOLD * 0.62)
	add_child(dome)
	run(dome, &"there", 0.0, 1.0, 0.3)
	ease_to(hub, ^"rotation:y", 0.9, 2.2, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	# bolts and fire that break on it
	for i: int in 7:
		var a: float = [0.3, 2.7, 1.3, 5.6, 3.6, 0.9, 2.1][i]
		_bolt(dome, a)
		await wait(0.17)
	await wait(0.3)
	# gathered in, then flung
	for s: MeshInstance3D in shields:
		ease_to(s, ^"position", s.position * Vector3(0.62, 1.0, 0.62) + Vector3(0.0, 0.3, 0.0), 0.3, Tween.TRANS_BACK, Tween.EASE_IN_OUT)
		look(s, 1.8, GOLD)
	ease_to(glow, ^"light_energy", 9.0, 0.3, Tween.TRANS_QUAD, Tween.EASE_IN)
	pose(RigData.Anim.SWORD, beside(from, Vector2(0.0, 3.0)))
	await wait(0.34)
	shake(0.9)
	pulse = 2.2
	strike(to, 150.0)
	shock(to, 8.6, GOLD * 1.5, 0.6)
	shock(to, 5.0, Vector3(1.8, 1.6, 1.2), 0.4)
	run(dome, &"there", 1.0, 0.0, 0.2)
	ease_to(dome, ^"scale", Vector3.ONE * 2.2, 0.25)
	drop(dome, 0.3)
	bits(over(to, 0.6), 160, Color(3.0, 2.0, 0.7), 1.0, {"box": Vector3(1.6, 0.5, 1.6), "slow": 3.0, "fast": 8.0, "spread": 88.0, "radial": 10.0})
	for s: MeshInstance3D in shields:
		var way: Vector3 = (s.position * Vector3(1, 0, 1)).normalized()
		ease_to(s, ^"position", way * 7.0 + Vector3(0.0, 0.5, 0.0), 0.55)
		ease_to(s, ^"rotation:x", -0.7, 0.5)
		melt(s, 0.45, 0.2)
	ease_to(glow, ^"omni_range", 15.0, 0.2)
	ease_to(glow, ^"light_energy", 0.0, 1.2)
	run(ring, &"there", 1.0, 0.0, 0.5)
	await wait(0.6)
	held = false
	dim_to = 1.0
	await wait(1.2)


func _bolt(dome: MeshInstance3D, a: float) -> void:
	var way: Vector3 = Vector3(cos(a), 0.42, sin(a)).normalized()
	var mid: Vector3 = dome.position
	var fire: MeshInstance3D = beam(Beam.GLOW, mid + way * 9.0, Vector2(1.1, 1.1), Vector3(2.0, 0.55, 0.12))
	var trail: GPUParticles3D = bits(Vector3.ZERO, 26, Color(2.4, 0.7, 0.15), 0.35, {"stay": true, "burst": 0.0, "g": 0.0, "slow": 0.0, "fast": 0.6, "box": Vector3(0.05, 0.05, 0.05)})
	trail.reparent(fire, false)
	await ease_to(fire, ^"position", mid + way * 3.2, 0.34, Tween.TRANS_QUAD, Tween.EASE_IN).finished
	fire.queue_free()
	dome.set_instance_shader_parameter(&"hit", Vector4(way.x, way.y, way.z, 1.0))
	var t: Tween = create_tween()
	t.tween_method(func(v: float) -> void:
		if is_instance_valid(dome): dome.set_instance_shader_parameter(&"hit", Vector4(way.x, way.y, way.z, v)), 1.0, 0.0, 0.45)
	bits(mid + way * 3.2, 26, Color(3.0, 1.9, 0.7), 0.5, {"dir": way, "slow": 1.0, "fast": 5.0, "spread": 70.0})
	lamp(mid + way * 3.7, Color(1.0, 0.7, 0.35), 6.0, 5.0, 0.3)
	shake(0.22)


# --- archer ------------------------------------------------------------------------------------------------------------------------------

## 별비: one arrow goes up, the sky answers with a rain of stars, the last of them a comet.
func star_rain() -> void:
	crowd(to, 7, 2.6)
	ease_to(self, ^"push", Vector3(3.8, 1.2, 0.0), 0.7)
	await wait(0.5)
	held = true
	pose(RigData.Anim.BOW, beside(from, Vector2(0.6, -4.0)))
	await wait(0.35)
	dim_to = 0.2
	var up: MeshInstance3D = beam(Beam.STREAK, over(from, 1.4), Vector2(0.5, 5.0), SILVER * 1.6)
	up.rotation.z = PI - 0.12
	ease_to(up, ^"position", over(from, 24.0) + Vector3(2.0, 0.0, 0.0), 0.5, Tween.TRANS_QUAD, Tween.EASE_IN)
	bits(over(from, 1.6), 30, Color(1.0, 2.2, 1.7), 0.7, {"slow": 1.0, "fast": 5.0, "spread": 25.0})
	lamp(over(from, 1.8), Color(0.6, 1.0, 0.85), 5.0, 6.0, 0.5)
	drop(up, 0.6)
	var ring: MeshInstance3D = mark(Mark.CIRCLE, to, 4.4, SILVER * 0.7)
	ring.set_instance_shader_parameter(&"points", 7.0)
	run(ring, &"grow", 0.0, 1.0, 0.8)
	run(ring, &"turn", 0.0, -1.0, 3.5)
	var sky: OmniLight3D = lamp(over(to, 6.0), Color(0.62, 0.9, 1.0), 0.0, 14.0)
	ease_to(sky, ^"light_energy", 2.0, 0.8)
	await wait(0.65)
	for i: int in 84:
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf()) * 4.3
		_star(beside(to, Vector2(cos(a), sin(a)) * r), i % 6 == 0)
		if i == 24 or i == 46 or i == 68:
			strike(to, 74.0, 10)
		if i % 2 == 1:
			await wait(0.034)
	await wait(0.25)
	# the comet: the greatest of them, on the very way of the others, and all it throws up goes on that way
	var end: Vector3 = over(to)
	var tail: MeshInstance3D = beam(Beam.STREAK, end + STAR_WAY * 24.0, Vector2(2.4, 15.0), SILVER * 1.7)
	along(tail, STAR_WAY)
	var core: MeshInstance3D = beam(Beam.STREAK, tail.position, Vector2(0.9, 9.0), Vector3(2.2, 2.6, 2.4))
	along(core, STAR_WAY)
	var head: MeshInstance3D = solid(crystal(2.2, 0.62, Color(0.75, 1.0, 0.92, 1.0), 3), tail.position)
	along(head, STAR_WAY)
	look(head, 2.4, SILVER)
	var near: OmniLight3D = lamp(tail.position, Color(0.6, 1.0, 0.88), 9.0, 9.0)
	for n: Node3D in [tail, core, head, near] as Array[Node3D]:
		ease_to(n, ^"position", end, 0.42, Tween.TRANS_LINEAR)
	await wait(0.24)
	var sparks: GPUParticles3D = bits(end + STAR_WAY * 9.0, 60, Color(1.0, 2.4, 1.9), 0.7, {"box": Vector3(1.4, 4.0, 0.8), "dir": -STAR_WAY, "slow": 2.0, "fast": 8.0, "spread": 12.0, "g": -1.0, "burst": 0.3})
	sparks.speed_scale = 1.4
	await wait(0.18)
	head.queue_free()
	near.queue_free()
	shake(1.0)
	pulse = 3.0
	sky.light_energy = 17.0
	ease_to(sky, ^"light_energy", 0.0, 1.3)
	strike(to, 90.0)
	shock(to, 7.0, SILVER * 1.8, 0.6)
	shock(to, 4.0, Vector3(1.6, 1.9, 1.8), 0.35)
	# its light stays on its way and thins out where it came down
	run(tail, &"there", 1.0, 0.0, 0.75, 0.05)
	run(core, &"there", 1.0, 0.0, 0.5)
	ease_to(tail, ^"scale", Vector3(0.25, 1.25, 1.0), 0.8)
	drop(tail, 0.85)
	drop(core, 0.55)
	var flash: MeshInstance3D = beam(Beam.GLOW, end + Vector3(0.0, 0.6, 0.4), Vector2(11.0, 8.0), SILVER * 1.6)
	run(flash, &"there", 1.0, 0.0, 0.45)
	drop(flash, 0.5)
	var scar: MeshInstance3D = mark(Mark.CRACKS, to, 4.6, SILVER * 1.3)
	run(scar, &"grow", 0.1, 1.0, 0.3)
	run(scar, &"there", 1.0, 0.0, 1.0, 0.7)
	drop(scar, 1.8)
	var on: Vector3 = Vector3(-STAR_WAY.x, STAR_WAY.y * 0.75, -STAR_WAY.z)  # as a stone skips: on, and up
	bits(end + Vector3(0, 0.3, 0), 110, Color(1.2, 2.8, 2.2), 1.3, {"box": Vector3(0.8, 0.2, 0.8), "dir": on, "slow": 3.0, "fast": 11.0, "spread": 38.0, "vary": 0.06})
	bits(end + Vector3(0, 0.3, 0), 70, Color(1.0, 2.4, 1.9), 1.1, {"box": Vector3(0.8, 0.2, 0.8), "slow": 2.0, "fast": 7.0, "spread": 80.0, "vary": 0.06})
	dust(end + Vector3(0, 0.2, 0), 36, Vector3(1.6, 0.1, 1.2))
	run(ring, &"there", 1.0, 0.0, 0.6)
	drop(ring, 0.7)
	await wait(0.7)
	held = false
	dim_to = 1.0
	await wait(1.4)


func _star(at: Vector2, lit: bool) -> void:
	var foot: Vector3 = over(at)
	var s: MeshInstance3D = beam(Beam.STREAK, foot + STAR_WAY * 11.7, Vector2(0.42, 5.2), SILVER * rng.randf_range(1.1, 1.9))
	along(s, STAR_WAY)
	await ease_to(s, ^"position", foot, 0.3, Tween.TRANS_LINEAR).finished
	run(s, &"there", 1.0, 0.0, 0.12)
	drop(s, 0.14)
	var shaft: MeshInstance3D = solid(voxels(ARROW, ARROW_HUES, 1.0), foot + Vector3(-0.2, -0.12, -0.05), 0.9)
	along(shaft, STAR_WAY)
	look(shaft, 1.2)
	melt(shaft, 0.6, 0.5)
	shock(at, 0.95, SILVER * 1.3, 0.3)
	bits(foot + Vector3(0, 0.1, 0), 9, Color(1.0, 2.4, 1.9), 0.5, {"slow": 1.0, "fast": 4.0, "spread": 50.0})
	if lit:
		lamp(foot + Vector3(0, 0.8, 0), Color(0.6, 1.0, 0.85), 4.0, 3.6, 0.3)


## 숲의 영혼들: the beasts he has hunted fair run beside him: a herd of light goes through the foes, the silver stag in front.
func spirit_herd() -> void:
	crowd(to, 7, 2.4)
	ease_to(self, ^"push", Vector3(3.4, 0.0, 0.0), 0.7)
	await wait(0.5)
	held = true
	pose(RigData.Anim.BOW, to)
	dim_to = 0.3
	var fog: MeshInstance3D = mark(Mark.POOL, beside(from, Vector2(-3.0, 0.0)), 5.5, SILVER * 0.45)
	run(fog, &"grow", 0.0, 1.0, 0.5)
	shock(from, 4.0, SILVER, 0.7)
	bits(over(from, 0.3), 60, Color(0.8, 2.0, 1.6), 1.4, {"box": Vector3(4.0, 0.3, 2.5), "g": 1.0, "slow": 0.2, "fast": 1.2, "burst": 0.2})
	await wait(0.55)
	var rows: Array[Array] = [[&"silver_stag", 0.0, 0.0, 2.1], [&"deer", 1.1, -1.7, 1.5], [&"deer", 1.4, 1.5, 1.5], [&"lamp_fox", 0.5, 2.7, 1.5], [&"silver_stag", 2.6, -2.9, 1.5],
		[&"deer", 3.0, 0.3, 1.6], [&"hare", 0.8, -3.2, 1.6], [&"silver_stag", 3.8, 2.4, 1.6], [&"hare", 2.2, 3.4, 1.5], [&"deer", 4.6, -1.2, 1.5]]
	for r: Array in rows:
		var kind: StringName = r[0]
		var late: float = r[1]
		var off: float = r[2]
		var big: float = r[3]
		_spirit(kind, late * 0.14, off, big)
	shake(0.5)
	for i: int in 8:
		await wait(0.13)
		shake(0.42)
		var x: float = -4.5 + i * 2.0
		for h: HereticSim in foes:
			if h.alive() and h.pos.x < from.x + x * 16.0:
				arena.hit_heretic(h, 60)
				bits(over(h.pos, 0.6), 22, Color(1.0, 2.4, 1.9), 0.7, {"dir": Vector3(1.0, 0.7, 0.0), "slow": 2.0, "fast": 8.0, "spread": 40.0})
	run(fog, &"there", 1.0, 0.0, 0.8)
	drop(fog, 0.9)
	await wait(0.5)
	dim_to = 1.0
	held = false
	await wait(1.4)


func _spirit(kind: StringName, late: float, off: float, big: float) -> void:
	await wait(late)
	var tex: Texture2D = CreatureView.sheet(kind, 0, true)
	var cell: Vector2 = Vector2(CreatureView.cell_size(kind))
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = Cards3D.unit()
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://show/ghost.gdshader") as Shader
	m.set_shader_parameter(&"sheet", tex)
	n.material_override = m
	n.scale = Vector3(cell.x * PX, cell.y * PX / cos(Cards3D.PITCH), 1.0) * big
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_instance_shader_parameter(&"hue", SILVER * (0.62 if kind == &"silver_stag" else 0.7))
	add_child(n)
	var a: Vector2 = beside(from, Vector2(-9.0, off))
	var trail: GPUParticles3D = bits(Vector3.ZERO, int(44 * big), Color(0.7, 1.9, 1.5), 0.6, {"stay": true, "burst": 0.0, "g": 0.4, "slow": 0.0, "fast": 0.7, "box": Vector3(0.7, 0.5, 0.1) * big})
	var l: OmniLight3D = lamp(Vector3.ZERO, Color(0.55, 1.0, 0.82), 2.6 if big > 1.55 else 1.2, 4.5)
	var sec: float = 1.25
	var run_: Callable = func(k: float) -> void:
		var here: Vector2 = a + Vector2(26.0 * k / PX, 0.0)
		var hop: float = absf(sin(k * TAU * 3.0 + off)) * 0.45
		n.position = over(here, hop)
		trail.position = n.position + Vector3(-0.3, 0.8 * big * 0.6, -0.05)
		l.position = n.position + Vector3(0.0, 1.2, 0.5)
		n.set_instance_shader_parameter(&"cell", Vector4(float(int(k * sec * 14.0) % CreatureSim.WALK_FRAMES) * cell.x, cell.y, cell.x, cell.y))
		n.set_instance_shader_parameter(&"there", minf(k * 8.0, 1.0) * minf((1.0 - k) * 5.0, 1.0))
	var t: Tween = create_tween()
	t.tween_method(run_, 0.0, 1.0, sec)
	for i: int in 9:
		await wait(sec / 10.0)
		shock(a + Vector2(26.0 * (i + 1) / 10.0 / PX, 0.0), 0.8 * big, SILVER * 0.8, 0.4)
	await wait(sec / 10.0)
	n.queue_free()
	l.queue_free()
	still(trail)


# --- the guide (cleric) ------------------------------------------------------------------------------------------------------------------

static func bell_mesh() -> ArrayMesh:
	var brass: Color = Color(0.85, 0.6, 0.24, 0.5)
	var dark: Color = Color(0.5, 0.32, 0.14, 0.2)
	var light: Color = Color(1.0, 0.86, 0.5, 1.0)
	var p: PackedVector2Array = [Vector2(1.45, 0.0), Vector2(1.62, 0.1), Vector2(1.5, 0.34), Vector2(1.5, 0.44), Vector2(1.2, 0.8), Vector2(1.02, 1.35), Vector2(0.98, 1.45), Vector2(0.94, 1.9),
		Vector2(0.8, 2.2), Vector2(0.4, 2.42), Vector2(0.3, 2.5), Vector2(0.32, 2.75), Vector2(0.01, 2.8)]
	return turned(p, [dark, light, brass, light, brass, brass, light, brass, brass, light, dark, dark, dark], 24, 0.0, 1, true)


## 저녁 종: the great bell of the evening prayer comes out of the sky and tolls three times; light goes over the ground, flowers of light open.
func evening_bell() -> void:
	to = beside(from, Vector2(0.0, -0.4))
	crowd(to, 9, 5.2, 0.1)
	ease_to(self, ^"push", Vector3(0.0, 1.9, 0.0), 0.8)
	ease_to(self, ^"zoom", -2.0, 0.8)
	await wait(0.5)
	held = true
	pose(RigData.Anim.MAGIC, beside(from, Vector2(0.0, 3.0)))
	dim_to = 0.35
	var sky: MeshInstance3D = beam(Beam.SHAFTS, over(to) + Vector3(0, 0, -1.6), Vector2(14.0, 17.0), GOLD * 0.36)
	run(sky, &"there", 0.0, 1.0, 0.8)
	var ring: MeshInstance3D = mark(Mark.WHEEL, to, 4.6, GOLD * 0.6)
	run(ring, &"grow", 0.0, 1.0, 0.9)
	run(ring, &"turn", 0.0, 1.5, 5.0)
	var yoke: Node3D = Node3D.new()
	yoke.position = over(to, 14.0) + Vector3(0, 0, -1.3)
	add_child(yoke)
	var bell: MeshInstance3D = solid(bell_mesh(), Vector3(0, -3.9, 0), 1.4)
	bell.reparent(yoke, false)
	look(bell, 0.45, GOLD * 0.35)
	var tongue: MeshInstance3D = solid(turned(PackedVector2Array([Vector2(0.01, -0.35), Vector2(0.3, -0.1), Vector2(0.26, 0.2), Vector2(0.08, 0.4), Vector2(0.06, 1.8)]),
		[IVORY, IVORY, IVORY, Color(0.5, 0.32, 0.14, 0.2), Color(0.5, 0.32, 0.14, 0.2)], 8), Vector3(0, -3.9, 0), 1.4)
	tongue.reparent(yoke, false)
	look(tongue, 1.4)
	var glow: OmniLight3D = lamp(over(to, 4.6) + Vector3(0, 0, 0.4), Color(1.0, 0.8, 0.46), 0.0, 13.0, 0.0, true)
	ease_to(glow, ^"light_energy", 3.0, 0.9)
	ease_to(yoke, ^"position:y", over(to, 8.3).y, 0.95, Tween.TRANS_BACK)
	await wait(1.0)
	for i: int in 3:
		var way: float = 1.0 if i % 2 == 0 else -1.0
		var last: bool = i == 2
		ease_to(yoke, ^"rotation:z", 0.5 * way, 0.26, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		ease_to(tongue, ^"rotation:z", -0.5 * way, 0.26, Tween.TRANS_SINE)
		await wait(0.26)
		ease_to(tongue, ^"rotation:z", 0.28 * way, 0.08)
		shake(0.85 if last else 0.45)
		pulse = 2.4 if last else 1.1
		glow.light_energy = 14.0 if last else 8.0
		ease_to(glow, ^"light_energy", 3.0, 0.5)
		shock(to, 6.0 + i * 1.8, GOLD * (1.0 + i * 0.3), 0.75)
		var air: MeshInstance3D = beam(Beam.GLOW, yoke.position + Vector3(0, -3.2, 1.4), Vector2(9.0, 9.0), GOLD * 0.45)
		run(air, &"there", 1.0, 0.0, 0.5)
		drop(air, 0.55)
		bits(yoke.position + Vector3(0, -3.6, 0.4), 50, Color(2.6, 1.8, 0.7), 1.2, {"box": Vector3(1.0, 0.1, 0.6), "dir": Vector3.DOWN, "slow": 0.5, "fast": 4.0, "spread": 80.0, "g": -2.0})
		_bloom(to, 1.5 + i * 1.7, 9 + i * 7)
		strike(to, 130.0, 60 if last else 12)
		await wait(0.42)
		ease_to(yoke, ^"rotation:z", 0.0, 0.2, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		await wait(0.04)
	bits(over(to, 0.2), 150, Color(2.2, 1.7, 0.8), 2.2, {"box": Vector3(6.5, 0.1, 5.0), "g": 1.0, "slow": 0.2, "fast": 1.6, "spread": 15.0, "burst": 0.2})
	ease_to(yoke, ^"position:y", yoke.position.y + 9.0, 1.3, Tween.TRANS_CUBIC, Tween.EASE_IN)
	melt(bell, 0.9, 0.3)
	melt(tongue, 0.9, 0.3)
	run(sky, &"there", 1.0, 0.0, 1.2)
	run(ring, &"there", 1.0, 0.0, 1.0)
	ease_to(glow, ^"light_energy", 0.0, 1.3)
	held = false
	dim_to = 1.0
	ease_to(self, ^"zoom", 0.0, 1.2)
	await wait(1.9)


## Flowers of light in a ring `r` units round world px `at`.
func _bloom(at: Vector2, r: float, n: int, hues: Array[Color] = [Color(1.0, 0.86, 0.5, 1.2), Color(1.0, 0.95, 0.82, 1.4)]) -> void:
	for i: int in n:
		var a: float = TAU * i / n + rng.randf() * 0.4
		var pal: Dictionary = {"p": hues[i % hues.size()], "y": Color(1.0, 0.75, 0.3, 1.6), "s": Color(0.45, 0.6, 0.25, 0.3)}
		var f: MeshInstance3D = solid(voxels(FLOWER, pal, 1.0), over(beside(at, Vector2(cos(a), sin(a)) * r * rng.randf_range(0.85, 1.15))), 0.01)
		look(f, 1.0)
		ease_to(f, ^"scale", Vector3.ONE * rng.randf_range(1.1, 1.6), 0.4, Tween.TRANS_BACK)
		melt(f, 0.7, 1.6 + rng.randf() * 0.6)


## 장미창: a rose window of coloured glass opens in the night; its nine petals catch fire one by one, and the light that comes through lays itself
## over the field.
func rose_window() -> void:
	crowd(to, 8, 2.9)
	ease_to(self, ^"push", Vector3(4.4, 3.5, 0.0), 0.8)
	ease_to(self, ^"zoom", -4.6, 0.9)
	await wait(0.5)
	held = true
	pose(RigData.Anim.MAGIC, to)
	dim_to = 0.16
	const WIDE: float = 9.6
	var mid: Vector3 = over(to, 5.4) + Vector3(0.0, 0.0, -3.6)
	var rose: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2.ONE * WIDE
	rose.mesh = q
	rose.material_override = shader("res://show/rose.gdshader")
	rose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rose.position = mid
	rose.rotation.x = -0.32  # it leans to the viewer
	rose.set_instance_shader_parameter(&"size", WIDE)
	add_child(rose)
	run(rose, &"drawn", 0.0, 1.0, 0.8)
	var air: MeshInstance3D = beam(Beam.GLOW, mid + Vector3(0, 0, -0.4), Vector2(16.0, 16.0), GOLD * 0.3)
	run(air, &"there", 0.0, 1.0, 1.2)
	bits(over(from, 1.4), 40, Color(2.4, 1.8, 0.8), 0.9, {"dir": Vector3(0.7, 0.8, -0.3), "slow": 3.0, "fast": 9.0, "spread": 14.0, "g": 0.0, "burst": 0.3})
	await wait(0.75)
	var hues: Array[Color] = [Color(0.3, 0.55, 1.0), Color(1.0, 0.38, 0.55), Color(1.0, 0.76, 0.32)]
	var lamps: Array[OmniLight3D] = []
	for i: int in 3:
		lamps.append(lamp(over(to, 2.4) + Vector3((i - 1) * 3.1, 0.0, 0.6 - absf(i - 1.0) * 0.8), hues[(3 - i) % 3], 0.0, 6.5))
	run(rose, &"lit", 0.0, 9.0, 1.05, 0.0, Tween.EASE_IN_OUT)
	for i: int in 9:
		var a: float = TAU * i / 9.0
		var c: Color = hues[i % 3]
		bits(mid + Vector3(sin(a), cos(a), 0.05) * WIDE * 0.27, 14, Color(c.r * 2.4, c.g * 2.4, c.b * 2.4), 0.7, {"slow": 0.6, "fast": 3.0, "spread": 180.0, "g": -2.0})
		shake(0.12)
		await wait(0.105)
	await wait(0.2)
	# the light comes through
	run(rose, &"flare", 0.0, 1.0, 0.25)
	pulse = 1.6
	shake(0.6)
	var floor_: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE * 11.6
	floor_.mesh = plane
	floor_.material_override = shader("res://show/rose_floor.gdshader")
	floor_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_.position = over(to, 0.05)
	floor_.set_instance_shader_parameter(&"mid", floor_.position)
	floor_.set_instance_shader_parameter(&"reach", 5.6)
	add_child(floor_)
	run(floor_, &"fall", 0.0, 1.0, 0.5)
	var rays: Array[MeshInstance3D] = []
	for i: int in 9:
		var a: float = TAU * i / 9.0
		var foot: Vector3 = over(to) + Vector3(sin(a) * 3.0, 0.0, -cos(a) * 3.0)
		var top: Vector3 = mid + Vector3(sin(a), cos(a), 0.0) * WIDE * 0.27
		var c: Color = hues[i % 3]
		var ray: MeshInstance3D = beam(Beam.SHAFTS, foot, Vector2(2.6, foot.distance_to(top)), Vector3(c.r, c.g, c.b) * 0.8)
		along(ray, (top - foot).normalized())
		run(ray, &"there", 0.0, 1.0, 0.4)
		rays.append(ray)
	for l: OmniLight3D in lamps:
		ease_to(l, ^"light_energy", 2.6 if l.light_color.g < 0.5 else 5.0, 0.4)
	for i: int in 3:
		await wait(0.3)
		strike(to, 96.0, 16)
		for h: HereticSim in foes:
			var c: Color = hues[i]
			bits(over(h.pos, 0.6), 8, Color(c.r * 2.6, c.g * 2.6, c.b * 2.6), 0.8, {"slow": 0.6, "fast": 3.0, "spread": 40.0, "g": 1.5})
	await wait(0.2)
	# the last of it, and the window breaks
	shake(1.0)
	pulse = 3.0
	run(rose, &"flare", 1.0, 3.2, 0.12)
	strike(to, 130.0, 150)
	shock(to, 8.5, GOLD * 1.5, 0.75)
	var flash: MeshInstance3D = beam(Beam.GLOW, mid + Vector3(0, 0, 0.4), Vector2(18.0, 18.0), Vector3(1.6, 1.3, 0.9))
	run(flash, &"there", 1.0, 0.0, 0.6)
	drop(flash, 0.65)
	run(rose, &"gone", 0.0, 1.0, 0.7, 0.08, Tween.EASE_IN)
	drop(rose, 0.85)
	for c: Color in hues:
		bits(mid, 80, Color(c.r * 2.2, c.g * 2.2, c.b * 2.2), 2.0, {"box": Vector3(3.4, 3.4, 0.2), "dir": Vector3(0.0, 0.2, 1.0), "slow": 0.6, "fast": 4.5, "spread": 60.0, "g": -4.0, "size": 2.6})
	await wait(0.35)
	for ray: MeshInstance3D in rays:
		run(ray, &"there", 1.0, 0.0, 0.8)
		drop(ray, 0.85)
	run(air, &"there", 1.0, 0.0, 0.8)
	drop(air, 0.85)
	await wait(0.7)
	run(floor_, &"there", 1.0, 0.0, 1.3)
	for l: OmniLight3D in lamps:
		ease_to(l, ^"light_energy", 0.0, 1.3)
	held = false
	dim_to = 1.0
	ease_to(self, ^"zoom", 0.0, 1.5)
	await wait(1.9)


## 새벽의 날개: wings of light close round him, open over the field, and with two beats the night is blown away: for a breath it is morning.
func dawn_wings() -> void:
	to = from
	crowd(to, 10, 4.6, 0.3)
	ease_to(self, ^"zoom", -4.0, 1.0)
	ease_to(self, ^"push", Vector3(0.0, 1.6, 0.0), 0.8)
	await wait(0.4)
	held = true
	pose(RigData.Anim.MAGIC, beside(from, Vector2(0.0, 3.0)))
	dim_to = 0.16
	var wings: Array[Node3D] = [_wing(1.0), _wing(-1.0)]
	var set_wings: Callable = func(open: float, beat: float) -> void:
		for w: Node3D in wings:
			_spread(w, open, beat)
	set_wings.call(0.0, 0.0)
	var glow: OmniLight3D = lamp(over(from, 2.2) + Vector3(0, 0, 0.8), Color(1.0, 0.86, 0.58), 0.0, 11.0)
	ease_to(glow, ^"light_energy", 3.0, 0.8)
	for w: Node3D in wings:
		for f: MeshInstance3D in w.get_children():
			run(f, &"gone", 1.0, 0.0, 0.7)
	bits(over(from, 1.6), 90, Color(2.4, 1.9, 1.0), 0.9, {"box": Vector3(3.4, 1.8, 2.4), "radial": -9.0, "g": 0.0, "slow": 0.0, "fast": 0.5, "spread": 180.0, "burst": 0.1})
	await wait(1.0)
	# they open
	var t: Tween = create_tween()
	t.tween_method(func(k: float) -> void: set_wings.call(k, 0.0), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	shake(0.5)
	pulse = 1.4
	glow.light_energy = 9.0
	ease_to(glow, ^"light_energy", 5.0, 0.6)
	shock(from, 5.0, GOLD * 1.1, 0.6)
	var sky: MeshInstance3D = beam(Beam.SHAFTS, over(from) + Vector3(0, 0, -2.4), Vector2(17.0, 16.0), GOLD * 0.4)
	run(sky, &"there", 0.0, 1.0, 0.8)
	_shed(over(from, 2.4), 10, 4.5)
	await wait(0.85)
	for i: int in 2:
		var last: bool = i == 1
		var up: Tween = create_tween()
		up.tween_method(func(k: float) -> void: set_wings.call(1.0, k), 0.0, -1.0, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		up.tween_method(func(k: float) -> void: set_wings.call(1.0, k), -1.0, 1.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		up.tween_method(func(k: float) -> void: set_wings.call(1.0, k), 1.0, 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await wait(0.46)
		shake(1.0 if last else 0.6)
		pulse = 3.0 if last else 1.5
		glow.light_energy = 15.0 if last else 9.0
		ease_to(glow, ^"light_energy", 5.0, 0.5)
		shock(from, 10.5 if last else 7.5, GOLD * 1.5, 0.7)
		shock(from, 6.5, Vector3(1.7, 1.55, 1.25), 0.45)
		_gust(from, 34 if last else 24, 8.5 if last else 6.5)
		dust(over(from, 0.2), 40, Vector3(2.4, 0.1, 2.0))
		strike(from, 150.0, 150 if last else 20)
		if last:
			ease_to(self, ^"warm", 1.0, 0.5)
			dim_to = 1.0
		await wait(0.55)
	# morning: feathers come down, and where they lie something blooms
	_shed(over(from, 5.5), 26, 7.5)
	_bloom(from, 2.6, 9)
	_bloom(from, 4.6, 14)
	bits(over(from, 0.3), 120, Color(2.2, 1.7, 0.9), 2.2, {"box": Vector3(7.0, 0.1, 5.5), "g": 0.8, "slow": 0.2, "fast": 1.4, "spread": 15.0, "burst": 0.2})
	await wait(1.1)
	for w: Node3D in wings:
		for f: MeshInstance3D in w.get_children():
			melt(f, 0.8, rng.randf() * 0.4)
		drop(w, 1.4)
	run(sky, &"there", 1.0, 0.0, 1.3)
	ease_to(glow, ^"light_energy", 0.0, 1.4)
	await wait(0.5)
	ease_to(self, ^"warm", 0.0, 1.6)
	held = false
	ease_to(self, ^"zoom", 0.0, 1.5)
	await wait(2.0)


## A feather `long` px, its quill below.
static func _feather(long: int, wide: int) -> ArrayMesh:
	var id: Vector2i = Vector2i(long, wide)
	if not _feathers.has(id):
		_feathers[id] = _new_feather(long, wide)
	return _feathers[id]


static func _new_feather(long: int, wide: int) -> ArrayMesh:
	var rows: PackedStringArray = []
	for y: int in long:  # from the tip down
		var k: float = float(y) / long
		var w: int = roundi(wide * minf(sqrt(minf(k * 5.0, 1.0)), clampf((1.0 - k) * 4.0, 0.0, 1.0)))
		var row: String = ""
		for x: int in range(-wide, wide + 1):
			if x == 0:
				row += "s"
			elif absi(x) > w or (x > 0 and (y * 7 + long) % 19 < 2 and x > 1):  # a barb parts here and there
				row += "."
			else:
				row += "g" if absi(x) == w or k < 0.12 else "w"
		rows.append(row)
	return voxels(rows, {"s": Color(1.0, 0.92, 0.7, 1.7), "w": Color(1.0, 0.96, 0.86, 1.0), "g": Color(1.0, 0.78, 0.38, 1.3)}, 1.0)


const MANY: PackedInt32Array = [15, 12, 9]


static func _long(k: float, row: int) -> int:
	return roundi(lerpf(20.0, 60.0, pow(k, 0.8)) * (1.0 if row == 0 else 0.62 if row == 1 else 0.36))


## Makes what is heavy to make (0.12 s) before the skill is used.
static func ready_all() -> void:
	for row: int in 3:
		for i: int in MANY[row]:
			_feather(_long(float(i) / (MANY[row] - 1), row), 2 if row == 2 else 3)


## One wing (`side` 1 right, -1 left): the long feathers behind, two rows of short ones before them. Their places: _spread.
func _wing(side: float) -> Node3D:
	var w: Node3D = Node3D.new()
	w.position = over(from, 1.15) + Vector3(side * 0.22, 0.0, -0.35)
	add_child(w)
	w.set_meta(&"side", side)
	const LIT: PackedFloat32Array = [0.34, 0.5, 0.75]
	for row: int in 3:
		var n: int = MANY[row]
		for i: int in n:
			var k: float = float(i) / (n - 1)
			var long: int = _long(k, row)
			var f: MeshInstance3D = solid(_feather(long, 2 if row == 2 else 3), Vector3.ZERO)
			f.reparent(w, false)
			f.set_meta(&"k", k)
			f.set_meta(&"row", row)
			f.set_instance_shader_parameter(&"grain", 0.06)
			look(f, LIT[row], GOLD * 0.25)
	return w


## `open` 0: folded round him, 1: spread; `beat` -1: drawn up and back, 1: thrown down and forward.
func _spread(w: Node3D, open: float, beat: float) -> void:
	for f: MeshInstance3D in w.get_children():
		var k: float = f.get_meta(&"k")
		var row: int = f.get_meta(&"row")
		var a: Vector2 = (Vector2(1.0, 2.1) * k).lerp(Vector2(1.0, 2.1).lerp(Vector2(3.5, 2.0 - beat * 1.0), k), k)
		var shut: Vector2 = Vector2(0.75 * sin(k * PI), 1.2 - k * 0.5)
		var at: Vector2 = shut.lerp(a, open)
		var way: float = lerpf(deg_to_rad(-88.0), lerpf(deg_to_rad(-100.0), deg_to_rad(46.0 - beat * 34.0), pow(k, 1.15)), open)
		f.position = Vector3(at.x, at.y, row * 0.09 + (1.0 - open) * 0.9 * k)
		f.rotation = Vector3(0.0, 0.0, way - PI / 2.0)
	var side: float = w.get_meta(&"side")
	w.basis = Basis(Vector3.UP, side * (lerpf(-0.9, 0.12, open) - beat * 0.45)) * Basis.from_scale(Vector3(side, 1.0, 1.0))


## Feathers thrown out over the ground on all sides of world px `at`.
func _gust(at: Vector2, n: int, far: float) -> void:
	var m: ArrayMesh = _feather(16, 2)
	for i: int in n:
		var a: float = TAU * i / n + rng.randf() * 0.2
		var way: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var f: MeshInstance3D = solid(m, over(at, rng.randf_range(0.5, 1.8)) + way * 0.8, rng.randf_range(0.8, 1.3))
		along(f, (way + Vector3(0, 0.12, 0)).normalized())
		look(f, 0.55, GOLD * 0.3)
		ease_to(f, ^"position", f.position + way * far * rng.randf_range(0.7, 1.1) + Vector3(0, rng.randf_range(-0.3, 0.8), 0), 0.75)
		melt(f, 0.45, 0.4)


## Feathers that come down swaying round `at`, over `wide` units.
func _shed(at: Vector3, n: int, wide: float) -> void:
	var m: ArrayMesh = _feather(14, 2)
	for i: int in n:
		var a: float = rng.randf() * TAU
		var top: Vector3 = at + Vector3(cos(a) * wide, rng.randf_range(-0.5, 1.5), sin(a) * wide * 0.7) * sqrt(rng.randf())
		var f: MeshInstance3D = solid(m, top)
		look(f, 0.5, GOLD * 0.25)
		var odd: float = rng.randf() * TAU
		var low: float = view.ground.at(from).y + 0.1
		var sec: float = rng.randf_range(1.6, 2.6)
		var t: Tween = f.create_tween()
		t.tween_method(func(k: float) -> void:
			var sway: float = sin(k * 9.0 + odd)
			f.position = Vector3(top.x + sway * 0.5, lerpf(top.y, low, k), top.z)
			f.rotation = Vector3(0.5, odd + k * 2.0, 1.3 + sway * 0.6), 0.0, 1.0, sec)
		melt(f, 0.5, sec)


# --- miner -------------------------------------------------------------------------------------------------------------------------------

## 대지 융기: he strikes the ground and the bedrock comes up through it, tooth after tooth, all the way to the foes.
func upheaval() -> void:
	var kinds: Array[StringName] = [HereticSim.KNIFE, HereticSim.FLAGELLANT, HereticSim.CROSSBOW]
	for i: int in 7:
		foe(beside(from, Vector2(4.0 + i * 1.15, rng.randf_range(-1.5, 1.5))), kinds[i % 3])
	ease_to(self, ^"push", Vector3(5.8, 1.0, 0.0), 0.8)
	ease_to(self, ^"zoom", -2.0, 0.8)
	await wait(0.6)
	held = true
	pose(RigData.Anim.PICKAXE, to)
	dim_to = 0.42
	await wait(0.4)
	shake(0.8)
	var first: Vector2 = beside(from, Vector2(1.2, 0.2))
	bits(over(first, 0.2), 60, Color(3.0, 1.6, 0.5), 0.6, {"slow": 2.0, "fast": 8.0, "spread": 70.0})
	lamp(over(first, 0.8), Color(1.0, 0.7, 0.35), 9.0, 7.0, 0.4)
	shock(first, 2.5, AMBER, 0.4)
	var low: Color = Color(0.3, 0.23, 0.2, 0.0)
	var top: Color = Color(0.68, 0.57, 0.45, 0.0)
	var rocks: Array[MeshInstance3D] = []
	for i: int in 11:
		var x: float = 2.2 + i * 0.98
		var last: bool = i == 10
		var c: Vector2 = beside(from, Vector2(x, sin(i * 1.3) * 0.5))
		var glow: MeshInstance3D = mark(Mark.CRACKS, c, 3.4 if last else 2.1, AMBER * 1.3)
		run(glow, &"grow", 0.2, 1.0, 0.15)
		run(glow, &"there", 1.0, 0.0, 1.6, 0.7)
		drop(glow, 2.4)
		for j: int in (9 if last else 4):
			var a: float = TAU * j / (9.0 if last else 4.0) + rng.randf()
			var r: float = 0.0 if j == 0 else rng.randf_range(0.5, 1.7 if last else 0.95)
			var high: float = (6.6 if last else 1.9 + i * 0.24) * (1.0 if j == 0 else rng.randf_range(0.4, 0.7))
			var m: ArrayMesh = spire(high, high * rng.randf_range(0.17, 0.24) + 0.1, low, top, rng.randi())
			var s: MeshInstance3D = solid(m, over(beside(c, Vector2(cos(a), sin(a)) * r), -high))
			s.rotation = Vector3(sin(a) * r * 0.22, rng.randf() * TAU, -0.22 - cos(a) * r * 0.16)
			ease_to(s, ^"position:y", over(c).y - 0.1, 0.2 + rng.randf() * 0.08, Tween.TRANS_BACK)
			rocks.append(s)
		lamp(over(c, 0.7), Color(1.0, 0.55, 0.2), 6.0, 4.5, 0.8)
		bits(over(c, 0.2), 22, Color(0.42, 0.34, 0.27), 0.9, {"box": Vector3(0.6, 0.1, 0.5), "slow": 2.5, "fast": 8.0, "spread": 45.0, "g": -16.0, "size": 3.0, "solid": true})
		bits(over(c, 0.2), 12, Color(3.0, 1.2, 0.3), 0.7, {"box": Vector3(0.6, 0.1, 0.5), "slow": 2.0, "fast": 7.0, "spread": 40.0})
		dust(over(c, 0.1), 12, Vector3(0.9, 0.05, 0.7))
		strike(c, 30.0 if last else 22.0)
		shake(1.0 if last else 0.4)
		if last:
			pulse = 1.2
			shock(c, 5.0, AMBER * 1.2, 0.6)
		await wait(0.065)
	strike(beside(from, Vector2(8.0, 0.0)), 110.0)
	await wait(1.3)
	held = false
	for i: int in rocks.size():
		var s: MeshInstance3D = rocks[i]
		ease_to(s, ^"position:y", s.position.y - 6.0, 0.9 + rng.randf() * 0.4, Tween.TRANS_QUAD, Tween.EASE_IN)
		drop(s, 1.4)
		if i % 4 == 0:
			dust(s.position + Vector3(0, 0.2, 0), 8, Vector3(0.6, 0.05, 0.5))
	shake(0.35)
	dim_to = 1.0
	await wait(1.3)


## 빛나는 광맥: ore wakes under his lamp: crystals burst out in a widening spiral, throw his light from one to the next, and shatter together.
func bright_vein() -> void:
	to = from
	crowd(to, 8, 4.6, 0.2)
	await wait(0.5)
	held = true
	pose(RigData.Anim.PICKAXE, beside(from, Vector2(0.0, 3.0)))
	dim_to = 0.45
	await wait(0.38)
	shake(0.6)
	shock(to, 6.0, AMBER, 0.6)
	var veins: MeshInstance3D = mark(Mark.CRACKS, to, 6.4, Vector3(0.3, 0.8, 0.95))
	run(veins, &"grow", 0.0, 1.0, 1.0)
	var hues: Array[Color] = [Color(0.35, 0.9, 0.95, 1.0), Color(1.0, 0.62, 0.22, 1.0), Color(0.86, 0.95, 1.0, 1.0), Color(0.45, 0.95, 0.6, 1.0)]
	var stones: Array[MeshInstance3D] = []
	var tips: PackedVector3Array = []
	for i: int in 26:
		var a: float = i * 1.02 + 0.6
		var r: float = 1.7 + i * 0.165
		var c: Vector2 = beside(to, Vector2(cos(a), sin(a)) * r)
		var hue: Color = hues[i % 4]
		var high: float = 1.1 + i * 0.07 + rng.randf() * 0.7
		for j: int in 3:
			var h: float = high * [1.0, 0.6, 0.45][j]
			var side: float = [0.0, 0.34, -0.36][j]
			var s: MeshInstance3D = solid(crystal(h, h * 0.13 + 0.09, hue, rng.randi()), over(c) + Vector3(side, -h, 0.1 * j))
			s.rotation = Vector3(sin(a) * 0.3, rng.randf() * TAU, -cos(a) * 0.3 - side * 0.9)
			look(s, 0.34, Vector3(hue.r, hue.g, hue.b) * 0.4)
			s.set_instance_shader_parameter(&"grain", 0.1)
			ease_to(s, ^"position:y", over(c).y - 0.08, 0.22, Tween.TRANS_BACK)
			stones.append(s)
		tips.append(over(c, high * 0.8))
		bits(over(c, 0.2), 10, Color(hue.r, hue.g, hue.b) * 2.4, 0.6, {"slow": 1.5, "fast": 6.0, "spread": 40.0})
		if i % 3 == 0:
			lamp(over(c, 1.0), hue, 3.0, 4.5, 2.2)
			shake(0.25)
		if i % 9 == 8:
			strike(to, 90.0, 12)
		await wait(0.034)
	await wait(0.15)
	# his light runs from crystal to crystal
	var here: Vector3 = over(from, 1.3)
	var hand: OmniLight3D = lamp(here, Color(1.0, 0.95, 0.8), 3.0, 8.0)
	for i: int in tips.size():
		_ray(here if i == 0 else tips[(i * 7) % tips.size()], tips[((i + 1) * 7) % tips.size()], Vector3(1.5, 1.6, 1.5), 0.75 - i * 0.02)
		if i % 2 == 1:
			await wait(0.03)
	ease_to(hand, ^"light_energy", 12.0, 0.25, Tween.TRANS_QUAD, Tween.EASE_IN)
	for s: MeshInstance3D in stones:
		run(s, &"glow", 0.34, 1.7, 0.3)
	await wait(0.3)
	# and all break
	shake(1.0)
	pulse = 2.6
	strike(to, 140.0)
	ease_to(hand, ^"omni_range", 14.0, 0.15)
	ease_to(hand, ^"light_energy", 0.0, 0.9)
	shock(to, 9.0, Vector3(1.0, 1.7, 1.8), 0.6)
	for i: int in tips.size():
		var hue: Color = hues[i % 4]
		bits(tips[i], 14, Color(hue.r, hue.g, hue.b) * 2.6, 1.4, {"box": Vector3(0.2, 0.5, 0.2), "slow": 1.5, "fast": 6.0, "spread": 180.0, "g": -6.0, "size": 2.2, "vary": 0.05})
	for s: MeshInstance3D in stones:
		melt(s, 0.25)
	run(veins, &"there", 1.0, 0.0, 1.2)
	drop(veins, 1.3)
	await wait(0.4)
	held = false
	dim_to = 1.0
	await wait(1.6)


## A thin line of light from `a` to `b`.
func _ray(a: Vector3, b: Vector3, hue: Vector3, sec: float) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var x: BoxMesh = BoxMesh.new()
	x.size = Vector3(0.07, 0.07, a.distance_to(b))
	var s: StandardMaterial3D = StandardMaterial3D.new()
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	s.albedo_color = Color(hue.x, hue.y, hue.z)
	x.material = s
	m.mesh = x
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.look_at_from_position((a + b) / 2.0, b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
	ease_to(s, ^"albedo_color", Color.BLACK, maxf(sec, 0.15), Tween.TRANS_QUAD, Tween.EASE_IN)
	drop(m, maxf(sec, 0.15) + 0.02)


# --- herbalist ---------------------------------------------------------------------------------------------------------------------------

## 하룻밤 숲: a seed thrown becomes an old oak in a breath; its vines hold the foes, flowers run out over the field, and it goes in petals.
func night_forest() -> void:
	crowd(to, 7, 2.8)
	held = true
	ease_to(self, ^"push", Vector3(3.9, 2.4, 0.0), 0.8)
	ease_to(self, ^"zoom", -3.0, 1.0)
	await wait(0.5)
	pose(RigData.Anim.THROW, to)
	await wait(0.2)
	var seed_: MeshInstance3D = beam(Beam.GLOW, over(from, 1.3), Vector2(0.9, 0.9), LEAF * 1.8)
	var a: Vector3 = seed_.position
	var b: Vector3 = over(to, 0.1)
	var tr: GPUParticles3D = bits(Vector3.ZERO, 30, Color(1.2, 2.4, 0.7), 0.5, {"stay": true, "burst": 0.0, "g": 0.0, "slow": 0.0, "fast": 0.5, "box": Vector3(0.05, 0.05, 0.05)})
	tr.reparent(seed_, false)
	var t: Tween = create_tween()
	t.tween_method(func(k: float) -> void: seed_.position = a.lerp(b, k) + Vector3(0, sin(k * PI) * 2.6, 0), 0.0, 1.0, 0.5)
	await wait(0.5)
	seed_.queue_free()
	held = true
	dim_to = 0.55
	shake(0.6)
	var ring: MeshInstance3D = mark(Mark.CIRCLE, to, 5.0, LEAF)
	ring.set_instance_shader_parameter(&"points", 5.0)
	run(ring, &"grow", 0.0, 1.0, 0.8)
	run(ring, &"turn", 0.0, 0.8, 4.0)
	shock(to, 5.5, LEAF * 1.2, 0.6)
	var glow: OmniLight3D = lamp(over(to, 2.0) + Vector3(0, 0, 1.6), Color(0.7, 1.0, 0.5), 2.0, 11.0)
	ease_to(glow, ^"light_energy", 5.0, 0.8)
	var crown: OmniLight3D = lamp(over(to, 6.5) + Vector3(-1.5, 0, 4.0), Color(1.0, 0.95, 0.7), 0.0, 10.0)
	ease_to(crown, ^"light_energy", 6.0, 0.7)
	dust(over(to, 0.1), 40, Vector3(1.4, 0.1, 1.0))
	# the vines: out along the ground to each foe, and up round it
	for h: HereticSim in foes:
		_bind(to, h.pos)
	for i: int in 5:
		var w: float = TAU * i / 5.0 + 0.4
		_root(to, Vector2(cos(w), sin(w)) * rng.randf_range(3.4, 4.6))
	# the tree
	var tree: MeshInstance3D = MeshInstance3D.new()
	tree.mesh = Solids3D.mesh(&"tree_3") if Solids3D.mesh(&"tree_3") != null else Solids3D.mesh(&"oak")
	tree.position = over(to)
	tree.scale = Vector3.ONE * 0.02
	add_child(tree)
	var gt: Tween = create_tween()
	gt.tween_property(tree, ^"scale", Vector3(1.7, 2.5, 1.7), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	gt.tween_property(tree, ^"scale", Vector3(2.75, 2.2, 2.75), 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	gt.tween_property(tree, ^"scale", Vector3(2.5, 2.5, 2.5), 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ease_to(tree, ^"rotation:y", 0.8, 0.9)
	shake(0.7)
	for i: int in 4:
		_bloom(to, 1.8 + i * 1.25, 8 + i * 6, [Color(1.0, 0.62, 0.7, 0.6), Color(1.0, 0.95, 0.9, 0.7), Color(1.0, 0.85, 0.35, 0.7)])
		await wait(0.16)
	strike(to, 86.0, 12)
	var petals: GPUParticles3D = bits(over(to, 5.5), 160, Color(1.5, 0.95, 1.05), 2.4, {"stay": true, "burst": 0.0, "box": Vector3(2.4, 1.2, 1.8), "g": -1.0, "slow": 0.2, "fast": 1.2,
		"spread": 180.0, "wind": Vector3(0.7, 0.0, 0.0), "size": 1.8, "vary": 0.05})
	await wait(1.3)
	# it closes on them, and goes in petals
	shake(0.8)
	pulse = 1.6
	strike(to, 90.0)
	pillar(over(to), 4.2, 14.0, LEAF * 1.2, 0.9)
	shock(to, 8.0, LEAF * 1.5, 0.7)
	bits(over(to, 4.6), 260, Color(1.9, 1.1, 1.25), 1.9, {"box": Vector3(2.2, 1.6, 1.8), "slow": 1.0, "fast": 5.5, "spread": 180.0, "g": -2.0, "size": 2.0, "damp": 1.0, "vary": 0.06})
	still(petals)
	run(tree, &"risen", 1.0, 0.0, 0.8)
	drop(tree, 0.85)
	run(ring, &"there", 1.0, 0.0, 0.9)
	ease_to(crown, ^"light_energy", 0.0, 0.8)
	ease_to(glow, ^"light_energy", 0.0, 1.2)
	held = false
	dim_to = 1.0
	ease_to(self, ^"zoom", 0.0, 1.3)
	await wait(2.0)


func _root(at: Vector2, off: Vector2) -> void:
	var pts: PackedVector3Array = []
	for i: int in 15:
		var k: float = i / 14.0
		var side: Vector2 = off.orthogonal().normalized() * sin(k * 7.0) * 0.4 * k
		pts.append(over(beside(at, off * k + side), 0.12 + 0.38 * absf(sin(k * 9.0)) * (1.0 - k * 0.5)))
	_grow(pts, 0.26, 0.0)


func _bind(at: Vector2, whom: Vector2) -> void:
	var pts: PackedVector3Array = []
	for i: int in 9:
		pts.append(over(at.lerp(whom, i / 9.0), 0.08 + 0.2 * absf(sin(i * 1.4))))
	for i: int in 22:
		var a: float = i * 0.62
		var r: float = 0.62 - i * 0.012
		pts.append(over(whom, 0.1 + i * 0.075) + Vector3(cos(a) * r, 0.0, sin(a) * r))
	_grow(pts, 0.13, 0.15)


func _grow(pts: PackedVector3Array, thick: float, after: float) -> void:
	var v: MeshInstance3D = solid(vine(pts, thick, Color(0.34, 0.25, 0.16, 0.0), Color(0.5, 0.78, 0.26, 0.5)), Vector3.ZERO)
	look(v, 0.8)
	run(v, &"grown", 0.0, 1.0, 0.6, after)
	run(v, &"gone", 0.0, 1.0, 0.6, 2.4)
	drop(v, 3.1)


static func cap_mesh() -> ArrayMesh:
	var stem: Color = Color(0.75, 0.86, 0.8, 0.35)
	var gill: Color = Color(0.5, 1.0, 0.85, 1.5)
	var cap: Color = Color(0.1, 0.48, 0.5, 0.5)
	var top: Color = Color(0.3, 0.86, 0.78, 0.8)
	var p: PackedVector2Array = [Vector2(0.34, 0.0), Vector2(0.24, 0.25), Vector2(0.2, 0.95), Vector2(0.24, 1.3), Vector2(1.02, 1.12), Vector2(1.14, 1.2), Vector2(1.04, 1.5), Vector2(0.72, 1.82),
		Vector2(0.3, 2.0), Vector2(0.01, 2.04)]
	return turned(p, [stem, stem, stem, gill, gill, Color(0.7, 1.0, 0.9, 1.6), cap, cap, top, top], 16, 0.02, 3, true)


## 달버섯: caps as high as a house come up under the moon, one from the spores of the last; they breathe out light, and the whole field sleeps.
func moon_caps() -> void:
	crowd(to, 8, 3.0)
	ease_to(self, ^"push", Vector3(4.0, 0.6, 0.0), 0.8)
	ease_to(self, ^"zoom", -2.5, 1.0)
	await wait(0.5)
	held = true
	pose(RigData.Anim.THROW, to)
	dim_to = 0.4
	await wait(0.3)
	var pool: MeshInstance3D = mark(Mark.POOL, to, 7.0, TEAL * 0.7)
	run(pool, &"grow", 0.0, 1.0, 1.4)
	var m: ArrayMesh = cap_mesh()
	var spots: Array[Vector3] = [Vector3(-2.6, 1.7, 0.85), Vector3(-1.4, -2.2, 1.05), Vector3(1.3, 2.3, 1.0), Vector3(2.6, -1.4, 1.2), Vector3(-3.7, -0.7, 0.75), Vector3(0.4, -3.4, 0.9),
		Vector3(3.9, 1.2, 0.9), Vector3(4.6, -2.6, 0.7), Vector3(-0.7, 3.5, 0.65), Vector3(0.0, 0.0, 2.5)]
	var caps: Array[MeshInstance3D] = []
	for i: int in spots.size():
		var s: Vector3 = spots[i]
		var last: bool = i == spots.size() - 1
		var c: Vector2 = beside(to, Vector2(s.x, s.y))
		if last:
			await wait(0.18)
			strike(to, 80.0, 12)
		var n: MeshInstance3D = solid(m, over(c, -0.05), 0.02)
		n.rotation.y = rng.randf() * TAU
		look(n, 0.8, TEAL * 0.35)
		var t: Tween = create_tween()
		t.tween_property(n, ^"scale", Vector3(0.75, 1.35, 0.75) * s.z, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(n, ^"scale", Vector3(1.2, 0.8, 1.2) * s.z, 0.12).set_trans(Tween.TRANS_SINE)
		t.tween_property(n, ^"scale", Vector3.ONE * s.z, 0.2).set_trans(Tween.TRANS_SINE)
		caps.append(n)
		var l: OmniLight3D = lamp(over(c, 1.0 * s.z) + Vector3(0, 0, 0.9), Color(0.4, 1.0, 0.88), 0.0, 4.0 + s.z * 2.6)
		ease_to(l, ^"light_energy", 1.6 + s.z * 1.5, 0.3)
		l.set_meta(&"cap", true)
		dust(over(c, 0.1), 8 if not last else 40, Vector3(0.5, 0.05, 0.4) * s.z)
		shock(c, 1.8 * s.z, TEAL, 0.5)
		bits(over(c, 1.6 * s.z), int(24 * s.z), Color(0.7, 2.4, 2.0), 1.9, {"box": Vector3(0.8, 0.1, 0.7) * s.z, "g": 0.35, "slow": 0.4, "fast": 2.2, "spread": 80.0, "damp": 1.0, "vary": 0.05})
		shake(0.9 if last else 0.22)
		await wait(0.13)
	await wait(0.35)
	# they breathe out together
	for i: int in caps.size():
		var k: float = spots[i].z
		var t: Tween = create_tween()
		t.tween_property(caps[i], ^"scale", Vector3(1.25, 0.72, 1.25) * k, 0.22).set_trans(Tween.TRANS_SINE)
		t.tween_property(caps[i], ^"scale", Vector3(0.88, 1.18, 0.88) * k, 0.1).set_trans(Tween.TRANS_QUAD)
		t.tween_property(caps[i], ^"scale", Vector3.ONE * k, 0.25).set_trans(Tween.TRANS_SINE)
	await wait(0.27)
	shake(0.7)
	pulse = 2.0
	strike(to, 110.0)
	shock(to, 8.5, TEAL * 1.6, 0.8)
	for i: int in caps.size():
		bits(caps[i].position + Vector3(0, 1.7 * spots[i].z, 0), int(46 * spots[i].z), Color(0.8, 2.8, 2.3), 2.6, {"box": Vector3(0.9, 0.2, 0.8) * spots[i].z, "g": 0.5, "slow": 0.8, "fast": 4.0,
			"spread": 75.0, "damp": 1.3, "vary": 0.07})
	run(pool, &"there", 1.0, 0.0, 1.8)
	await wait(0.9)
	held = false
	dim_to = 1.0
	for n: Node in get_children():
		if n is OmniLight3D and n.has_meta(&"cap"):
			ease_to(n, ^"light_energy", 0.0, 0.9)
	for c: MeshInstance3D in caps:
		melt(c, 0.8, rng.randf() * 0.4)
	ease_to(self, ^"zoom", 0.0, 1.2)
	await wait(1.7)
