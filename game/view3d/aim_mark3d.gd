class_name AimMark3D
extends Node3D
## View only, through a camera whose picture is of whole dots (MapCam.dotted): what the player at this machine aims at, instead of the four brackets of
## TargetMarker, which turned by 45 degrees are four arrow heads pointing away. With something in hand that goes the way it is aimed: a whole ring round his feet
## and a gold tip on it, the way it will go; the same tip hollow where only his skills still go (Pad.kept_way). With something that works on a tile: that tile's outline, thin, its corners bright. In a wide dungeon the ring is
## always there (as DeepWarn's own is through every other camera); anywhere else only while he aims.
## And, instead of AllyMark's two flattened ovals, whom a heal or a buff would go to (himself too), a ring within his own, and whom he would raise, one round
## the whole of him who lies there, both of another colour (follow_friends).
## Each is a small picture of whole dots, laid dot on dot by aim_mark.gdshader. It lies on the ground: what stands before it hides the ring, and the tip and
## the outline are seen through that, fainter (his own skirt, high grass, the rock that is to be mined). An attack's warning is over all of it.

enum What {NONE, WAY, TILE}

const WAYS: int = 16
const DOTS: float = MapCam.DOTS_PX / Ground3D.PX  ## dots to a unit
## PROVISIONAL (by eye and asked of judges, docs/design/art.md): the ring's half width (dots: DeepWarn.OWN_RING), how strong it is in a dungeon and elsewhere.
const RING: float = DeepWarn.OWN_RING * MapCam.DOTS_PX
const RING_DEEP: float = 0.62
const RING_LAND: float = 0.45
## And while a click of his waits till he has come near enough (Player.click_waits): taken, and not yet a blow. All of it is the tip's gold then. PROVISIONAL.
const RING_WAITS: float = 1.0
## The tip (dots): how long and half as wide, how much of it lies within the ring, how deep the notch behind it is. PROVISIONAL (by eye).
const TIP_LONG: float = 17.0
const TIP_HALF: float = 5.6
const TIP_IN: float = 6.0
const TIP_NOTCH: float = 0.5
const BEHIND: float = 0.85  ## how strong the tip and the outline are where something stands before them (at 0.5 both judges lost the tip among flowers)
## The tile's outline: how strong, and how many dots of each side at a corner are bright. PROVISIONAL (by eye).
const LINE: float = 0.75
const CORNER: int = 7
const SPOT: int = 3  ## where a torch thrown would land: half as wide as the spot in the tile's middle (dots)
## The ring round whom a heal goes to and round the one who is raised (he lies; on one knee he is no wider than he stands): half as wide as this (dots:
## AllyMark's pictures), and its colour, neither the tip's gold nor what heals on the ground, which is the pools' green. PROVISIONAL (by eye).
const FRIEND: int = 26
const FALLEN: int = 56
const MINT: Color = Color(0.56, 1.0, 0.86)
const PALE: Color = Color(1.0, 0.95, 0.85)
const UP: float = 0.04  ## over the ground (units): under the warnings (DeepWarn.UP)
const TILE: float = float(Config.TILE)
## IMPL: its turn among what is half clear: after all that lies there (the burning ground, the light of skills), and after the river village's trees' shade and
## shafts of light (the passes of its scene, up to 22), which are laid over the whole picture: under a tree the gold sank into the green. Before what is about to
## be put down there (Ghost3D: the two turns after this), and the upper picture (View3D._over_mat).
const TURN: int = 23
## Channels of a picture: the line, its rim (seen over the light of the skills' pictures), what is bright, its edge.
const ON_LINE: Color = Color(1, 0, 0, 0)
const ON_RIM: Color = Color(0, 1, 0, 0)
const ON_BRIGHT: Color = Color(0, 0, 1, 0)
const ON_EDGE: Color = Color(0, 0, 0, 1)

