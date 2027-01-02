class_name Decor3D
extends Node3D
## R99 (view only): the meadow's small flowers, ferns and grass (DecorView) as upright cards in the wind, one MultiMesh a square of the map (a
## small one: the Mobile renderer gives a mesh the light of eight lamps at most). Fallen leaves stay in the floor's picture. In the flat game's
## canvas what stands here is not drawn (Flat3D.NOWHERE).
## R107 (view only, no node and no data of its own): past the village the meadow grows in drifts, so that one field does not look like the next:
## tall grass that sways, one kind of flower together, ferns and grass at the foot of the trees, and bare turf between (cards_at).
## On the corrupted land stand dead grass, thorns and now and then a rib (ash_at).
## Round the river village clumps of its own plants stand in the place of these (FieldPlants).

const SWAY: float = 0.07
## How long a frame may spend on squares that changed (usec): a spread's tick changes seven, each 3 to 5 ms in one piece.
const BUDGET_USEC: int = 700
## The same while a map just entered is still being filled in, out of sight.
const FILL_USEC: int = 1800
## What a map shows from its first frame on: the squares this near its middle (parts of the picture's size, each way): what the leaning camera sees and a little more. The whole map at once took 0.24 s.
const FIRST: Vector2 = Vector2(0.73, 0.83)
const FEET: int = 16  # card.gdshader's
const PRESSED: int = 16  # card.gdshader's LIES
const DOWN_SEC: float = 0.12  # PROVISIONAL (by eye): how long the grass takes to lie down under what is dropped, and
const UP_SEC: float = 0.6  # to rise when it is picked up
const BEFORE_IT: float = 5.0  # PROVISIONAL (by eye): the grass lies down round a place so far (px) toward the camera from it: that is the grass that hides it
const RISE: float = 2.2  # PROVISIONAL (by eye): how fast the grass rises behind someone (a second)
## PROVISIONAL (by eye): over how long the plants of cleansed land (and the dead ones of land just taken) come up, each tile at a time of its own (seconds).
const COMES_UP: float = 1.6
const CELL: int = 16
## Lies on the ground (DecorView.PATHS): leaves. Where the picture is of whole dots they are LEAVES_FINE's.
const LIES: Array[int] = [11]

const TALL: String = "res://art/fable/decor_tall_f01.png"  # assets/concept/04-env/meadow/tall_grass.py
const TALL_KINDS: int = 6
const DEAD: String = "res://art/fable/decor_ash_f01.png"  # assets/concept/04-env/ash-ground/ash_growth.py: grass x3, thorns x2, ribs
const DEAD_KINDS: int = 6
const DEAD_FROM: float = 0.52
## The same where the picture is of whole dots (MapCam.dotted), four times as fine (assets/concept/04-env/ash-ground/ash_fine.py): a row for the grass, the thorns
## and the ribs, IN_ROW of each, every one on its cell's foot.
const DEAD_FINE: String = "res://art/fable/decor_ash_fine_f01.png"
const DEAD_CELL: Vector2i = Vector2i(72, 56)
const DEAD_ROWS: PackedInt32Array = [0, 0, 0, 1, 1, 2]  # by DEAD's kind
const DEAD_IN_ROW: int = 8
const DEAD_STILL: int = 2  # this row stands still in the wind: bone
## What LIES, there: small ones (assets/concept/04-env/meadow/leaves_dots.py), strewn one by one, so that who stands among them has some before him and some behind. In the
## floor's picture, whose px are four dots, a leaf was larger than a foot. Still as well: they are after DEAD_STILL's on the sheet.
const LEAVES_FINE: String = "res://art/fable/decor_leaves_fine_f01.png"
const LEAF_CELL: Vector2i = Vector2i(24, 24)
const LEAVES_LIE: Vector2i = Vector2i(5, 8)  ## PROVISIONAL (by eye): so many at a place, at least and at most,
const LEAVES_ROUND: float = 7.0  ## as far round its middle (px),
const LEAVES_IN: float = 1.0  ## and so far inside their own tile (px).
## The flowers a drift may be of (DecorView.PATHS): not the ones that look like an herb to pick or stand out from afar.
const DRIFT_FLOWERS: Array[int] = [3, 4, 7, 8, 9, 10]
const FERN: int = 12
## PROVISIONAL (by eye on the desktop): how wide the drifts are (tiles), from what value of the noise (0..1) grass and flowers grow, how many
## stand on a tile in the middle of one, how far from a trunk its undergrowth reaches (tiles).
const DRIFT_TILES: float = 7.0
const GRASS_FROM: float = 0.56
const FLOWER_FROM: float = 0.62
const MOST: int = 5
const BED_TILES: float = 19.0  # one kind of flower keeps to so wide a piece of the meadow
const FLOWER_SHARE: float = 0.34
const TREE_REACH: float = 2.6
## What the undergrowth stands round: a tree, and where one stood, so that nothing else springs up beside it when it is felled or burnt.
const TRUNKS: Array[int] = [WorldData.PLACEABLE_TREE, WorldData.PLACEABLE_STUMP, WorldData.PLACEABLE_BURNT]

