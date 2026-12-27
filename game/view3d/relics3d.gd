class_name Relics3D
extends Node3D
## R100 (view only): what lies on the first dungeon's floor (DecorView's cave pictures: stones, ash, bones, shards) as solids (dungeon.*), each turned
## by its tile. In the flat game's canvas they are not drawn (Flat3D.NOWHERE). The grave slabs keep their picture, for a boss's warnings run over them:
## the floor itself is raised where a slab lies, each px of it still seen where the flat game has it.

## By DecorView.cave_textures (the graves come after them), and how far each may turn (degrees): a skull looks toward the camera.
const KEYS: Array[StringName] = [&"relic_pebbles", &"relic_flags", &"relic_boulders", &"relic_rubble", &"relic_ashes", &"relic_thigh", &"relic_fingers",
	&"relic_spine", &"relic_jaw", &"relic_shards", &"relic_ossuary", &"relic_beast"]
const TURNS: PackedFloat32Array = [180.0, 180.0, 180.0, 180.0, 180.0, 180.0, 180.0, 180.0, 180.0, 180.0, 50.0, 50.0]
## The two slabs in their pictures' px. A piece: its top's outline, the sunk panel in it (as many corners), how high it lies (px at the corner,
## more a px right, more a px down): the second slab broke, and its halves sank. PROVISIONAL (by eye).
const SLABS: Array[Array] = [
	[[[Vector2(1, 0), Vector2(11, 0), Vector2(12, 1), Vector2(12, 20), Vector2(11, 21), Vector2(1, 21), Vector2(0, 20), Vector2(0, 1)],
		[Vector2(3, 3), Vector2(9, 3), Vector2(9, 3), Vector2(9, 20), Vector2(9, 20), Vector2(3, 20), Vector2(3, 20), Vector2(3, 3)], Vector3(2.6, 0.0, 0.0)]],
	[[[Vector2(1, 0), Vector2(12, 0), Vector2(12, 8), Vector2(0, 13)], [Vector2(3, 3), Vector2(9, 3), Vector2(9, 9.25), Vector2(3, 11.75)], Vector3(3.0, -0.04, -0.13)],
		[[Vector2(0, 13), Vector2(12, 8), Vector2(12, 17), Vector2(8, 21), Vector2(0, 21)],
			[Vector2(3, 11.75), Vector2(9, 9.25), Vector2(9, 16), Vector2(6.5, 19), Vector2(3, 19)], Vector3(3.6, 0.03, -0.08)]],
]
const PANEL: float = 0.7

var view: DecorView
var _drawn: Material
var _rev: int = 0
var _all: Dictionary[Vector2i, Node3D] = {}  # by DecorView's square
static var _of: Dictionary[Texture2D, int] = {}
static var _reach: PackedFloat32Array = []  # px, by KEYS


func _init() -> void:
	name = &"Relics3D"


## `drawn`: the floor's material (UV in the flat game's px).
func setup(p_view: DecorView, drawn: Material) -> void:
	view = p_view
	_drawn = drawn
	if _of.is_empty():
		for t: AtlasTexture in DecorView.cave_textures():
			_of[t] = _of.size()
		for k: StringName in KEYS:
			var far: float = 0.0
			var points: PackedVector3Array = Solids3D.mesh(k, "dungeon").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for p: Vector3 in points:
				far = maxf(far, Vector2(p.x, p.z).length())
			_reach.append(far / Ground3D.PX)
	follow()


func leave() -> void:
	if is_instance_valid(view):
		for s: Sprite2D in view.sprites.values():
			s.visibility_layer = 1


func follow() -> void:
	if view.revision == _rev:
		return
	for k: Vector2i in view.changed:
		if view.changed[k] > _rev:
			_show(k)
	_rev = view.revision