var ground: Ground3D
var ring: MeshInstance3D
var tile: MeshInstance3D
var ring_behind: MeshInstance3D
var tile_behind: MeshInstance3D
var also: MeshInstance3D  # another outline while what he is about to put down has that one (follow)
var also_behind: MeshInstance3D
var friends: Array[MeshInstance3D] = []  # by the mark they are drawn for (follow_friends), and what is seen of each through what stands before it
var friends_behind: Array[MeshInstance3D] = []
var shown: What = What.NONE
var way: int = -1  ## the tip's, one of WAYS on the picture (0 right, clockwise); -1: none
var kept: int = -1  ## the hollow tip's (-1: none, or the tip itself goes there)
var _rings: Dictionary[Vector2i, ImageTexture] = {}  # by the way and the ring's half height
var _mats: Array[ShaderMaterial] = []
var _turned: float = 0.0  # so far the tip is from the mouse by now (tip_way)
var _drawn: Dictionary[MeshInstance3D, Array] = {}  # of each outline, what its picture was made for


func setup(p_ground: Ground3D) -> void:
	ground = p_ground
	ring = _sheet(PALE)
	ring_behind = _sheet(PALE, 0.0)
	tile = _sheet(TargetMarker.GOLD)
	tile_behind = _sheet(TargetMarker.GOLD, 1.0)
	also = _sheet(TargetMarker.GOLD)
	also_behind = _sheet(TargetMarker.GOLD, 1.0)
	for m: MeshInstance3D in [tile, tile_behind, also, also_behind] as Array[MeshInstance3D]:
		(m.material_override as ShaderMaterial).set_shader_parameter(&"strength", LINE)
	for i: int in 2:
		friends.append(_sheet(PALE))
		friends_behind.append(_sheet(PALE, 0.0))


## `through`: of a sheet that is seen through what stands before it, whether its line is too (below 0: another sheet).
func _sheet(tone: Color, through: float = -1.0) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE * 6.4  # what the widest picture needs, on a steep slope that is seen nearly edge on too
	m.mesh = plane
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = View3D.shader("res://view3d/aim_mark.gdshader" if through < 0.0 else "res://view3d/aim_mark_behind.gdshader")
	if through >= 0.0:
		mat.set_shader_parameter(&"whole", BEHIND)
		mat.set_shader_parameter(&"lines", through)
	mat.set_shader_parameter(&"line", tone)
	mat.set_shader_parameter(&"bright", TargetMarker.GOLD)
	mat.set_shader_parameter(&"edge", TargetMarker.EDGE)
	m.material_override = mat
	mat.render_priority = TURN
	m.visible = false
	add_child(m)
	_mats.append(mat)
	return m