## A square on its way: what stood there shows until the last row is in.
class Job:
	extends RefCounted
	var k: Vector2i
	var y: int
	var near: Dictionary[Vector2i, float]
	var bed: Dictionary[Vector2i, Array]
	var first: bool
	var village: Rect2i
	var light: SafeZone
	var grown: int = 0
	var cards: PackedFloat32Array = []  # as MultiMesh.buffer: three rows of the transform, then the custom data

	func add(size: Vector3, at: Vector3, data: Color) -> void:
		cards.append_array(PackedFloat32Array([size.x, 0.0, 0.0, at.x, 0.0, size.y, 0.0, at.y, 0.0, 0.0, size.z, at.z, data.r, data.g, data.b, data.a]))


var view: DecorView
var _data: WorldData
var ground: Ground3D
var _rev: int = 0
var _pressed: Dictionary[int, Vector3] = {}  # by instance id: where something lies and how far the grass is down there (0 .. 1)
var _lain: int = -1  # how many the grass was told of; -1: the material is all maps' and may still know of another's
## Who walks through the grass, as its shader knows them (FEET of them, the first `walk` are somebody): x and z where they are, and of where it has not risen yet behind them.
var feet: PackedVector4Array = []
var walk: int = 0
var _trod: Dictionary[int, Vector2] = {}  # by instance id: a foe is gone when it dies
var _due: Array[Vector2i] = []
var _came: bool = true  # the next frame is the map's first
var _behind: bool = false  # it was away, and has not caught up yet
var _job: Job  # the square being built again, a few rows a frame
## By square, the tiles where something grows away from the trees: by tile alone, so worked out once a run.
static var _beds: Dictionary[Vector2i, Dictionary] = {}
var _all: Dictionary[Vector2i, MultiMeshInstance3D] = {}  # by square
var _clean: Dictionary[Vector2i, bool] = {}  # by tile: whether it was clean land when its square was last built
var _born: Dictionary[Vector2i, float] = {}  # by tile: when what grows on it comes up (_clock), where the land was cleansed or taken just now
var _held: Dictionary[Vector2i, float] = {}  # by tile: not before this (hold)
var _clock: float = 1.0
var drifts: Dictionary[Vector2i, int] = {}  # by square: how many of its cards are cards_at's and ash_at's
static var _kinds: Dictionary[Texture2D, int] = {}
static var _mat: ShaderMaterial
static var _dead: Array[Rect2i] = []  # by row and place in it: where DEAD_FINE's are on the sheet
static var _leaves: Array[Rect2i] = []  # and LEAVES_FINE's
var _fine: bool = false  # FieldPlants grow here
var _lit: Vector3 = Vector3.ZERO  # the altar's light they were grown by: its middle (world px) and radius


func _init() -> void:
	name = &"Decor3D"


