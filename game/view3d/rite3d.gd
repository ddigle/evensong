class_name Rite3D
extends Node3D
## View only: a purification as light. While someone channels, a circle of gold letters closes round them (as much of it as the rite is done, as
## wide as what it will cleanse); then a wave of light runs over the cleansed ground and motes rise off it. Holy water: the wave alone. Told by
## PurifyView, whose own lines and smears are not drawn meanwhile, so every player of a session sees it. Tiles that wait for a raised altar's
## ring (PurifyView.wait_for) get no wave: that ring is theirs.

## PROVISIONAL (by eye): how long the wave runs (s), how many motes a tile sends up, at most how many, how strong its light is.
const WAVE_SEC: float = 0.7
const MOTES: int = 3
const MOST_MOTES: int = 96
const LIGHT: float = 3.0
const OVER: float = 0.05  # units over the floor
## A guest's tiles come one message each, and the word that they are a raised altar's (wait_for) after them: a patch waits this many ticks for the
## rest of it. PROVISIONAL.
const HOLD_TICKS: int = 4
## No rite cleanses more tiles across than this (the one beside a stopped source, Purify.channel_reach); what is wider than RAISED_FROM is a raised
## altar's (19 across at its first tier).
const WIDEST: int = Config.PURIFY_SEAL_RADIUS_TILES * 2 + 1
const RAISED_FROM: int = 18
const STEP: float = 4.0  # px between a sheet's points
const HUE: Color = Color(1.0, 0.8, 0.42)

## The tiles of one purification.
class Patch:
	extends RefCounted
	var tiles: Rect2i
	var flashes: Array[PurifyView.Flash] = []

	## All of it has been told: nothing came for a while, or it has been put off (age < 0).
	func quiet() -> bool:
		return flashes[-1].age >= HOLD_TICKS or flashes[0].age < 0


var ground: Ground3D
var circles: Array[MeshInstance3D] = []
var waves: int = 0  # how many began (tests)
## The tiles just told to wait for a raised altar's ring, and how long (s): what grows there comes up after it (Decor3D.hold).
var held: Dictionary[Vector2i, float] = {}
var _put_off: Dictionary[PurifyView.Flash, bool] = {}
var _view: PurifyView
var _seen: Dictionary[PurifyView.Flash, bool] = {}
var _patches: Array[Patch] = []
static var _mat: ShaderMaterial
static var _motes: Dictionary[Color, ParticleProcessMaterial] = {}
static var _mote: QuadMesh


func _init() -> void:
	name = &"Rite3D"


func setup(view: PurifyView, p_ground: Ground3D) -> void:
	_view = view
	ground = p_ground
	_view.drawn = false
	for f: PurifyView.Flash in _view.flashes:  # of before this map was shown
		_seen[f] = true


func leave() -> void:
	if is_instance_valid(_view):
		_view.drawn = true


func follow() -> void:
	var now: Dictionary[PurifyView.Flash, bool] = {}
	held.clear()
	for f: PurifyView.Flash in _put_off.keys():
		if f.age >= 0:
			_put_off.erase(f)
	for f: PurifyView.Flash in _view.flashes:
		if f.age < 0 and not _put_off.has(f):
			_put_off[f] = true
			held[f.cell] = -f.age / float(Config.NET_TICK_RATE)
		if not _seen.has(f) and f.age >= 0:
			_gather(f)
		now[f] = true
	_seen = now
	while circles.size() < _view.channels.size():
		circles.append(_mark(0.0))
	for i: int in circles.size():
		if i >= _view.channels.size():
			circles[i].visible = circles[i].visible and not _patches.is_empty()  # until its wave runs out
		else:
			circles[i].visible = true
			var c: PurifyView.Channel = _view.channels[i]
			var done: float = float(c.ticks) / Config.PURIFY_CHANNEL_TICKS
			_lay(circles[i], (Vector2(c.centre) + Vector2(0.5, 0.5)) * Config.TILE, (c.reach + 0.5) * Config.TILE)
			circles[i].set_instance_shader_parameter(&"grow", done)
			circles[i].set_instance_shader_parameter(&"turn", c.ticks / 60.0 * 0.03)
	for i: int in range(_patches.size() - 1, -1, -1):
		if _patches[i].quiet():
			var p: Patch = _patches.pop_at(i)
			if maxi(p.tiles.size.x, p.tiles.size.y) <= RAISED_FROM and p.flashes[0].age >= 0:
				_wave(Rect2(p.tiles.position * Config.TILE, p.tiles.size * Config.TILE), p.flashes.size())


func _gather(f: PurifyView.Flash) -> void:
	for p: Patch in _patches:
		var both: Rect2i = p.tiles.expand(f.cell).expand(f.cell + Vector2i.ONE)
		if p.tiles.grow(1).has_point(f.cell) or (both.size.x <= WIDEST and both.size.y <= WIDEST):
			p.tiles = both
			p.flashes.append(f)
			return
	var one: Patch = Patch.new()
	one.tiles = Rect2i(f.cell, Vector2i.ONE)
	one.flashes.append(f)
	_patches.append(one)