## `p` stands at `hero` (world px) and `target` is his mark (when it shows and which tile, as ever); `top`: of the wall that tile is (Ghost3D.top_at; INF: none).
## `a`: the fight there (null: none); `deep`: in a wide dungeon; `lit`: as DeepWarn.follow has it; `flat`: what has the warnings. `place`: the tiles that what he is
## about to put down would take (Ghost3D.place), outlined instead of the one he points at, and `may`: whether it may go there. `home`: where the altar in his arms stood.
## A wall he points at then has its tile on its top as ever: a right click takes that down.
func follow(p: Player, hero: Vector2, target: TargetMarker, top: Vector3, a: Arena, deep: bool, lit: float, flat: Flat3D, place: Rect2i = Rect2i(), may: bool = true,
		home: Rect2i = Rect2i()) -> void:
	flat.tell_signs(_mats)
	var here: bool = MapCam.now.dotted and p.is_visible_in_tree()
	shown = What.NONE
	if here and target.visible:
		shown = What.TILE if target.look != TargetMarker.Look.AIM else what(p, a, p.action_cell if p.action_anim >= 0 else p.aim_cell, code(p))
	var puts: bool = here and place.has_area()
	if puts:
		shown = What.TILE
	way = seen_way(tip_way(p, get_process_delta_time())) if shown == What.WAY else -1
	# He walks with the stick let go, so his mark is off (TargetMarker): the hollow tip is there all the same, alone. In the skill itself the whole one goes there.
	var skills_go: Vector2 = Pad.kept_way() if here and p.action_skill.is_empty() else Vector2.ZERO
	kept = seen_way(skills_go) if skills_go != Vector2.ZERO else -1
	kept = -1 if kept == way else kept
	ring.visible = here and (deep or shown == What.WAY or kept >= 0)
	ring_behind.visible = way >= 0 or kept >= 0
	tile.visible = shown == What.TILE
	tile_behind.visible = tile.visible
	if ring.visible:
		var pic: ImageTexture = _ring_of(way, roundi(RING * MapCam.now.sine), kept)
		for m: MeshInstance3D in [ring, ring_behind] as Array[MeshInstance3D]:
			var mat: ShaderMaterial = m.material_override
			mat.set_shader_parameter(&"drawn", pic)
			mat.set_shader_parameter(&"strength", RING_WAITS if p.click_waits else RING_DEEP if deep else RING_LAND)
			mat.set_shader_parameter(&"line", TargetMarker.GOLD if p.click_waits else PALE)
			mat.set_shader_parameter(&"rim", lit)
			_lay(m, hero)
	var on_top: bool = puts and target.visible and top != Vector3.INF
	also.visible = on_top or (here and home.has_area())
	also_behind.visible = also.visible
	if puts:
		_lay_tile(tile, tile_behind, Vector2(place.position * Config.TILE), Vector3.INF, TargetMarker.Look.AIM if may else TargetMarker.Look.REFUSED, place.size, true)
	elif tile.visible:
		_lay_tile(tile, tile_behind, target.position, top, target.look)
	if on_top:
		_lay_tile(also, also_behind, target.position, top, target.look)
	elif also.visible:
		_lay_tile(also, also_behind, Vector2(home.position * Config.TILE), Vector3.INF, TargetMarker.Look.AIM, home.size, true)


## `marks`: the friend's a heal goes to, then the fallen one's (AllyMark says whose, when, and whether it would be refused). Not that he himself, `me`, needs no
## heal: that was a ring round his feet nearly always, and nobody knew what it meant.
func follow_friends(marks: Array[AllyMark], me: Player) -> void:
	for i: int in marks.size():
		var on: bool = MapCam.now.dotted and marks[i].visible and is_instance_valid(marks[i].target) and not (marks[i].dim and marks[i].target == me)
		for m: MeshInstance3D in [friends[i], friends_behind[i]] as Array[MeshInstance3D]:
			m.visible = on
			if on:
				var mat: ShaderMaterial = m.material_override
				var his: TallFigure = marks[i].target.character.tall
				mat.set_shader_parameter(&"drawn", _friend_ring_of(FALLEN if marks[i].wide and (his == null or not his.kneels()) else FRIEND))
				mat.set_shader_parameter(&"bright", AllyMark.DIM if marks[i].dim else MINT)
				_lay(m, Cards3D.between(marks[i].target))


func _lay(m: MeshInstance3D, at: Vector2) -> void:
	m.transform = Transform3D(ground.lies(at, TILE / 2.0), ground.at(at) + Vector3(0.0, UP, 0.0))