func setup(p_view: DecorView, p_ground: Ground3D, cards: Cards3D) -> void:
	view = p_view
	_data = view.data
	ground = p_ground
	_fine = FieldPlants.is_drawn(_data)
	if _mat == null:
		_make_sheet(cards)
	_hide_flat()


static func _make_sheet(cards: Cards3D) -> void:
	var all: Array[Texture2D] = DecorView.textures()
	var tall: Image = LightGen.to_rgba8((load(TALL) as Texture2D).get_image())
	var sheet: Image = Image.create_empty((all.size() + TALL_KINDS + DEAD_KINDS) * CELL, CELL, false, Image.FORMAT_RGBA8)
	sheet.blit_rect(tall, Rect2i(Vector2i.ZERO, tall.get_size()), Vector2i(all.size() * CELL, 0))
	var dead: Image = LightGen.to_rgba8((load(DEAD) as Texture2D).get_image())
	sheet.blit_rect(dead, Rect2i(Vector2i.ZERO, dead.get_size()), Vector2i((all.size() + TALL_KINDS) * CELL, 0))
	for i: int in all.size():
		var one: Image = LightGen.to_rgba8(all[i].get_image())
		sheet.blit_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), Vector2i(i * CELL, 0))
		if not LIES.has(i):
			_kinds[all[i]] = i
	_mat = cards.material(ImageTexture.create_from_image(_with(_with(FieldPlants.after(sheet), DEAD_FINE, DEAD_CELL, _dead), LEAVES_FINE, LEAF_CELL, _leaves)), SWAY)
	_mat.set_shader_parameter(&"many", true)
	_mat.set_shader_parameter(&"still_from", float(_dead[DEAD_STILL * DEAD_IN_ROW].position.x))
	_mat.set_shader_parameter(&"fine_from", float(sheet.get_width()))
	_mat.set_shader_parameter(&"clumps_to", float(_dead[0].position.x))


## `sheet` with `more`'s, of cells of `cell`, after what is on it, side by side from its upper edge down; `at` is told where.
static func _with(sheet: Image, more: String, cell: Vector2i, at: Array[Rect2i]) -> Image:
	var all: Image = LightGen.to_rgba8((load(more) as Texture2D).get_image())
	var from: Array[Rect2i] = []
	var wide: int = sheet.get_width()
	at.clear()
	for i: int in all.get_height() / cell.y * DEAD_IN_ROW:
		var one: Rect2i = Rect2i(Vector2i(i % DEAD_IN_ROW, i / DEAD_IN_ROW) * cell, cell)
		var used: Rect2i = all.get_region(one).get_used_rect()
		from.append(Rect2i(one.position + used.position, used.size))
		at.append(Rect2i(Vector2i(wide, 0), used.size))
		wide += used.size.x
	var out: Image = Image.create_empty(wide, maxi(sheet.get_height(), cell.y), false, Image.FORMAT_RGBA8)
	out.blit_rect(sheet, Rect2i(Vector2i.ZERO, sheet.get_size()), Vector2i.ZERO)
	for i: int in from.size():
		out.blit_rect(all, from[i], at[i].position)
	return out


## Where on the sheet picture `e` (cards_at's and ash_at's) of tile `c` is, in whole dots; none where there is none so fine.
static func dead_cell(e: Vector3i, c: Vector2i) -> Rect2i:
	var kind: int = e.x - DecorView.PATHS.size() - TALL_KINDS
	if not MapCam.now.dotted or kind < 0:
		return Rect2i()
	return _dead[DEAD_ROWS[kind] * DEAD_IN_ROW + int(WangTable.hash01(c.x * 3 + e.y * 19, c.y * 23 + e.z) * DEAD_IN_ROW)]


