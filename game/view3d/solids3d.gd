class_name Solids3D
extends Node3D
## R96 (view only): the solid models as meshes. It mirrors SolidStage's list (the houses, trees, the altar and its fires: whatever is `make`d or
## `dress`ed there), so a plot going up, a tree coming down or the altar carried off show here by themselves. The meshes are baked by
## assets/concept/04-env/oak-village/src/mesh3d.py under the names SolidArt has (solids.*, R106: near.*), and by hd2d-dungeon/src/bake.py (dungeon.*: the
## bodies Cards3D gives a dungeon's pillars, shrine and way out; what Relics3D and Cave3D put on its floor and in its walls) and hd2d-props/src/bake.py (props.*: the bodies of what is placed or found).

const DIR: String = "res://art/hd2d/"
## The same trees under the river village's leaves, 32 dots to a tile as there, for the open land round it (crowned). They go with the village's art (no
## part of the repository): a build without it, and every other world, has the old crowns, which go with the old meadow.
const CROWNS: String = "res://art/river_village/town/crowns"
const TURNED: Color = Color(0.72, 0.36, 0.1)  # the leaves of the old crowns (light, not a colour's number)
## Whose leaves are a clear green (red under green), beside gold, straw and pale stone, which the river village's green (Town3D.LEAF) turned to a sour one.
const GREENS: Array[String] = ["props", "dungeon"]
## Behind the key of a model made for the look whose picture is of whole dots, which stands there in the other's place (hd2d-props/src/benches.py).
const OF_DOTS: String = "_ma"
## Lying on the water or over it: they keep to height 0, not to the ground under them.
const AFLOAT: Array[StringName] = [&"jetty", &"boat"]
## No shadow of their own: small, or flames.
const SHADELESS: Array[StringName] = [&"flame", &"cat", &"hen_a", &"hen_b", &"hen_c", &"hen_d"]
## A felled tree (its stump is there at once): it goes over away from whoever felled it, lies, and is gone. PROVISIONAL (by eye): seconds.
const FALL_TIME: float = 0.95
const LIE_TIME: float = 0.55
const GONE_TIME: float = 0.6
## PROVISIONAL (by eye, three ways side by side): through a camera of whole dots it then goes down into the ground, and no faster at first than one sees: thinned out it was a net
## of dots on the grass, and cut away from its top or along it a torn rag.
const SINKS: float = 1.6
## PROVISIONAL (by eye): what stands so near to where a crown lies is hidden by it, in px of the picture's ground: to either side, behind, before.
const CROWN_HIDES: Vector3 = Vector3(26.0, 64.0, 6.0)
## PROVISIONAL (by eye): how high over the ground the middle of a fallen crown comes to lie there, in parts of how wide it is.
const CROWN_LIES: float = 0.27
## How long a tree burns (the fire dust, R89). PROVISIONAL (by eye): seconds.
const BURN_TIME: float = 1.5
## How fast the mill's sails turn when no wind blows and when it blows its most (radians a second). PROVISIONAL (by eye).
const SAIL_SPEED: float = 0.5
const SAIL_GALE: float = 1.8
## The way the mill's sails face (degrees; layout.HOUSES["mill"]).
const SAILS_TURN: float = 12.0
## The village's bell tower (● R126) by its stage: the plot staked out, dug, the frame up, under its roof, done (belfry.py). Its foot is the plot's middle.
const TOWERS: Array[StringName] = [&"belfry_0", &"belfry_1", &"belfry_2", &"belfry_3", &"belfry_4"]
## The bell of the last: a model of its own round the point it swings from, which is so far from the tower's foot (SolidStage.Seen.hang; belfry.py HANGS, turned,
## its depth as the map has it).
const BELL: StringName = &"belfry_bell"
const BELL_AT: Vector3 = Vector3(-2.2, -1.2, 68.5)
## How far a stroke swings it (radians), how fast it goes to and fro (radians of its round a second), and how soon it is still (a second). PROVISIONAL (by eye).
const BELL_SWING: float = 0.44
const BELL_PACE: float = 4.4
const BELL_REST: float = 1.4
## The way the tower faces (degrees; belfry.py TURN).
const BELL_TURN: float = 9.0