## The outline `m` (`behind`: what is seen of it through what stands before it) of `tiles` from `corner` on; `rimmed`: as tile_picture has it.
func _lay_tile(m: MeshInstance3D, behind: MeshInstance3D, corner: Vector2, top: Vector3, look: TargetMarker.Look, tiles: Vector2i = Vector2i.ONE,
		rimmed: bool = false) -> void:
	var mid: Vector2 = corner + Vector2(tiles) * TILE / 2.0
	var high: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
	if top == Vector3.INF:
		_lay(m, mid)
		for i: int in 4:
			high[i] = ground.height(corner + SQUARE[i] * Vector2(tiles) * TILE) - ground.height(mid)
	else:
		m.transform = Transform3D(Basis.IDENTITY, top)
	behind.transform = m.transform
	var to: PackedVector2Array = corners(high, tiles)
	var is_: Array = [to, look, rimmed]
	if _drawn.get(m, []) != is_:
		_drawn[m] = is_
		var pic: ImageTexture = ImageTexture.create_from_image(tile_picture(to, SPOT if look != TargetMarker.Look.AIM and not rimmed else 0, rimmed))
		for one: MeshInstance3D in [m, behind] as Array[MeshInstance3D]:
			var mat: ShaderMaterial = one.material_override
			mat.set_shader_parameter(&"drawn", pic)
			mat.set_shader_parameter(&"line", TargetMarker.color_of(look))
			mat.set_shader_parameter(&"bright", TargetMarker.color_of(look))


## What he aims with, as his tile `cell` and aim code `aim` are: a pickaxe is for the wall it is at, a sickle for the crop, and both are weapons beside.
static func what(p: Player, a: Arena, cell: Vector2i, aim: int) -> What:
	var busy: bool = p.action_anim >= 0
	if p.carrying_altar:
		return What.NONE  # follow's `place` shows where it goes
	if busy and not p.action_skill.is_empty():
		return What.WAY
	var held: ItemStack = p.inventory.selected_stack()
	var item: StringName = p.action_item if busy else held.id if held != null else &""
	if item.is_empty():
		return What.WAY
	if p.data != null and Combat.is_mining_swing(p.data, item, cell):
		return What.WAY if a != null and a.pick_points_at(p, item, aim) else What.TILE
	if p.data != null and Arena.harvests(a, p, item, cell, aim):
		return What.TILE
	return What.TILE if Combat.attack_of(p, item) == null and on_a_tile(p.inventory, item) else What.WAY


## Whether `item` works on a tile: a tool that is no weapon, what is planted, put down or built, what is poured on the ground.
static func on_a_tile(inv: Inventory, item: StringName) -> bool:
	var def: ItemDB.ItemDef = ItemDB.get_def(item)
	if (def != null and def.action >= 0) or Purify.is_holy_water(item) or Dust.is_dust(item):
		return true
	var held: ItemStack = inv.selected_stack()
	return held != null and held.id == item and (WorldItems.placeable_in(inv, inv.selected) != WorldData.PLACEABLE_NONE
		or Farming.seed_kind_in(inv, inv.selected) != Farming.KIND_NONE or not Building.piece_in(inv, inv.selected).is_empty())


## The aim code of what he does, or would now (Player.make_frame).
static func code(p: Player) -> int:
	return p.action_aim if p.action_anim >= 0 else p.blows()


## The way the tip goes: the mouse's, turned a little in every frame to the foe it is on if that is asked for (CloseAim.Way.MARK).
func tip_way(p: Player, delta: float) -> Vector2:
	var to_mouse: Vector2 = Combat.aim_vector(p.points())
	var all: float = to_mouse.angle_to(Combat.aim_vector(code(p))) if CloseAim.way == CloseAim.Way.MARK else 0.0
	_turned = move_toward(_turned, all, PI / 4.0 / CloseAim.TURN_TICKS * Config.NET_TICK_RATE * delta)
	return to_mouse.rotated(_turned)


## Which of the WAYS on the picture `over` the ground goes.
static func seen_way(over: Vector2) -> int:
	return posmod(roundi(Ground3D.lies_at(over) / TAU * WAYS), WAYS)


# --- the pictures (dots from the middle one, y down) ------------------------------------------------------------------------------------

func _ring_of(p_way: int, high: int, p_kept: int = -1) -> ImageTexture:
	var key: Vector2i = Vector2i(p_way + (p_kept + 1) * (WAYS + 1), high)
	if not _rings.has(key):
		_rings[key] = ImageTexture.create_from_image(ring_picture(p_way, roundi(RING), high, p_kept))
	return _rings[key]