## The fallen leaves of tile `c`, round `middle` (px): of each where its foot is, and which of the sheet's it is.
static func leaves_at(c: Vector2i, middle: Vector2) -> PackedVector3Array:
	var out: PackedVector3Array = []
	var tile: Rect2 = Rect2(Vector2(c * CELL), Vector2(CELL, CELL)).grow(-LEAVES_IN)
	var many: int = LEAVES_LIE.x + int(WangTable.hash01(c.x * 7 + 5, c.y * 13 + 3) * (LEAVES_LIE.y - LEAVES_LIE.x + 1))
	for i: int in many:
		var round_: float = (i + 0.7 * WangTable.hash01(c.x * 31 + i, c.y * 17 + 1)) / many * TAU
		var off: float = LEAVES_ROUND * sqrt(0.08 + 0.92 * WangTable.hash01(c.x * 19 + i, c.y * 23 + 2))
		var at: Vector2 = (middle + Vector2.from_angle(round_) * off).clamp(tile.position, tile.end)  # in the next tile it would hang on the face of a wall built there
		out.append(Vector3(at.x, at.y, int(WangTable.hash01(c.x * 11 + i * 3, c.y * 29 + 4) * _leaves.size())))
	return out


## Whether what `s` shows is up here, not in the floor's picture.
static func stands(s: Sprite2D) -> bool:
	return _kinds.has(s.texture) or MapCam.now.dotted and _lies(s)


static func _lies(s: Sprite2D) -> bool:
	return LIES.has(DecorView.textures().find(s.texture))


## Whether it is the meadow of `w`.
func is_of(w: GameWorld) -> bool:
	return is_instance_valid(view) and view == w.decor and _data == w.data


## Shown again after another map: only the squares changed meanwhile are built.
func come(p_ground: Ground3D) -> void:
	ground = p_ground
	_came = true
	_behind = true
	if _job != null:  # half built when he left: from its first row again, for its square may have changed since
		if not _due.has(_job.k):
			_due.append(_job.k)
		_job = null
	_hide_flat()


## What is up here is not in the floor's picture: from the start, for its square is built only some frames later.
func _hide_flat() -> void:
	view.shown = _shown
	for s: Sprite2D in view.sprites.values():
		_shown(s)


static func _shown(s: Sprite2D) -> void:
	s.visibility_layer = Flat3D.NOWHERE if stands(s) else 1


func leave() -> void:
	if is_instance_valid(view):
		view.shown = Callable()
		for s: Sprite2D in view.sprites.values():
			s.visibility_layer = 1


## `at`: the middle of the picture (world px): what is near it comes first. `size`: how much it shows (world px).
func follow(at: Vector2, size: Vector2 = Vector2(480, 270)) -> void:
	if _fine:
		_see_light()
	if view.revision != _rev:
		for k: Vector2i in view.changed:
			if view.changed[k] > _rev and not _due.has(k):
				_due.append(k)
		_rev = view.revision
	if _due.is_empty() and _job == null:
		_came = false
		_behind = false
		return
	var here: Vector2i = Vector2i((at / Config.TILE).floor())
	if _came:
		_came = false
		var far: Vector2i = Vector2i((size * FIRST / Config.TILE).ceil())
		var near: Rect2i = Rect2i(here - far, far * 2)
		for k: Vector2i in _due.duplicate():
			if near.intersects(Rect2i(k * DecorView.SQUARE, Vector2i.ONE * DecorView.SQUARE)):
				_due.erase(k)
				_show(k)
		return
	var from: int = Time.get_ticks_usec()
	while (_job != null or not _due.is_empty()) and Time.get_ticks_usec() - from < (FILL_USEC if _behind or _all.size() < view.changed.size() else BUDGET_USEC):
		if _job == null:
			_job = _begin(_nearest(here))
		elif _row(_job):
			_job = null


## Everything that waits, now (tests).
func finish() -> void:
	while _job != null and not _row(_job):
		pass
	_job = null
	while not _due.is_empty():
		_show(_nearest(Vector2i.ZERO))


