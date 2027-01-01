class_name BuildView
extends Node2D
## M7b: draws a map's built pieces (items/building.gd) from its WALL layer: stone walls, doors (closed, open) and floor
## pieces (M7-rf: from the FLOOR_PIECE layer, WorldData.Layer.FLOOR_PIECE: a tile may hold a floor piece and a wall or door
## standing on it; the floor piece is drawn first, so it shows where the wall's art lets it, and again once the wall comes
## down). ● gameplay-design §3.3 R37: a built wall is the wall layer, so it draws like the dungeon's walls: under the
## y-sorted entities (Main and GameWorld put this node between the ground and them), its face hanging over the tile below,
## which blocks (collision = what is drawn, Walls.blocks). Lit by the world light (Config.LIGHT_LAYER_WORLD) like the ground.
##
## Art: 04-env/fable-stations build_f01 (● R37 stone, ● R70), 256x432, its own assembly rule (its src/pieces.py). The stonework runs on
## over 3 x 2 tiles (FABLE_PHASES), a floor's over 4 x 4 (FLOOR_PHASES):
##   y 0-95     wall tops, 16 of 16x16 a row, index = neighbour mask (N 1, E 2, S 4, W 8: built walls and doors), a row a phase
##   y 96-111   inner corner dots NE, NW, SE, SW (x 0-63: one pixel each)
##   y 112-127  an open door's tops by the same mask
##   y 128-151  faces 16x24: lone, left end, middle, right end, three phases each
##   y 152-175  the door's faces by the same four kinds, closed, then open
##   y 176-431  floor pieces, 16 a row by which sides the paving runs on (floor_mask), a row a phase
## A built wall tile shows its top by its mask; when the tile below is no wall, its face (16x24) is drawn from that tile's
## top (1.5 tiles: the tile below and half the next, like a dungeon wall's face), its kind by whether the west and east
## neighbours show a face too; a door's face is the door. Where two orthogonal neighbours are walls and the diagonal
## between them is not, the corner dot closes the outline. Rows are drawn from the north, so a wall further south covers
## the lower half of a face above it; floor pieces go down first (the faces cover them), a floor piece's open sides with
## their own edge. Walls with their faces are drawn only for built pieces: the dungeon's walls are the CaveView's.
## An open door shows nothing between its jambs but a shadow and the leaf folded to the left, on its own tile and on its face, so the ground
## or the floor piece under the doorway and whoever walks through are seen.
## Audit 1211 #54: drawn in chunks of Config.GROUND_QUADRANT x GROUND_QUADRANT tiles, each its own canvas item (Chunk) with the world light:
## a canvas item takes at most 15 lights (spike RESULTS §4, the ground's quadrants), and one item for every piece of the map left built floors
## and walls dark beside the torches past the 15th. The floor pieces' chunks (Floors) are all drawn below the walls' and doors' (Walls), those
## in rows from the north, so a face hanging into the chunk below is covered there by its walls and covers its floor pieces as before (parts
## never reach into the next column). An edit draws again only the chunks of the tiles whose picture it can change (update_cell).

## R96: tile `c` may look different now (view3d/walls3d.gd).
signal edited(c: Vector2i)

const FACE_SIZE: Vector2i = Vector2i(16, 24)
const SHEET: Texture2D = preload("res://art/fable/stations/build_f01.png")
## Where the sheet's parts start (see the class comment).
const FABLE_PHASES: Vector2i = Vector2i(3, 2)
const FLOOR_PHASES: Vector2i = Vector2i(4, 4)
const DOTS_Y: int = 96
const DOOR_OPEN_TOP_Y: int = 112
const FABLE_FACES_Y: int = 128
const DOORS_Y: int = 152
const FLOORS_Y: int = 176
## Face kinds (sheet order at FABLE_FACES_Y).
enum Face { LONE, LEFT_END, MIDDLE, RIGHT_END }
## Inner corner dots (sheet order at DOTS_Y): [diagonal, the two orthogonals].
const DOTS: Array = [[Vector2i(1, -1), Vector2i(0, -1), Vector2i(1, 0)], [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0)],
	[Vector2i(1, 1), Vector2i(0, 1), Vector2i(1, 0)], [Vector2i(-1, 1), Vector2i(0, 1), Vector2i(-1, 0)]]