func _friend_ring_of(wide: int) -> ImageTexture:
	var key: Vector2i = Vector2i(-wide, roundi(wide * MapCam.now.sine))  # below any way
	if not _rings.has(key):
		_rings[key] = ImageTexture.create_from_image(friend_picture(wide, key.y))
	return _rings[key]


static func friend_picture(wide: int, high: int) -> Image:
	var half: Vector2i = Vector2i(wide, high) + Vector2i.ONE * 2
	var img: Image = Image.create_empty(half.x * 2 + 1, half.y * 2 + 1, false, Image.FORMAT_RGBA8)
	var round_: Array[Vector2i] = oval(wide, high)
	for d: Vector2i in round_:
		for by: Vector2i in SIDES:
			if not round_.has(d + by):
				img.set_pixelv(half + d + by, ON_EDGE)
	for d: Vector2i in round_:
		img.set_pixelv(half + d, ON_BRIGHT)
	return img


static func ring_picture(p_way: int, wide: int, high: int, p_kept: int = -1) -> Image:
	var half: Vector2i = Vector2i(wide, high) + Vector2i.ONE * (ceili(TIP_LONG) + 2)
	var img: Image = Image.create_empty(half.x * 2 + 1, half.y * 2 + 1, false, Image.FORMAT_RGBA8)
	var round_: Array[Vector2i] = oval(wide, high)
	for d: Vector2i in round_:
		for by: Vector2i in SIDES:
			if not round_.has(d + by):
				img.set_pixelv(half + d + by, ON_RIM)
	for d: Vector2i in round_:
		img.set_pixelv(half + d, ON_LINE)
	for to: int in [p_kept, p_way] as Array[int]:  # the whole one over the hollow one
		if to < 0:
			continue
		var head: Array[Vector2i] = tip(to, wide, high)
		for d: Vector2i in head:
			for y: int in range(-1, 2):
				for x: int in range(-1, 2):
					img.set_pixelv(half + d + Vector2i(x, y), ON_EDGE)
		for d: Vector2i in head:
			if to == p_way or not SIDES.all(func(by: Vector2i) -> bool: return head.has(d + by)):
				img.set_pixelv(half + d, ON_BRIGHT)
	return img


const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


## A line one dot thick, whole, the same on all four sides.
static func oval(wide: int, high: int) -> Array[Vector2i]:
	var part: Array[Vector2i] = []
	for x: int in wide + 1:
		part.append(Vector2i(x, roundi(high * sqrt(1.0 - pow(float(x) / wide, 2.0)))))
	for y: int in high + 1:
		var d: Vector2i = Vector2i(roundi(wide * sqrt(1.0 - pow(float(y) / high, 2.0))), y)
		if not part.has(d):
			part.append(d)
	for d: Vector2i in part.duplicate():  # no dot where the line only turns a corner
		if (part.has(d + Vector2i.LEFT) and part.has(d + Vector2i.DOWN)) or (part.has(d + Vector2i.RIGHT) and part.has(d + Vector2i.UP)):
			part.erase(d)
	var out: Array[Vector2i] = []
	for d: Vector2i in part:
		for to: Vector2i in [d, Vector2i(-d.x, d.y), Vector2i(d.x, -d.y), -d] as Array[Vector2i]:
			if not out.has(to):
				out.append(to)
	return out


## The dots of the tip on the ring's edge that points way `p_way`.
static func tip(p_way: int, wide: int, high: int) -> Array[Vector2i]:
	var to: Vector2 = Vector2.from_angle(p_way * TAU / WAYS)
	var on: Vector2 = (to / (to / Vector2(wide, high)).length()).round()
	var out: Array[Vector2i] = []
	var far: int = ceili(TIP_LONG)
	for y: int in range(-far, far + 1):
		for x: int in range(-far, far + 1):
			var u: float = Vector2(x, y).dot(to) + TIP_IN
			var v: float = absf(Vector2(x, y).cross(to))
			if u >= maxf(TIP_HALF - v, 0.0) * TIP_NOTCH - 0.01 and u <= TIP_LONG + 0.01 and v <= (TIP_LONG - u) * TIP_HALF / TIP_LONG + 0.3:
				out.append(Vector2i(on) + Vector2i(x, y))
	return out