func _nearest(here: Vector2i) -> Vector2i:
	var best: int = 0
	for i: int in _due.size():
		if _off(_due[i], here) < _off(_due[best], here):
			best = i
	var k: Vector2i = _due[best]
	_due.remove_at(best)
	return k


## The altar's light reaches elsewhere now (raised, moved): what it left and what it fell on is grown again.
func _see_light() -> void:
	var zone: SafeZone = SafeZone.for_world(_data)
	var now: Vector3 = Vector3(zone.center.x, zone.center.y, zone.radius)
	if now == _lit:
		return
	for disc: Vector3 in [_lit, now] as Array[Vector3]:
		var side: float = DecorView.SQUARE * Config.TILE
		for k: Vector2i in _all:
			if Rect2(Vector2(k) * side, Vector2(side, side)).grow(disc.z).has_point(Vector2(disc.x, disc.y)) and not _due.has(k):
				_due.append(k)
	_lit = now


static func _off(k: Vector2i, here: Vector2i) -> int:
	return (k * DecorView.SQUARE + Vector2i.ONE * (DecorView.SQUARE / 2)).distance_squared_to(here)


## What gives way to a warning on the ground (Flat3D.tell_signs).
func told() -> Array[ShaderMaterial]:
	return [_mat]


## The grass lies down where something small was dropped (`what`: Cards3D.lying), which it would hide, and rises when that is gone.
func press(what: Dictionary[int, Vector2], delta: float) -> void:
	if what.is_empty() and _pressed.is_empty() and _lain == 0:
		return
	for n: int in what:
		var k: float = _pressed[n].z if _pressed.has(n) else 0.0
		_pressed[n] = Vector3(what[n].x, what[n].y, minf(k + delta / DOWN_SEC, 1.0))
	var lies: PackedVector4Array = []
	for n: int in _pressed.keys():
		var p: Vector3 = _pressed[n]
		if not what.has(n):
			p.z -= delta / UP_SEC
			_pressed[n] = p
			if p.z <= 0.0:
				_pressed.erase(n)
				continue
		if lies.size() < PRESSED:
			var here: Vector3 = ground.at(Vector2(p.x, p.y) + MapCam.now.on_map(Vector2(0.0, BEFORE_IT)))
			lies.append(Vector4(here.x, here.z, p.z, 0.0))
	_lain = lies.size()
	_mat.set_shader_parameter(&"lies_n", _lain)
	lies.resize(PRESSED)
	_mat.set_shader_parameter(&"lies", lies)


## The grass gives way to whoever walks through it (`who`: Cards3D.walkers), and rises again behind them: each has a place that comes after them.
func tread(who: Dictionary[int, Vector2], delta: float) -> void:
	_clock += delta
	_mat.set_shader_parameter(&"now", _clock)
	for n: int in _trod.keys():
		if not who.has(n):
			_trod.erase(n)
	feet = PackedVector4Array()
	for n: int in who:
		var at: Vector2 = _trod.get(n, who[n])
		at = who[n] if at.distance_to(who[n]) > 64.0 else at.lerp(who[n], 1.0 - exp(-delta * RISE))
		_trod[n] = at
		if feet.size() < FEET:
			var here: Vector3 = ground.at(who[n])
			var back: Vector3 = ground.at(at)
			feet.append(Vector4(here.x, here.z, back.x, back.z))
	walk = feet.size()
	_mat.set_shader_parameter(&"feet_n", walk)
	feet.resize(FEET)
	_mat.set_shader_parameter(&"feet", feet)


## Square `k` as it is now, at once.
func _show(k: Vector2i) -> void:
	var j: Job = _begin(k)
	while not _row(j):
		pass


func _begin(k: Vector2i) -> Job:
	var j: Job = Job.new()
	j.k = k
	j.y = k.y * DecorView.SQUARE
	j.near = _growing(k)
	if _fine:
		j.village = Village.rect(_data)
		j.light = SafeZone.for_world(_data)
	else:
		j.bed = _bed(k)
	j.first = _behind or not _all.has(k)  # nobody saw it change
	return j