var data: WorldData
## Built tiles (walls, doors, floor pieces; M7-rf: a tile with a floor piece and a wall on it once), by tile.
var cells: Dictionary[Vector2i, bool] = {}
## Draws of the chunks (each Chunk's _draw counts one).
var draws: int = 0
## Audit 1211 #54: the chunks by square (square_of), made when a built tile first lies in one (an emptied one stays and draws nothing), under
## the two holders.
var _floor_chunks: Dictionary[Vector2i, Chunk] = {}
var _wall_chunks: Dictionary[Vector2i, Chunk] = {}
## View only (run_paved): a texel a tile, 0 or 1 + its floor piece's sides (floor_mask); null: every floor piece is drawn as it is.
var paved: ImageTexture
var _paved: PackedByteArray = []  # what it is given
var _paved_due: bool = false
var _floors: Node2D
var _walls: Node2D


## Audit 1211 #54: one square's floor pieces (`floors`) or walls and doors, drawn in the single item's order: tiles from the north.
class Chunk:
	extends Node2D
	var view: BuildView
	var key: Vector2i
	var floors: bool
	var draws: int = 0

	func _init(p_view: BuildView = null, p_key: Vector2i = Vector2i.ZERO, p_floors: bool = false) -> void:
		view = p_view
		key = p_key
		floors = p_floors
		name = "%s_%d_%d" % ["F" if floors else "W", key.x, key.y]
		use_parent_material = floors
		light_mask = Config.LIGHT_LAYER_WORLD

	## What it draws, in order: [sheet rect, world rect, tile].
	func parts() -> Array[Array]:
		var out: Array[Array] = []
		if view == null or view.data == null:
			return out
		var d: WorldData = view.data
		var q: int = Config.GROUND_QUADRANT
		var t: int = Config.TILE
		for y: int in range(key.y * q, key.y * q + q):
			for x: int in range(key.x * q, key.x * q + q):
				var c: Vector2i = Vector2i(x, y)
				if not view.cells.has(c):
					continue
				if floors:
					if d.has_floor_piece(c):  # M7-rf: every floor piece, those under a wall or door too
						out.append([BuildView.floor_rect(d, c), Rect2(Vector2(c * t), Vector2(t, t)), c])
				elif Walls.is_built(d, c):
					for part: Array in BuildView.wall_parts(d, c):
						var src: Rect2i = part[0]
						var at: Vector2i = part[1]
						out.append([src, Rect2(Vector2(at), Vector2(src.size)), c])
		return out

	func _draw() -> void:
		draws += 1
		if view != null:
			view.draws += 1
		var tex: Texture2D = BuildView.sheet()
		for part: Array in parts():
			var src: Rect2i = part[0]
			var at: Rect2 = part[1]
			draw_texture_rect_region(tex, at, Rect2(src))


func _init() -> void:
	name = &"Builds"
	light_mask = Config.LIGHT_LAYER_WORLD
	_floors = Node2D.new()
	_floors.name = &"Floors"
	add_child(_floors)
	_walls = Node2D.new()
	_walls.name = &"Walls"
	add_child(_walls)


func setup(p_data: WorldData) -> void:
	data = p_data
	cells.clear()
	for holder: Node2D in [_floors, _walls]:
		for n: Node in holder.get_children():
			holder.remove_child(n)
			n.free()
	_floor_chunks.clear()
	_wall_chunks.clear()
	var grid: PackedByteArray = data.layers[WorldData.Layer.WALL]
	var floors: PackedByteArray = data.layers[WorldData.Layer.FLOOR_PIECE]
	for i: int in grid.size():
		if Walls.is_built_kind(grid[i] & Walls.KIND_MASK) or floors[i] != WorldData.FLOOR_PIECE_NONE:
			var c: Vector2i = Vector2i(i % data.size.x, i / data.size.x)
			cells[c] = true
			_chunks_for(c)
	if paved != null:
		_pave_all()
		_send_paved()


## Audit 1211 #54: the square of Config.GROUND_QUADRANT x GROUND_QUADRANT tiles tile `c` lies in.
static func square_of(c: Vector2i) -> Vector2i:
	return Vector2i(floori(float(c.x) / Config.GROUND_QUADRANT), floori(float(c.y) / Config.GROUND_QUADRANT))


## Audit 1211 #54: the floor and wall chunks of tile `c`'s square, made (and put in order: rows from the north) when not there yet.
func _chunks_for(c: Vector2i) -> void:
	var k: Vector2i = square_of(c)
	if _floor_chunks.has(k):
		return
	for floors: bool in [true, false]:
		var ch: Chunk = Chunk.new(self, k, floors)
		var holder: Node2D = _floors if floors else _walls
		var at: int = holder.get_child_count()
		for i: int in holder.get_child_count():
			var other: Chunk = holder.get_child(i) as Chunk
			if other.key.y > k.y or (other.key.y == k.y and other.key.x > k.x):
				at = i
				break
		holder.add_child(ch)
		holder.move_child(ch, at)
		if floors:
			_floor_chunks[k] = ch
		else:
			_wall_chunks[k] = ch