## Makes what the first rite would make (Debris3D.ready_all).
func ready_all() -> void:
	for hue: Color in [HUE, Fall3D.FIRE, Fall3D.TAINT] as Array[Color]:
		if not _motes.has(hue):
			_make(hue)
	if _mat == null:
		_mark(0.0).queue_free()


func _wave(box: Rect2, tiles: int) -> void:
	waves += 1
	wave(box.get_center(), maxf(box.size.x, box.size.y) * 0.5 + 6.0, WAVE_SEC, HUE, LIGHT, 0.45)
	motes(box, mini(tiles * MOTES, MOST_MOTES), HUE)


## A wave of `hue` that runs `reach` px over the ground from world px `at`, with its light (none: `light` 0).
func wave(at: Vector2, reach: float, sec: float, hue: Color, light: float, flash: float = 0.0) -> void:
	var m: MeshInstance3D = _mark(1.0)
	_lay(m, at, reach)
	m.set_instance_shader_parameter(&"flash", flash)
	m.set_instance_shader_parameter(&"hue", Vector3(hue.r, hue.g * 0.95, hue.b * 0.7) * (1.0 if flash == 0.0 else 1.45))
	var t: Tween = m.create_tween()
	t.tween_method(func(k: float) -> void: m.set_instance_shader_parameter(&"grow", k), 0.0, 1.0, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_method(func(k: float) -> void: m.set_instance_shader_parameter(&"there", k), 1.0, 0.0, sec * 0.5).set_delay(sec * 0.5)
	t.tween_callback(m.queue_free)
	if light <= 0.0:
		return
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = hue
	l.light_energy = light
	l.omni_range = 7.0
	l.position = Vector3(0.0, 2.2, 0.0)
	l.add_to_group(View3D.DEEDS)
	m.add_child(l)
	m.create_tween().tween_property(l, ^"light_energy", 0.0, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## `n` motes of `hue` that rise off the ground of `box` (world px).
func motes(box: Rect2, n: int, hue: Color) -> void:
	if not _motes.has(hue):
		_make(hue)
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = n
	p.lifetime = 1.6
	p.one_shot = true
	p.explosiveness = 0.6
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.process_material = _motes[hue]
	p.draw_pass_1 = _mote
	# the material is every wave's: how wide it comes up is the node's own
	p.scale = Vector3(box.size.x * 0.42 * Ground3D.PX, 1.0, box.size.y * 0.42 / Ground3D.A * Ground3D.PX)
	p.position = ground.at(box.get_center())
	add_child(p)
	p.finished.connect(p.queue_free)
	p.restart()


func _mark(wave: float) -> MeshInstance3D:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = View3D.shader("res://view3d/rite.gdshader")
	var n: MeshInstance3D = MeshInstance3D.new()
	n.material_override = _mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_instance_shader_parameter(&"wave", wave)
	add_child(n)
	return n


func _lay(n: MeshInstance3D, at: Vector2, reach: float) -> void:
	if n.mesh != null and n.get_instance_shader_parameter(&"mid") == at and n.get_instance_shader_parameter(&"reach") == reach:
		return
	n.mesh = _sheet(at, reach * 1.05)
	n.position = ground.at(at) + Vector3(0.0, OVER, 0.0)
	n.set_instance_shader_parameter(&"mid", at)
	n.set_instance_shader_parameter(&"reach", reach)


## A sheet over the ground round world px `at`, as high as the ground is everywhere (the village's banks).
func _sheet(at: Vector2, reach: float) -> ArrayMesh:
	var middle: Vector3 = ground.at(at)
	var side: int = ceili(reach * 2.0 / STEP) + 1
	var verts: PackedVector3Array = PackedVector3Array()
	var tris: PackedInt32Array = PackedInt32Array()
	for y: int in side:
		for x: int in side:
			verts.append(ground.at(at + Vector2(x, y) * reach * 2.0 / (side - 1) - Vector2(reach, reach)) - middle)
			if x > 0 and y > 0:
				var i: int = y * side + x
				tris.append_array(PackedInt32Array([i - side - 1, i - side, i, i - side - 1, i, i - 1]))
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_INDEX] = tris
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _make(hue: Color) -> void:
	var p: GPUParticles3D = View3D._specks(8, 1.6, 1.3 * Ground3D.PX, Color(hue.r * 2.2, hue.g * 2.0, hue.b * 1.7))
	var m: ParticleProcessMaterial = p.process_material as ParticleProcessMaterial
	_motes[hue] = m
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(1.0, 0.1, 1.0)
	m.direction = Vector3.UP
	m.spread = 12.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.6
	m.gravity = Vector3(0.15, 0.3, 0.0)
	_mote = p.draw_pass_1 as QuadMesh
	p.free()