## Square `k` as it is now. Each thing is a mesh of its own: the Mobile renderer gives a mesh the light of eight lamps at most.
func _show(k: Vector2i) -> void:
	if _all.has(k):
		_all[k].free()
	var all: Node3D = Node3D.new()
	add_child(all)
	_all[k] = all
	for y: int in range(k.y * DecorView.SQUARE, (k.y + 1) * DecorView.SQUARE):
		for x: int in range(k.x * DecorView.SQUARE, (k.x + 1) * DecorView.SQUARE):
			var s: Sprite2D = view.sprites.get(Vector2i(x, y), null)
			if s == null:
				continue
			var i: int = _of[s.texture]
			s.visibility_layer = Flat3D.NOWHERE if i < KEYS.size() else 1
			var n: MeshInstance3D = MeshInstance3D.new()
			if i < KEYS.size():
				n.mesh = Solids3D.mesh(KEYS[i], "dungeon")
				n.set_instance_shader_parameter(&"veils", 0.0)
				var at: Vector2 = place(Vector2i(x, y), s, _reach[i])
				n.position = Cave3D._at(at.x, at.y, 0.0)
				n.rotation.y = deg_to_rad(turn_of(Vector2i(x, y), i, s.flip_h))
				n.scale = MapCam.now.model()
			else:
				n.mesh = _slab(s.position, i - KEYS.size())
			all.add_child(n)


## Where on the ground (world px) the middle of what `s` shows lies: where its picture has it, and turned any way on its own tile.
static func place(c: Vector2i, s: Sprite2D, reach: float) -> Vector2:
	var size: Vector2 = s.texture.get_size()
	var room: Vector2 = Vector2(minf(reach, Config.TILE / 2.0), minf(reach * Ground3D.A, Config.TILE / 2.0))
	var from: Vector2 = Vector2(c * Config.TILE)
	return (s.position + Vector2(size.x / 2.0, size.y - room.y)).clamp(from + room, from + Vector2(Config.TILE, Config.TILE) - room)


static func turn_of(c: Vector2i, i: int, mirrored: bool) -> float:
	var t: float = WangTable.hash01(c.x + 401, c.y + 811)
	return (-t if mirrored else t) * TURNS[i]


func _slab(at: Vector2, look: int) -> ArrayMesh:
	var f: Cave3D.Faces = Cave3D.Faces.new()
	for piece: Array in SLABS[look]:
		var top: PackedVector2Array = piece[0]
		var panel: PackedVector2Array = piece[1]
		var high: Vector3 = piece[2]
		var middle: Vector2 = (panel[0] + panel[panel.size() / 2]) / 2.0
		var low: PackedVector3Array = []
		var src: PackedVector2Array = []
		for p: Vector2 in panel:
			low.append(_seen(at + p, _high(high, p) - PANEL))
			src.append(at + p)
		f.fan(low, src, Vector3.UP)
		for i: int in top.size():
			var a: Vector2 = top[i]
			var b: Vector2 = top[(i + 1) % top.size()]
			var c: Vector2 = panel[(i + 1) % top.size()]
			var d: Vector2 = panel[i]
			var ha: float = _high(high, a)
			var hb: float = _high(high, b)
			f.fan([_seen(at + a, ha), _seen(at + b, hb), _seen(at + c, _high(high, c)), _seen(at + d, _high(high, d))], [at + a, at + b, at + c, at + d], Vector3.UP)
			if c != d:
				var out: Vector2 = middle - (c + d) / 2.0
				f.fan([_seen(at + d, _high(high, d)), _seen(at + c, _high(high, c)), low[(i + 1) % top.size()], low[i]], [at + d, at + c, at + c, at + d], Vector3(out.x, 0.0, out.y))
			var away: Vector2 = (a + b) / 2.0 - middle
			var fall: Vector2 = Vector2(0.0, MapCam.OLD.rise)
			f.fan([_seen(at + a, ha), _seen(at + b, hb), _seen(at + b + fall * hb, 0.0), _seen(at + a + fall * ha, 0.0)],
				[at + a, at + b, at + b + fall * hb, at + a + fall * ha], Vector3(away.x, 0.0, away.y))
	var m: ArrayMesh = ArrayMesh.new()
	f.into(m, _drawn)
	return m


static func _high(high: Vector3, p: Vector2) -> float:
	return high.x + high.y * p.x + high.z * p.y


## The flat game's px `p`, `high` px over the floor.
static func _seen(p: Vector2, high: float) -> Vector3:
	return Cave3D._at(p.x, p.y + high * MapCam.OLD.rise, high * (MapCam.OLD.rise / MapCam.now.rise))