static var _meshes: Dictionary[String, ArrayMesh] = {}  # by file and key
static var _info: Dictionary[String, Dictionary] = {}  # by file
static var _bin: Dictionary[String, PackedByteArray] = {}
static var _mat: Dictionary[String, ShaderMaterial] = {}
static var _read_out: Dictionary[String, Image] = {}
## Whether the trees wear CROWNS: a dungeon's go by the land over it.
static var crowned: bool = false

var ground: Ground3D
var stage: SolidStage
var shown: Dictionary[SolidStage.Seen, MeshInstance3D] = {}
## Where what hangs on a solid is in 3D, by its node (SolidStage.Seen.hung): fires, sails, lamps, smoke.
var lifts: Dictionary[Node2D, Vector3] = {}
## Tells where the players on this map are (world px; Cards3D.players).
var players: Callable = Callable()
## The same of its foes (Cards3D.foes_at).
var foes: Callable = Callable()
## Tells whether something else draws a solid now (Town3D the altar in its place).
var aside: Callable = Callable()
var falling: Array[Falling] = []
var burning: Array[Burning] = []
## A plot's pieces while the village grows (VillageView._rise): out of the ground, by where each will stand.
var rising: Dictionary[SolidStage.Seen, Vector3] = {}
var _deep: Dictionary[SolidStage.Seen, float] = {}  # how far under it each starts
var _bears: Dictionary[Node2D, SolidStage.Seen] = {}  # what each hung node hangs on
## Tells whether the ground at a foot (world px) is burnt.
var burnt: Callable = Callable()
var _rev: int = -1
var _turn: int = 0
var _list: Array[SolidStage.Seen] = []
var _sprites: Dictionary[int, bool] = {}
var _spinning: Array[MeshInstance3D] = []
var _bells: Dictionary[SolidStage.Seen, Vector2] = {}  # those that swing: how far they lean now, and how fast that changes (radians, a second)
## How much wind there is (0..1; View3D's sky, which comes up and goes slowly): the sails go by it.
var wind: float = 0.0
var _fires: Array[MeshInstance3D] = []


class Falling:
	var mesh: MeshInstance3D
	var axis: Vector3
	var at: Basis
	var age: float = 0.0
	var to: float  # radians: till its crown lies on the ground
	var top: Vector3  # where its crown comes to lie
	var leaf: Color
	var down: bool = false
	var foot: Vector3
	var hinge: Vector3  # from there: what it goes over on (through a camera of whole dots the rim of its stump; else its foot)
	var deep: float = -1.0  # how deep it goes when it has lain (under 0: not yet)


class Burning:
	var mesh: MeshInstance3D
	var fire: ShaderMaterial
	var embers: GPUParticles3D
	var light: OmniLight3D
	var top: float
	var age: float = 0.0


static func info(file: String = "solids") -> Dictionary:
	if not _info.has(file):
		var j: JSON = load(_path(file) + ".json") as JSON
		_info[file] = j.data
		_bin[file] = FileAccess.get_file_as_bytes(_path(file) + ".bin").decompress(Village.num(_info[file]["bytes"]), FileAccess.COMPRESSION_GZIP)
	return _info[file]


static func material(file: String = "solids") -> ShaderMaterial:
	if not _mat.has(file):
		_mat[file] = ShaderMaterial.new()
		_mat[file].shader = View3D.shader("res://view3d/solid.gdshader")
		_mat[file].set_shader_parameter(&"reddest", 1.0 if file in GREENS else 2.0)
		wear(_mat[file], sheet(file))
	return _mat[file]


## What the models of `file` are drawn with: through a camera of whole dots the same atlas in dots as small as those (hd2d-dungeon/src/finer.py), if there is one.
static func sheet(file: String = "solids") -> Texture2D:
	var fine: String = _path(file) + "_fine.png"
	return load(fine if MapCam.now.dotted and ResourceLoader.exists(fine) else _path(file) + ".png") as Texture2D


## As the camera changes (MapCam.use): what was made for another map stays, and takes the sheet of this one's.
static func dress() -> void:
	for file: String in _mat:
		wear(_mat[file], sheet(file))