## The next row of `j`; true: it was the last, and the square shows.
func _row(j: Job) -> bool:
	for x: int in range(j.k.x * DecorView.SQUARE, (j.k.x + 1) * DecorView.SQUARE):
		var c: Vector2i = Vector2i(x, j.y)
		var trunk: float = j.near.get(c, INF)
		var born: float = _birth(c, j.first)
		var grown: Array[Vector3i] = []
		var healed: float = FieldPlants.bloom(view.data, c, j.village, j.light) if _fine else 0.0
		var free: bool = _fine and trunk >= 0.0 and not FieldPlants.crowds(view.data, c)
		if free and may_grow(view.data, c):
			for e: Vector3i in FieldPlants.on(c, trunk, healed):
				j.grown += 1
				_add_clump(j, e.x, ground.rest(Vector2(c * CELL) + Vector2(e.y, e.z)), born)
		elif not _fine and trunk >= 0.0 and (trunk <= TREE_REACH or j.bed.has(c)) and may_grow(view.data, c):
			grown.assign(cards_at(c, trunk) if trunk <= TREE_REACH else j.bed[c])
		elif trunk >= 0.0 and may_wither(view.data, c):
			grown = ash_at(c)
		for e: Vector3i in grown:
			j.grown += 1
			var dead: Rect2i = dead_cell(e, c)
			if dead.has_area():
				_add_fine(j, dead, ground.rest(Vector2(c * CELL) + Vector2(e.y, e.z)), born)
				continue
			var tall: bool = e.x >= DecorView.PATHS.size()
			var px: Vector2 = Vector2(CELL, CELL) if tall else DecorView.textures()[e.x].get_size()
			j.add(Vector3(px.x, px.y / MapCam.now.rise, CELL) * Ground3D.PX, ground.rest(Vector2(c * CELL) + Vector2(e.y, e.z)), Color(e.x * CELL, born, px.x, px.y))
		var s: Sprite2D = view.sprites.get(c, null)
		if s == null:
			continue
		if stands(s) and not Walls.is_built(view.data, c + Vector2i.UP):  # under a wall's face (Walls3D.foot_of) nothing shows
			var size: Vector2 = s.texture.get_size()
			if not _kinds.has(s.texture):
				for one: Vector3 in leaves_at(c, s.position + size * 0.5):
					_add_fine(j, _leaves[int(one.z)], ground.rest(Vector2(one.x, one.y)), born)
				continue
			if _fine:
				if free:
					_add_clump(j, FieldPlants.instead(_kinds[s.texture], c, trunk, healed), ground.rest(s.position + size * Vector2(0.5, 1.0)), born)
				continue
			j.add(Vector3(size.x, size.y / MapCam.now.rise, CELL) * Ground3D.PX, ground.rest(s.position + size * Vector2(0.5, 1.0)),
				Color(_kinds[s.texture] * CELL, born, size.x, size.y))
	j.y += 1
	if j.y < (j.k.y + 1) * DecorView.SQUARE:
		return false
	if not _all.has(j.k):
		var made: MultiMeshInstance3D = MultiMeshInstance3D.new()
		made.multimesh = MultiMesh.new()
		made.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		made.multimesh.use_custom_data = true
		made.multimesh.mesh = Cards3D.unit()
		made.material_override = _mat
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(made)
		_all[j.k] = made
	drifts[j.k] = j.grown
	var mm: MultiMesh = _all[j.k].multimesh
	mm.instance_count = j.cards.size() / 16
	if mm.instance_count > 0:
		mm.buffer = j.cards
	return true


## What is at `at` on the sheet in the picture's own dots, on `foot`: dot for dot, not foreshortened.
static func _add_fine(j: Job, at: Rect2i, foot: Vector3, born: float) -> void:
	var dot: float = Ground3D.PX / MapCam.DOTS_PX
	j.add(Vector3(at.size.x * dot, at.size.y * dot / cos(MapCam.now.angle), 1.0), foot, Color(at.position.x, born, at.size.x, at.size.y))