const SQUARE: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]


## The four corners of `tiles` tiles on the picture, each `high` units over their middle: on level ground lines of two dots a step where the ground is turned.
static func corners(high: PackedFloat32Array, tiles: Vector2i = Vector2i.ONE) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var cam: MapCam = MapCam.now
	var long: Vector2 = Vector2(tiles) * TILE * MapCam.DOTS_PX  # its two sides
	for i: int in 4:
		var seen: Vector2 = (SQUARE[i] - Vector2.ONE / 2.0) * long
		if cam.turns != 0:
			var on: Vector2 = (SQUARE[i] - Vector2.ONE / 2.0) * (long * sqrt(0.5) * cam.sine).floor()  # how far down the picture each goes
			seen = (on.x * Vector2.RIGHT.rotated(cam.yaw).sign() + on.y * Vector2.DOWN.rotated(cam.yaw).sign()) * Vector2(2.0, 1.0)
			seen.y = floorf(seen.y + 0.5)  # all half dots one way: or a long side had a step of its own
		else:
			seen.y = signf(seen.y) * floorf(absf(seen.y) * cam.sine)
		out.append(seen - Vector2(0.0, roundf(high[i] * DOTS * cos(cam.angle))))
	return out


## `spot`: half as wide as the spot in its middle (dots; 0: none). `rimmed`: all of it is as bright as the corners, two dots thick, and has a dark edge.
static func tile_picture(to: PackedVector2Array, spot: int = 0, rimmed: bool = false) -> Image:
	var half: Vector2i = Vector2i.ONE * 2
	for c: Vector2 in to:
		half = half.max(Vector2i(c.abs()) + Vector2i.ONE * 2)
	var img: Image = Image.create_empty(half.x * 2 + 1, half.y * 2 + 1, false, Image.FORMAT_RGBA8)
	for i: int in 4 if rimmed else 0:
		for d: Vector2i in line(Vector2i(to[i]), Vector2i(to[(i + 1) % 4])):
			for by: Vector2i in SIDES:
				img.set_pixelv(half + d + by, ON_EDGE)
				img.set_pixelv(half + d + by + Vector2i.DOWN, ON_EDGE)
	for pass_: int in 2:  # the corners over the lines
		for i: int in 4:
			var from: Vector2i = Vector2i(to[i])
			var dots: Array[Vector2i] = line(from, Vector2i(to[(i + 1) % 4]))
			for n: int in dots.size():
				var near: int = mini(n, dots.size() - 1 - n)
				if pass_ == 0 or near < CORNER or rimmed:
					img.set_pixelv(half + dots[n], ON_LINE if pass_ == 0 else ON_BRIGHT)
					if rimmed:
						img.set_pixelv(half + dots[n] + Vector2i.DOWN, ON_BRIGHT)
	if spot > 0:
		for d: Vector2i in oval(spot * 2 + 1, spot + 1):
			img.set_pixelv(half + d, ON_EDGE)
		for y: int in range(-spot, spot + 1):
			for x: int in range(-spot * 2, spot * 2 + 1):
				if absi(x) + absi(y) * 2 <= spot * 2:
					img.set_pixelv(half + Vector2i(x, y), ON_BRIGHT)
	return img


## Dot by dot from `from` to `to`, the same whichever end it begins at.
static func line(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var d: Vector2i = to - from
	var steps: int = maxi(absi(d.x), absi(d.y))
	var out: Array[Vector2i] = []
	for i: int in steps + 1:
		out.append(from + Vector2i(_step(d.x, i, steps), _step(d.y, i, steps)))
	return out


static func _step(long: int, i: int, steps: int) -> int:
	return 0 if steps == 0 else signi(long) * ((absi(long) * i * 2 + steps) / (steps * 2))