## Material `m` (solid.gdshader's or ghost.gdshader's) shows `tex`.
static func wear(m: ShaderMaterial, tex: Texture2D) -> void:
	m.set_shader_parameter(&"atlas", tex)
	m.set_shader_parameter(&"fine", 4.0 if "_fine" in tex.resource_path else 1.0)


## The picture tree `key`'s model is drawn with, to be read.
static func picture_of(key: StringName) -> Image:
	var file: String = _tree_file() if key.begins_with("tree_") else "solids"
	if not _read_out.has(file):
		_read_out[file] = (load(_path(file) + ".png") as Texture2D).get_image()
		if _read_out[file].is_compressed():
			_read_out[file].decompress()
	return _read_out[file]


## For the land round a village of `kind`, before a map's solids are built.
static func crown(kind: int) -> void:
	crowned = Town3D.is_drawn(kind) and ResourceLoader.exists(CROWNS + ".json") and ResourceLoader.exists(CROWNS + ".png") and FileAccess.file_exists(CROWNS + ".bin")


static func _tree_file() -> String:
	return "crowns" if crowned else "solids"


static func _path(file: String) -> String:
	return CROWNS if file == "crowns" else FixtureView.WAY3 if file == "way3" else DIR + file


## The mesh of solid `key` (null: it has none; the tower is part of the chapel's), in the look of whole dots the one made for it (OF_DOTS).
static func mesh(key: StringName, file: String = "solids") -> ArrayMesh:
	if file == "solids" and key.begins_with(SolidArt.NEAR):
		file = "near"
	elif file == "solids" and key.begins_with("tree_"):
		file = _tree_file()
	var all: Dictionary = info(file)["meshes"]
	if MapCam.now.dotted and all.has(key + OF_DOTS):
		key = key + OF_DOTS
	var id: String = file + "/" + key
	if not _meshes.has(id):
		var e: Dictionary = all.get(String(key), {})
		_meshes[id] = _read(e, file) if not e.is_empty() else null
	return _meshes[id]


## Mesh `key` without what burns on it: where the picture is of whole dots its fire is Flames3D's (Cards3D.FIRES), not a cone of the model's own px.
static func cold(key: StringName, file: String) -> ArrayMesh:
	var id: String = "%s/%s cold" % [file, key]
	if not _meshes.has(id):
		var e: Dictionary = info(file)["meshes"][String(key)]
		_meshes[id] = _read(e, file, true)
	return _meshes[id]


static func _read(e: Dictionary, file: String, burnt_out: bool = false) -> ArrayMesh:
	var bin: PackedByteArray = _bin[file]
	var at: int = Village.num(e["at"])
	var n: int = Village.num(e["verts"])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = bin.slice(at, at + n * 12).to_vector3_array()
	at += n * 12
	arr[Mesh.ARRAY_NORMAL] = bin.slice(at, at + n * 12).to_vector3_array()
	at += n * 12
	arr[Mesh.ARRAY_TEX_UV] = bin.slice(at, at + n * 8).to_vector2_array()
	at += n * 8
	arr[Mesh.ARRAY_TEX_UV2] = bin.slice(at, at + n * 8).to_vector2_array()
	at += n * 8
	var col: PackedColorArray = PackedColorArray()
	for v: float in bin.slice(at, at + n * 4).to_float32_array():
		col.append(Color(v, v, v))
	at += n * 4
	arr[Mesh.ARRAY_COLOR] = col
	var index: PackedInt32Array = bin.slice(at, at + Village.num(e["tris"]) * 12).to_int32_array()
	if burnt_out:
		var shines: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
		var left: PackedInt32Array = []
		for i: int in range(0, index.size(), 3):
			if shines[index[i]].y == 0.0:
				left.append_array(index.slice(i, i + 3))
		index = left
	arr[Mesh.ARRAY_INDEX] = index
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, material(file))
	return m


## The heights of the village of `kind` into `g`, its corner on world px `at`.
static func heights_into(g: Ground3D, at: Vector2, kind: int) -> void:
	var file: String = "near" if kind == Village.Kind.NEAR else "solids"
	var h: Dictionary = info(file)["heights"]
	var from: int = Village.num(h["at"])
	var n: int = Village.num(h["w"]) * Village.num(h["h"])
	var px: Array = h["size"]
	g.set_heights(_bin[file].slice(from, from + n * 4).to_float32_array(), Village.num(h["w"]), Village.num(h["h"]), Village.real(h["step"]), Vector2(Village.real(px[0]), Village.real(px[1])), at)