static func _add_clump(j: Job, e: int, foot: Vector3, born: float) -> void:
	var at: Rect2i = FieldPlants.cell_of(e)
	j.add(Vector3(at.size.x * FieldPlants.DOT, at.size.y * FieldPlants.DOT / MapCam.now.rise, 1.0), foot, Color(at.position.x, born, at.size.x, at.size.y))


## When what stands on tile `c` comes up (_clock), 0 for what was there all along. `first`: its square was not shown before, or changed unseen.
func _birth(c: Vector2i, first: bool) -> float:
	var clean: bool = not Purify.is_corrupted(view.data, c)
	var was: bool = _clean.get(c, clean)
	_clean[c] = clean
	if clean != was and not first:
		var from: float = _held.get(c, 0.0)
		_born[c] = maxf(_clock, from) + _late(c)
	return _born.get(c, 0.0)


static func _late(c: Vector2i) -> float:
	return (0.15 + 0.85 * fposmod(sin(c.x * 12.99 + c.y * 78.23) * 43758.5, 1.0)) * COMES_UP


## The light that cleansed these tiles is still on its way (a raised altar's ring, Rite3D.held: seconds): nothing comes up there before it. The
## squares that show them already (a guest hears of the ring after the tiles) are built again.
func hold(tiles: Dictionary[Vector2i, float]) -> void:
	for c: Vector2i in tiles:
		_held[c] = _clock + tiles[c]
		var born: float = _born.get(c, 0.0)
		if born > _clock:
			_born[c] = _held[c] + _late(c)
			var k: Vector2i = Vector2i((Vector2(c) / DecorView.SQUARE).floor())
			if _all.has(k) and not _due.has(k):
				_due.append(k)


## What is near the tiles of square `k`: how far the nearest trunk is (tiles), or -1 beside something to pick, which nothing may hide.
func _growing(k: Vector2i) -> Dictionary[Vector2i, float]:
	var out: Dictionary[Vector2i, float] = {}
	var reach: int = DecorView.AROUND  # TREE_REACH, rounded up
	for y: int in range(k.y * DecorView.SQUARE - reach, (k.y + 1) * DecorView.SQUARE + reach):
		for x: int in range(k.x * DecorView.SQUARE - reach, (k.x + 1) * DecorView.SQUARE + reach):
			var c: Vector2i = Vector2i(x, y)
			if not view.data.in_bounds(c):
				continue
			var stands: int = view.data.get_value(WorldData.Layer.PLACEABLE, c)
			var tree: bool = stands in TRUNKS
			if not tree and stands not in WorldData.BAGS and view.data.get_value(WorldData.Layer.VEGETATION, c) == 0:
				continue
			var r: int = reach if tree else 1
			for dy: int in range(-r, r + 1):
				for dx: int in range(-r, r + 1):
					var o: Vector2i = c + Vector2i(dx, dy)
					var was: float = out.get(o, INF)
					out[o] = minf(was, Vector2(dx, dy).length() if tree else -1.0)
	return out


func _bed(k: Vector2i) -> Dictionary[Vector2i, Array]:
	if not _beds.has(k):
		var made: Dictionary[Vector2i, Array] = {}
		for y: int in range(k.y * DecorView.SQUARE, (k.y + 1) * DecorView.SQUARE):
			for x: int in range(k.x * DecorView.SQUARE, (k.x + 1) * DecorView.SQUARE):
				var cards: Array[Vector3i] = cards_at(Vector2i(x, y))
				if not cards.is_empty():
					made[Vector2i(x, y)] = cards
		_beds[k] = made
	return _beds[k]


## Bare grass past the village that no wall's face covers.
static func may_grow(data: WorldData, c: Vector2i) -> bool:
	return data.in_bounds(c) and DecorView.free_grass(data, c) and not Village.near(data, c) and not Walls.is_built(data, c + Vector2i(0, -1))