## View only: whether the floor pieces are left to who reads the flat picture (paved_flat.gdshader, ash.gdshaderinc), which draws them in dots finer than its px.
func run_paved(on: bool) -> void:
	if on == (paved != null) or data == null:
		return
	paved = null
	_floors.material = null
	if on:
		_pave_all()
		paved = ImageTexture.create_from_image(_paved_now())
		var flat: ShaderMaterial = ShaderMaterial.new()
		flat.shader = load("res://world/paved_flat.gdshader") as Shader
		_floors.material = flat


func _pave_all() -> void:
	_paved.clear()
	_paved.resize(data.size.x * data.size.y)
	for c: Vector2i in cells:
		_pave(c)


## Whether tile `c` is another one than it was told of.
func _pave(c: Vector2i) -> bool:
	if not data.in_bounds(c):
		return false
	var at: int = c.y * data.size.x + c.x
	var is_now: int = 1 + floor_mask(data, c) if data.has_floor_piece(c) else 0
	if _paved[at] == is_now:
		return false
	_paved[at] = is_now
	return true


func _paved_now() -> Image:
	return Image.create_from_data(data.size.x, data.size.y, false, Image.FORMAT_R8, _paved)


## At the end of the frame, once for all that changed in it.
func _send_paved() -> void:
	_paved_due = false
	if paved == null:
		return
	if Vector2i(paved.get_size()) == data.size:
		paved.update(_paved_now())
	else:
		paved.set_image(_paved_now())


## Whether tile `c` of `p_data` holds anything this view draws: a built wall or door, or (M7-rf) a floor piece.
static func is_built_tile(p_data: WorldData, c: Vector2i) -> bool:
	return Walls.is_built(p_data, c) or p_data.has_floor_piece(c)


## A WALL or (M7-rf) FLOOR_PIECE edit on tile `c` (built, taken down, a door opened or closed, a dungeon wall mined, a floor
## piece laid or taken up): what the data has now.
## M7-rf: also when the tile held the last built thing on the map (M7b redrew only while something stayed built or the tile
## was a wall, so the map's last piece taken down stayed drawn until the next build).
## Audit 1211 #54: the chunks drawn again are those of the tiles whose picture the edit can change, where there are any: one column either
## side and from the row above to two rows below (the neighbours' masks and corner dots, the face of the wall above and its neighbours' face
## kinds, and the floor edges, which read a wall's face two rows up: floor_mask). A dungeon wall mined far from any piece draws
## nothing.
func update_cell(c: Vector2i) -> void:
	if data == null:
		return
	if is_built_tile(data, c):
		cells[c] = true
		_chunks_for(c)
	else:
		cells.erase(c)
	edited.emit(c)
	var done: Dictionary[Vector2i, bool] = {}
	for y: int in range(c.y - 1, c.y + 3):
		for x: int in range(c.x - 1, c.x + 2):
			if paved != null and _pave(Vector2i(x, y)) and not _paved_due:
				_paved_due = true
				_send_paved.call_deferred()
			var k: Vector2i = square_of(Vector2i(x, y))
			if done.has(k) or not _floor_chunks.has(k):
				continue
			done[k] = true
			_floor_chunks[k].queue_redraw()
			_wall_chunks[k].queue_redraw()


## R96: what draws the walls and doors (the floor pieces lie on the ground).
func walls_part() -> Node2D:
	return _walls


## The build sheet.
static func sheet() -> Texture2D:
	return SHEET


## The neighbour mask of built wall `c` (N 1, E 2, S 4, W 8: built walls and doors).
static func mask_of(data: WorldData, c: Vector2i) -> int:
	var m: int = 0
	if Walls.is_built(data, c + Vector2i(0, -1)):
		m |= 1
	if Walls.is_built(data, c + Vector2i(1, 0)):
		m |= 2
	if Walls.is_built(data, c + Vector2i(0, 1)):
		m |= 4
	if Walls.is_built(data, c + Vector2i(-1, 0)):
		m |= 8
	return m


## Whether built wall `c` shows a face (the tile below on the map and no wall).
static func shows_face(data: WorldData, c: Vector2i) -> bool:
	return Walls.is_built(data, c) and data.in_bounds(c + Vector2i(0, 1)) and not Walls.is_wall(data, c + Vector2i(0, 1))