func setup(p_stage: SolidStage, p_ground: Ground3D) -> void:
	stage = p_stage
	ground = p_ground
	_rev = -1
	stage.struck.clear()  # rung with nobody to see it
	for i: int in SolidArt.TREES if MapCam.now.dotted else 0:
		Felled.of(mesh(StringName("tree_%d" % i)), mesh(&"stump"))  # now, not as the first goes over: a model is read back, and the picture waits for that


## Follows the list (at once when it changed) and, a part of it a frame, whether each still shows.
func follow(delta: float) -> void:
	if stage.revision != _rev:
		_rev = stage.revision
		_sync()
	var n: int = mini(_list.size(), 48)
	for k: int in n:
		_turn = (_turn + 1) % _list.size()
		_look(_list[_turn])
	for i: int in range(stage.pushed.size() - 1, -1, -1):
		_look(stage.pushed[i])
		if stage.pushed[i].push == 0.0:
			stage.pushed.remove_at(i)
	_lift()
	_fall(delta)
	_blaze(delta)
	for s: MeshInstance3D in _spinning:
		s.rotate(Vector3(-sin(deg_to_rad(SAILS_TURN)), 0.0, cos(deg_to_rad(SAILS_TURN))), delta * lerpf(SAIL_SPEED, SAIL_GALE, wind))
	_ring(delta)
	var t: float = Time.get_ticks_msec() / 1000.0
	for i: int in _fires.size():
		_fires[i].scale = Vector3(1.0, 1.0 + 0.16 * sin(t * 9.0 + i * 2.3) + 0.08 * sin(t * 23.0 + i), 1.0)


## A struck bell swings to its left and right, less and less. Struck again as it still goes, it goes on the way it was going.
func _ring(delta: float) -> void:
	for e: SolidStage.Seen in stage.struck:
		var was: Vector2 = _bells.get(e, Vector2.ZERO)
		_bells[e] = Vector2(was.x, BELL_SWING * BELL_PACE * (-1.0 if was.y < 0.0 else 1.0))
	stage.struck.clear()
	for e: SolidStage.Seen in _bells.keys():
		var n: MeshInstance3D = shown.get(e, null)
		var now: Vector2 = _bells[e]
		now.y = (now.y - now.x * BELL_PACE * BELL_PACE * delta) * exp(-BELL_REST * delta)
		now.x += now.y * delta
		if n == null or absf(now.x) < 0.004 and absf(now.y) < 0.02:
			now.x = 0.0
			_bells.erase(e)
		else:
			_bells[e] = now
		if n != null:
			n.basis = Basis(Vector3(-sin(deg_to_rad(BELL_TURN)), 0.0, cos(deg_to_rad(BELL_TURN))), now.x)


## How far bell `e` leans now (radians).
func lean(e: SolidStage.Seen) -> float:
	return _bells.get(e, Vector2.ZERO).x if e != null else 0.0