static func may_wither(data: WorldData, c: Vector2i) -> bool:
	return data.in_bounds(c) and DecorView.free_ground(data, c, Terrain.ASH) and not Walls.is_built(data, c + Vector2i(0, -1))


## The drifts' extra cards on tile `c` where they may grow: [picture (DecorView.PATHS, then TALL's), its foot's px in the tile] each. `trunk`: how
## far the nearest one is (_growing). By tile alone like all decor, so every machine shows the same.
static func cards_at(c: Vector2i, trunk: float = INF) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var grass: float = drift(c, 0)
	var flower: float = drift(c, 1)
	var shade: bool = trunk <= TREE_REACH
	if not shade and grass < GRASS_FROM and flower < FLOWER_FROM:
		return out
	var many: float = maxf((grass - GRASS_FROM) / 0.2, (flower - FLOWER_FROM) / 0.2) * MOST
	if shade:
		many = maxf(many, 3.0 - trunk)
	var blooms: bool = flower >= FLOWER_FROM and flower - FLOWER_FROM > grass - GRASS_FROM
	var bed: Vector2 = (Vector2(c).rotated(0.6) + Vector2(smooth(Vector2(c) / 5.0, 3), smooth(Vector2(c) / 5.0, 4)) * 9.0) / BED_TILES
	var kind: int = DRIFT_FLOWERS[int(WangTable.hash01(floori(bed.x) + 905, floori(bed.y) + 383) * DRIFT_FLOWERS.size())]
	for i: int in mini(int(many + WangTable.hash01(c.x + 211, c.y + 89)), MOST):
		var h: float = WangTable.hash01(c.x * 7 + i * 131, c.y * 13 + i * 17)
		var picture: int = DecorView.PATHS.size() + int(h * TALL_KINDS)
		if shade and h < 0.55:
			picture = FERN if h < 0.3 else 0
		elif blooms:
			picture = kind if h < FLOWER_SHARE else 0 if h < 0.7 else picture
		out.append(Vector3i(picture, int(WangTable.hash01(c.x + i * 37, c.y + 401) * CELL), int(WangTable.hash01(c.x + 733, c.y + i * 53) * CELL)))
	return out


## What stands on tile `c` of the corrupted land, as cards_at's.
static func ash_at(c: Vector2i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var many: float = (drift(c, 2) - DEAD_FROM) / 0.24 + WangTable.hash01(c.x + 59, c.y + 307)
	for i: int in clampi(int(many), 0, 2):
		var h: float = WangTable.hash01(c.x * 11 + i * 71, c.y * 5 + i * 29)
		var kind: int = int(h / 0.24) if h < 0.72 else 3 + int((h - 0.72) / 0.13) if h < 0.98 else 5
		out.append(Vector3i(DecorView.PATHS.size() + TALL_KINDS + mini(kind, DEAD_KINDS - 1), int(WangTable.hash01(c.x + i * 41, c.y + 613) * CELL),
			int(WangTable.hash01(c.x + 877, c.y + i * 47) * CELL)))
	return out


## Smooth noise over the map, 0..1; `field`: another one. Turned against the tiles and roughened, so that no edge of a drift runs along the grid.
static func drift(c: Vector2i, field: int) -> float:
	var p: Vector2 = Vector2(c).rotated(0.6) / DRIFT_TILES
	return smooth(p, field) * 0.76 + smooth(p * 3.1, field + 7) * 0.24


static func smooth(p: Vector2, field: int) -> float:
	var a: Vector2i = Vector2i(p.floor())
	var f: Vector2 = p - Vector2(a)
	f = f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	a += Vector2i(1511 + field * 677, 947 + field * 389)
	var up: float = lerpf(WangTable.hash01(a.x, a.y), WangTable.hash01(a.x + 1, a.y), f.x)
	var down: float = lerpf(WangTable.hash01(a.x, a.y + 1), WangTable.hash01(a.x + 1, a.y + 1), f.x)
	return lerpf(up, down, f.y)