## The face kind of built wall `c` (Face) by its west and east neighbours' faces.
static func face_of(data: WorldData, c: Vector2i) -> int:
	var w: bool = shows_face(data, c + Vector2i(-1, 0))
	var e: bool = shows_face(data, c + Vector2i(1, 0))
	if w and e:
		return Face.MIDDLE
	if e:
		return Face.LEFT_END
	if w:
		return Face.RIGHT_END
	return Face.LONE


## 2-3: which tile of a stretch of stonework that repeats every `period` tiles tile `c` shows.
static func phase_of(c: Vector2i, period: Vector2i) -> int:
	return posmod(c.x, period.x) + posmod(c.y, period.y) * period.x


## 2-3: the sides of floor piece tile `c` (N 1, E 2, S 4, W 8) where the paving runs on: another floor piece, or a built wall's or door's
## tile or face (the stonework stands on it).
static func floor_mask(data: WorldData, c: Vector2i) -> int:
	var m: int = 0
	var sides: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for i: int in sides.size():
		var n: Vector2i = c + sides[i]
		if data.has_floor_piece(n) or Walls.is_built(data, n) or Walls.is_built(data, n + Vector2i(0, -1)):
			m |= 1 << i
	return m


## 2-3: the sheet rect of floor piece tile `c`.
static func floor_rect(data: WorldData, c: Vector2i) -> Rect2i:
	var t: int = Config.TILE
	return Rect2i(Vector2i(floor_mask(data, c) * t, FLOORS_Y + phase_of(c, FLOOR_PHASES) * t), Vector2i(t, t))


## 2-3: the sheet rect of built wall or door `c`'s top.
static func fable_top_rect(data: WorldData, c: Vector2i) -> Rect2i:
	var t: int = Config.TILE
	var y: int = DOOR_OPEN_TOP_Y if Walls.is_open_door(data, c) else phase_of(c, FABLE_PHASES) * t
	return Rect2i(Vector2i(mask_of(data, c) * t, y), Vector2i(t, t))


## 2-3: the sheet rect of built wall or door `c`'s face.
static func fable_face_rect(data: WorldData, c: Vector2i) -> Rect2i:
	var t: int = Config.TILE
	match Walls.kind_at(data, c):
		Walls.KIND_DOOR:
			return Rect2i(Vector2i(face_of(data, c) * t, DOORS_Y), FACE_SIZE)
		Walls.KIND_DOOR_OPEN:
			return Rect2i(Vector2i((Face.size() + face_of(data, c)) * t, DOORS_Y), FACE_SIZE)
	return Rect2i(Vector2i((face_of(data, c) * FABLE_PHASES.x + posmod(c.x, FABLE_PHASES.x)) * t, FABLE_FACES_Y), FACE_SIZE)


## What built wall `c` draws, in order: [rect in sheet(), world px top-left] pairs: its top, its corner dots, its face (or door).
static func wall_parts(data: WorldData, c: Vector2i) -> Array[Array]:
	var out: Array[Array] = []
	var t: int = Config.TILE
	out.append([fable_top_rect(data, c), c * t])
	for i: int in DOTS.size():
		var spec: Array = DOTS[i]
		var diag: Vector2i = spec[0]
		var a: Vector2i = spec[1]
		var b: Vector2i = spec[2]
		if Walls.is_built(data, c + a) and Walls.is_built(data, c + b) and not Walls.is_built(data, c + diag):
			out.append([Rect2i(Vector2i(i * t, DOTS_Y), Vector2i(t, t)), c * t])
	if shows_face(data, c):
		out.append([fable_face_rect(data, c), (c + Vector2i(0, 1)) * t])
	return out


## The drawing against the data: every built tile listed, nothing else (M7-rf: a tile with a floor piece and a wall counts
## once).
func verify() -> Dictionary[String, int]:
	var want: int = 0
	var bad: int = 0
	var grid: PackedByteArray = data.layers[WorldData.Layer.WALL]
	var floors: PackedByteArray = data.layers[WorldData.Layer.FLOOR_PIECE]
	for i: int in grid.size():
		if Walls.is_built_kind(grid[i] & Walls.KIND_MASK) or floors[i] != WorldData.FLOOR_PIECE_NONE:
			want += 1
			if not cells.has(Vector2i(i % data.size.x, i / data.size.x)):
				bad += 1
	bad += maxi(cells.size() - want, 0)
	return {"built": cells.size(), "mismatches": bad}