func _sync() -> void:
	var now: Array[SolidStage.Seen] = stage.all()
	var still: Dictionary[SolidStage.Seen, bool] = {}
	lifts.clear()
	_bears.clear()
	for e: SolidStage.Seen in now:
		still[e] = true
		for h: SolidStage.Hung in e.hung:
			if is_instance_valid(h.node):
				_bears[h.node] = e
				lifts[h.node] = ground.rest(e.foot, h.at.z) + Vector3(h.at.x, 0.0, h.at.y / MapCam.OLD.sine) * Ground3D.PX  # within a model: its own depth, not the map's
	for e: SolidStage.Seen in shown.keys():
		if not still.has(e):
			var tree: bool = String(e.spec.what).begins_with("tree_") and shown[e].visible
			if tree and burnt.is_valid() and burnt.call(e.foot):
				_burn(shown[e])
			elif tree and now.any(func(o: SolidStage.Seen) -> bool: return o.spec != null and o.spec.key == &"stump" and o.foot == e.foot):
				_fell(shown[e], e.foot, _leaf(e.spec.what))
			else:
				shown[e].queue_free()
			shown.erase(e)
	_list.clear()
	_sprites.clear()
	_fires.clear()
	_spinning.clear()
	for e: SolidStage.Seen in now:
		if e.spec == null or e.sprite == null or not is_instance_valid(e.sprite):
			continue
		_sprites[e.sprite.get_instance_id()] = true
		var m: ArrayMesh = mesh(e.spec.key)
		if m == null:
			continue
		if not shown.has(e):
			var n: MeshInstance3D = MeshInstance3D.new()
			n.mesh = m
			if SHADELESS.has(e.spec.what):
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif String(e.spec.key).begins_with("tree_"):
				n.set_instance_shader_parameter(&"tree_tall", m.get_aabb().end.y)
			elif e.spec.key == &"stump":
				n.set_instance_shader_parameter(&"tree_tall", -1.0)
			elif String(e.spec.key).begins_with("altar"):
				n.layers = 2  # its own light throws no shadow of it (View3D's altar lamp)
			add_child(n)
			shown[e] = n
			if e.spec.what == &"jetty":
				var box: AABB = m.get_aabb().grow(-0.1)  # its posts stand a little wider than its planks
				var planks: Rect2 = Rect2(e.foot + Ground3D.px_of(box.position), Ground3D.px_of(box.size))
				planks = planks.grow_individual(0, 4, 0, 4)  # his feet may stand that far over their edge
				if not ground.decks.has(planks):
					ground.decks.append(planks)
		var at: Vector3 = lifts.get(e.sprite, ground.rest(e.foot))
		shown[e].position = at * Vector3(1, 0, 1) if AFLOAT.has(e.spec.what) else at
		shown[e].remove_meta(&"push")
		if rising.has(e):
			rising[e] = shown[e].position
		_list.append(e)
		if e.spec.what == &"flame":
			_fires.append(shown[e])
		elif e.spec.what == &"sails":
			_spinning.append(shown[e])
		_look(e)


func _look(e: SolidStage.Seen) -> void:
	var n: MeshInstance3D = shown.get(e, null)
	if n == null or not is_instance_valid(e.sprite):
		return
	var there: bool = e.sprite.is_visible_in_tree()
	var on: bool = there and not (aside.is_valid() and aside.call(e))
	if n.visible != on:
		n.visible = on
	if e.sprite.modulate.a != n.get_meta(&"thin", 1.0):
		n.set_meta(&"thin", e.sprite.modulate.a)
		n.set_instance_shader_parameter(&"thin", e.sprite.modulate.a)
	if e.push != n.get_meta(&"push", 0.0):
		n.position.x += (e.push - n.get_meta(&"push", 0.0)) * Ground3D.PX
		n.set_meta(&"push", e.push)
	if e.sprite.self_modulate.a < 1.0 and there and not rising.has(e):  # one kept aside too: what is drawn in its place goes by it (Tower3D)
		rising[e] = n.position


func _lift() -> void:
	for e: SolidStage.Seen in rising.keys():
		var n: MeshInstance3D = shown.get(e, null)
		if n == null or not is_instance_valid(e.sprite):
			rising.erase(e)
			_deep.erase(e)
			continue
		var a: float = e.sprite.self_modulate.a
		if a >= 1.0:
			n.position = rising[e]
			rising.erase(e)
			_deep.erase(e)
			continue
		if not _deep.has(e):
			_deep[e] = _depth(e)
		n.position = rising[e] + Vector3(sin(a * 90.0) * 0.03 * (1.0 - a), -_deep[e] * pow(1.0 - a, 1.6), 0.0)


## How deep `e` starts: under the ground with all that is one with it (on the same foot, or hung on it: a house and its ivy, the mill and its sails).
func _depth(e: SolidStage.Seen) -> float:
	var foot: Vector2 = _bears[e.sprite].foot if _bears.has(e.sprite) else e.foot
	var floor_y: float = ground.bed(foot)
	var out: float = 0.0
	for o: SolidStage.Seen in shown:
		if not is_instance_valid(o.sprite) or not o.sprite.is_visible_in_tree():
			continue
		if (_bears[o.sprite].foot if _bears.has(o.sprite) else o.foot) == foot:
			var home: Vector3 = rising.get(o, shown[o].position)
			out = maxf(out, home.y + shown[o].mesh.get_aabb().end.y - floor_y)
	return out + 0.1


