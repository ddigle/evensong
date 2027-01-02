class_name Lava3D
extends Node3D
## View only, through a camera whose picture is of whole dots (MapCam.dotted): the third dungeon's pools of lava (DungeonGen.lava_pools), laid as the ground a
## firebomb left burning is (BurningGround3D.cloth, its shader, without the flames) until they have a look of their own (DeepLook.melts: then the floor shows them). They do not move, so they are laid once.
## What the ice dust froze of them (LavaView.cold) lies on them as stone with frost on it: one more cloth a pool, seen only while some of it is frozen.

const NONE: int = 0  ## what the crust's picture of the map says of a tile (lava_crust.gdshader)
const HOT: int = 128
const COLD: int = 255

var _crust: ShaderMaterial
var _looks: Array[ShaderMaterial] = []  # the lava, if it is laid here, and its crust
var _view: LavaView
var _rev: int = -1
var _tiles: Image
var _shown: ImageTexture
var _crusts: Array[MeshInstance3D] = []


## `view`: the flat game's, which keeps what is frozen (null: the map has no lava).
func setup(data: WorldData, ground: Ground3D, view: LavaView) -> void:
	var pools: Array[Vector3] = DungeonGen.lava_pools(data)
	if pools.is_empty() or view == null:
		return
	_view = view
	if not DeepLook.melts(data):
		var hot: ShaderMaterial = ShaderMaterial.new()
		hot.shader = View3D.shader("res://view3d/burning_ground.gdshader")
		_looks.append(hot)
	_crust = ShaderMaterial.new()
	_crust.shader = View3D.shader("res://view3d/lava_crust.gdshader")
	_crust.render_priority = 1  # on the lava
	_looks.append(_crust)
	_tiles = Image.create_empty(data.size.x, data.size.y, false, Image.FORMAT_R8)
	for i: int in pools.size():
		for with: ShaderMaterial in _looks:
			var m: MeshInstance3D = BurningGround3D.cloth(ground, Vector2(pools[i].x, pools[i].y), pools[i].z + BurningGround3D.LIGHT_PX, with)
			m.sorting_offset = Pools3D.FIRST
			add_child(m)
			m.set_instance_shader_parameter(&"own", Vector4(BurningGround3D.phase(i), pools[i].z, 1.0, 0.0))
			if m.material_override == _crust:
				m.visible = false
				_crusts.append(m)


func follow(flat: Flat3D) -> void:
	if _crust == null:
		return
	flat.tell_signs(_looks)
	if is_instance_valid(_view) and _rev != _view.revision:
		_rev = _view.revision
		if _shown != null or not _view.cold.is_empty():
			_show_cold()


func _show_cold() -> void:
	var grid: PackedByteArray = _view.data.layers[WorldData.Layer.PLACEABLE]
	_tiles.fill(Color8(NONE, 0, 0))
	for i: int in grid.size():
		if WorldData.is_lava(grid[i]):
			_tiles.set_pixel(i % _tiles.get_width(), i / _tiles.get_width(), Color8(HOT if grid[i] == WorldData.PLACEABLE_LAVA else COLD, 0, 0))
	if _shown == null:
		_shown = ImageTexture.create_from_image(_tiles)
		_crust.set_shader_parameter(&"tiles", _shown)
	else:
		_shown.update(_tiles)
	for i: int in _crusts.size():
		var p: Vector3 = _view.pools[i]
		_crusts[i].visible = _view.cold.keys().any(func(c: Vector2i) -> bool: return Purify.pool_on(p, [c] as Array[Vector2i]))