## A tree that goes for good is whole again, if it had given way to a foe behind it: its stump alone went over, or burnt under embers from a crown that was not there.
func _whole(m: MeshInstance3D) -> void:
	if MapCam.now.dotted:
		m.set_instance_shader_parameter(&"thin", 1.0)


## Which way a tree on `foot` goes over that somebody at `who` felled: away from him, and across the picture, not at it; of those ways the one on which its crown, so
## many px off (`far`), comes to lie before the fewest of `them`.
static func goes(foot: Vector2, who: Vector2, far: float = 0.0, them: Array[Vector2] = []) -> Vector3:
	var away: Vector2 = MapCam.now.in_picture(foot - who)
	var own: float = clampf(away.y / maxf(absf(away.x), 1.0), -0.6, 0.6)
	var best: Vector3 = Vector3.ZERO
	var fewest: int = them.size() + 1
	for down: float in [own, 0.0, -0.6, 0.6] as Array[float]:
		var way: Vector2 = Vector2(-1.0 if away.x < 0.0 else 1.0, down).normalized()
		if down != own and way.dot(away) < 0.0:  # to his own side of it
			continue
		var hidden: int = 0
		for p: Vector2 in them:
			var off: Vector2 = MapCam.now.in_picture(p - foot) - way * far
			hidden += int(absf(off.x) < CROWN_HIDES.x and off.y > -CROWN_HIDES.y and off.y < CROWN_HIDES.z)
		if hidden < fewest:
			fewest = hidden
			best = MapCam.now.turned(Vector3(way.x, 0.0, way.y))
	return best


func _fell(m: MeshInstance3D, foot: Vector2, leaf: Color) -> void:
	_whole(m)
	var f: Falling = Falling.new()
	f.mesh = m
	f.leaf = leaf
	f.at = m.basis
	f.foot = m.position
	var who: Vector2 = foot + Vector2.LEFT
	var near: float = INF
	for p: Vector2 in (players.call() if players.is_valid() else []):  # the nearest one felled it: nobody tells
		if foot.distance_to(p) < near:
			near = foot.distance_to(p)
			who = p
	var box: AABB = m.get_aabb()
	var far: float = box.end.y * 0.62
	var them: Array[Vector2] = []
	if MapCam.now.dotted and foes.is_valid():
		them = foes.call()
	var to: Vector3 = goes(foot, who, far / Ground3D.PX, them)
	f.axis = Vector3.UP.cross(to)
	f.to = PI / 2.0 - atan2(box.size.x * 0.36, far)
	if MapCam.now.dotted:
		var cut: Felled = Felled.of(m.mesh, mesh(&"stump"))
		m.mesh = cut.mesh
		f.hinge = Vector3(0.0, cut.high, Felled.STEM) + to * cut.half
		f.to = acos(clampf((box.size.x * CROWN_LIES - cut.high) / (far - cut.high), 0.0, 0.9))
	f.top = m.position + to * far + Vector3(0.0, 0.8, 0.0)
	falling.append(f)


func _fall(delta: float) -> void:
	for i: int in range(falling.size() - 1, -1, -1):
		var f: Falling = falling[i]
		f.age += delta
		var k: float = f.age / FALL_TIME
		var turn: float = pow(k, 2.4) if k < 1.0 else 1.0 - 0.05 * maxf(sin((k - 1.0) * 9.0), 0.0) * exp(-(k - 1.0) * 6.0)  # it springs once
		var over: Basis = Basis(f.axis, f.to * turn)
		f.mesh.basis = over * f.at
		f.mesh.position = f.foot + f.hinge - over * f.hinge
		if k >= 1.0 and not f.down:
			f.down = true
			var leaves: GPUParticles3D = burst(lerpf(1.0, 0.3, View3D.live._hour) if View3D.live != null else 1.0, f.leaf)
			add_child(leaves)
			leaves.position = f.top
			leaves.finished.connect(leaves.queue_free)
			leaves.restart()
		var left: float = 1.0 - (f.age - FALL_TIME - LIE_TIME) / GONE_TIME
		if left < 1.0 and MapCam.now.dotted:
			if f.deep < 0.0:
				f.deep = (f.mesh.transform * f.mesh.get_aabb()).end.y - f.foot.y + 0.1
			f.mesh.position.y -= f.deep * pow(1.0 - maxf(left, 0.0), SINKS)
		elif left < 1.0:
			f.mesh.set_instance_shader_parameter(&"risen", maxf(left, 0.0))
		if left <= 0.0:
			f.mesh.queue_free()
			falling.remove_at(i)


func _burn(m: MeshInstance3D) -> void:
	_whole(m)
	var b: Burning = Burning.new()
	b.mesh = m
	b.top = m.get_aabb().end.y
	b.fire = ShaderMaterial.new()
	b.fire.shader = View3D.shader("res://view3d/burning.gdshader")
	b.fire.set_shader_parameter(&"atlas", (m.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter(&"atlas"))
	b.fire.set_shader_parameter(&"top", b.top)
	m.material_override = b.fire
	b.embers = View3D._specks(80, 1.1, 0.1, Color(2.2, 0.6, 0.1, 1.0), View3D.Bit.SPARK)
	b.embers.explosiveness = 0.0
	var p: ParticleProcessMaterial = b.embers.process_material as ParticleProcessMaterial
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.0, 0.25, 0.7)
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0.4, 0.9, 0.0)
	add_child(b.embers)
	b.light = OmniLight3D.new()
	b.light.light_color = Color(1.0, 0.5, 0.18)
	b.light.omni_range = 7.0
	b.light.light_energy = 0.0
	b.light.add_to_group(View3D.DEEDS)
	add_child(b.light)
	burning.append(b)
	_blaze(0.0)


func _blaze(delta: float) -> void:
	for i: int in range(burning.size() - 1, -1, -1):
		var b: Burning = burning[i]
		b.age += delta
		var k: float = b.age / BURN_TIME
		b.fire.set_shader_parameter(&"gone", minf(k, 1.0))
		var at: Vector3 = b.mesh.position + Vector3(0.0, maxf(b.top * (1.0 - k), 0.1), 0.0)
		b.embers.position = at
		b.light.position = at + Vector3(0.0, 0.5, 1.0)
		b.light.light_energy = 3.0 * sin(PI * clampf(k, 0.0, 1.0)) * (0.85 + 0.15 * sin(b.age * 31.0))
		if k >= 1.0:
			b.mesh.queue_free()
			b.light.queue_free()
			b.embers.emitting = false
			get_tree().create_timer(b.embers.lifetime).timeout.connect(b.embers.queue_free)
			burning.remove_at(i)


## The colour of the leaves of tree `key`.
static func _leaf(key: StringName) -> Color:
	var all: Dictionary = info(_tree_file())["meshes"]
	var its: Dictionary = all.get(String(key), {})
	return Color(str(its["leaf"])).srgb_to_linear() if its.has("leaf") else TURNED


## The leaves a crown throws up when it comes down, `dim` as bright as by day.
static func burst(dim: float, leaf: Color = TURNED) -> GPUParticles3D:
	if MapCam.now.dotted:
		dim = 1.0  # they are lit as what else is there
	var p: GPUParticles3D = View3D._specks(70, 1.7, 0.12, leaf * Color(dim, dim, dim), View3D.Bit.LEAF)
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.95
	var m: ParticleProcessMaterial = p.process_material as ParticleProcessMaterial
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(1.6, 0.3, 1.2)
	m.direction = Vector3.UP
	m.spread = 65.0
	m.initial_velocity_min = 1.2
	m.initial_velocity_max = 3.4
	m.gravity = Vector3(0.0, -3.2, 0.0)
	return p


## Whether `n` (a child of the entities) is one of the solids, or only holds one.
func draws(n: Node) -> bool:
	for s: Node in [n, n.get_child(0) if n.get_child_count() > 0 else null] as Array[Node]:
		if s is Sprite2D and _sprites.has(s.get_instance_id()):
			return true
	return false
