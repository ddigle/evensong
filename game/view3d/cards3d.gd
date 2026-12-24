class_name Cards3D
extends Node3D
## R96 (view only): whoever and whatever stands on the ground, as upright pictures in the 3D view.
##
## A plain Sprite2D (a plant, a stone, a drop) is a card with its own texture. Everything else (a player with its layers, bars and marks, a
## creature, a stall) keeps drawing itself as it does in the flat game: its canvas item is hung into a cell of `sheet`, a picture of all of them,
## and the card shows that cell. So no view of the game is written twice, and what is new in one shows here as it is.

const SHEET: Vector2i = Vector2i(2048, 1024)
const SMALL: Vector2i = Vector2i(96, 112)
const SMALL_FOOT: Vector2i = Vector2i(48, 88)
const SMALL_COLS: int = 16
const SMALL_ROWS: int = 9
const BIG: Vector2i = Vector2i(256, 204)
const BIG_FOOT: Vector2i = Vector2i(128, 168)
const BIG_COLS: int = 2
const BIG_ROWS: int = 5
## What is nearer the camera's middle than this (px) has its card (the far side of the screen lies deeper). PROVISIONAL (the 26 degree camera).
const NEAR: Rect2 = Rect2(-460.0, -330.0, 920.0, 560.0)
const PITCH: float = 0.66874  # asin(Ground3D.A)
const PLANT_SWAY: float = 0.05
## Children by these names are written over the picture, as names and speech are.
const WORDS: Array[StringName] = [&"HpBar", &"KindSign", &"FriendBar", &"PrayerMark"]
## Entities by these names are pictures over the ground, not things that stand on it (a skill's burst, a splash) or bars: over the picture whole.
const OVERLAYS: Array[String] = ["Burst_", "Splash_", "DownBar_", "ShrineBar", "AshShrineBar_"]


class Card:
	var node: Node2D
	var mesh: MeshInstance3D
	var cell: int = -1    # in the sheet; -1: none (a plain one, or far away)
	var frame: RID = RID()  # its cell on the sheet, which cuts off what does not fit
	var item: RID = RID()   # in it, the canvas item the node's own hangs on
	var big: bool = false
	var plain: bool = false
	var push: float = 0.0  # this much nearer the camera (units), on the same spot of the picture: what hangs on a wall
	var tex: Texture2D
	var src: Rect2 = Rect2()
	var lights: Array = []  # of PointLight2D; plain, as one of them may be freed first (so are the next two)
	## What of it is written over the picture, out of the dark and never behind a roof (its name, its words, its
	## bar): hung on `loft`, in the flat game's canvas, where only Flat3D's upper picture looks.
	var loft: RID = RID()
	var lofted: Array = []
	## What stands there is a solid (Cards3D.bodies): its mesh, the sprite it stands for. The card has only the rest: flames, marks.
	var body: MeshInstance3D
	var of: Sprite2D
	var glows: Array = []  # what the flat game draws unshaded: marked for card.gdshader
	var kids: int = -1


var ground: Ground3D
var solids: Solids3D
var cave: Cave3D  # null on the surface
var sheet: SubViewport
var hero: Node2D
## Where the player is drawn, between two ticks and without the flat game's rounding to whole px.
var hero_at: Vector2 = Vector2.ZERO
## The height of the plane the upper picture lies in (units).
var floor_at: float = 0.0
## NEAR, for the window as it is.
var near: Rect2 = NEAR
var _of: Dictionary[Node2D, Card] = {}
var _plain: Array[Card] = []
var _alive: Array[Card] = []
var _over: Array[Card] = []   # OVERLAYS
var _loose: Array[Card] = []  # lights that lie there by themselves
var _fresh: Array[Node2D] = []
var _entities: Node2D
var _free_small: Array[int] = []
var _free_big: Array[int] = []
var _turn: int = 0
var _sheet_mat: ShaderMaterial
var _mats: Dictionary[String, ShaderMaterial] = {}
## Picture -> [the solid that stands for it (Solids3D, dungeon.*), the picture's px its origin is, whether it hangs on a wall's face].
static var _bodies: Dictionary[Texture2D, Array] = {}
static var _unit_mesh: ArrayMesh
static var _mark: ShaderMaterial


func _init() -> void:
	name = &"Cards3D"
	sheet = SubViewport.new()
	sheet.name = &"Sheet"
	sheet.size = SHEET
	sheet.disable_3d = true
	sheet.transparent_bg = true
	sheet.world_2d = World2D.new()
	sheet.canvas_cull_mask = 1
	sheet.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sheet.snap_2d_transforms_to_pixel = true
	sheet.snap_2d_vertices_to_pixel = true
	sheet.gui_disable_input = true
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sheet)
	for i: int in range(SMALL_COLS * SMALL_ROWS - 1, -1, -1):
		_free_small.append(i)
	for i: int in range(BIG_COLS * BIG_ROWS - 1, -1, -1):
		_free_big.append(i)


func setup(entities: Node2D, p_ground: Ground3D, p_solids: Solids3D) -> void:
	ground = p_ground
	solids = p_solids
	_entities = entities
	_sheet_mat = _material(sheet.get_texture(), 0.0)
	for n: Node in entities.get_children():
		_came(n)
	entities.child_entered_tree.connect(_came)
	entities.child_exiting_tree.connect(_left)


## Gives every canvas item back to where the tree has it.
func leave() -> void:
	if _entities != null and is_instance_valid(_entities):
		_entities.child_entered_tree.disconnect(_came)
		_entities.child_exiting_tree.disconnect(_left)
	for c: Card in _of.values():
		_drop(c, true)
	_of.clear()
	_plain.clear()
	_alive.clear()
	_over.clear()
	_loose.clear()
	_fresh.clear()


func _came(n: Node) -> void:
	if n is Node2D:
		_fresh.append(n as Node2D)  # looked at in the next frame, when whoever made it has dressed it


func _left(n: Node) -> void:
	var node: Node2D = n as Node2D
	if node == null:
		return
	_fresh.erase(node)
	if _of.has(node):
		var c: Card = _of[node]
		_of.erase(node)
		_plain.erase(c)
		_alive.erase(c)
		_over.erase(c)
		_loose.erase(c)
		_drop(c, false)


func _drop(c: Card, back: bool) -> void:
	_far(c, back)
	if is_instance_valid(c.body):
		c.body.queue_free()
		if is_instance_valid(c.node):
			_body_parts(c, 1)
	if c.mesh == null and c.loft.is_valid():
		if back and is_instance_valid(c.node) and is_instance_valid(_entities):
			RenderingServer.canvas_item_set_parent(c.node.get_canvas_item(), _entities.get_canvas_item())
		RenderingServer.free_rid(c.loft)
		c.loft = RID()
	for l: Variant in c.lights:
		if is_instance_valid(l):
			var light: PointLight2D = l
			light.visible = true
	if is_instance_valid(c.mesh):
		c.mesh.queue_free()


## Off the sheet: its cell is free, and (`back`) its canvas item the entities' again.
func _far(c: Card, back: bool) -> void:
	if c.cell < 0:
		return
	(_free_big if c.big else _free_small).append(c.cell)
	c.cell = -1
	if back and is_instance_valid(c.node) and is_instance_valid(_entities):
		RenderingServer.canvas_item_set_parent(c.node.get_canvas_item(), _entities.get_canvas_item())
	RenderingServer.free_rid(c.item)
	RenderingServer.free_rid(c.frame)
	c.item = RID()
	c.frame = RID()
	for v: Variant in c.glows:  # `back` or not: nothing else gives the material back
		if is_instance_valid(v):
			var g: Sprite2D = v
			RenderingServer.canvas_item_set_material(g.get_canvas_item(), g.material.get_rid() if g.material != null else RID())
	c.glows.clear()
	if c.loft.is_valid():
		if back:
			for v: Variant in c.lofted:
				if is_instance_valid(v):
					var l: Node2D = v
					if l.get_parent() == c.node:
						RenderingServer.canvas_item_set_parent(l.get_canvas_item(), c.node.get_canvas_item())
		RenderingServer.free_rid(c.loft)
		c.loft = RID()
	c.lofted.clear()
	c.kids = -1


func _dress(n: Node2D) -> void:
	if not is_instance_valid(n) or n.get_parent() != _entities or _of.has(n) or solids.draws(n) or n is VillageSmoke:
		return
	if n is Altar and (n as Altar).seen != null:
		return
	var c: Card = Card.new()
	c.node = n
	if n is PointLight2D:
		c.lights.append(n)
		n.visible = false
		_of[n] = c
		_loose.append(c)
		return
	for k: String in OVERLAYS:
		if n.name.begins_with(k):
			c.loft = _new_loft()
			RenderingServer.canvas_item_set_parent(n.get_canvas_item(), c.loft)
			_of[n] = c
			_over.append(c)
			return
	c.mesh = MeshInstance3D.new()
	c.mesh.mesh = unit()
	c.plain = n is Sprite2D and n.get_child_count() == 0
	add_child(c.mesh)
	_of[n] = c
	if c.plain:
		_plain.append(c)
		_show_plain(c)
		return
	c.mesh.material_override = _sheet_mat
	c.mesh.visible = false
	_take_lights(c)
	c.big = _is_big(n)
	c.push = 0.3 if n.name.begins_with("WallTorch") else 0.0
	_give_body(c)
	_alive.append(c)


static func bodies() -> Dictionary[Texture2D, Array]:
	if _bodies.is_empty():
		for k: int in 4:
			_bodies[LeaderArt.pillar(k)] = [StringName("pillar_leader_%d" % k), Vector2(16, 62), false]
			_bodies[SaintArt.pillar(k)] = [StringName("pillar_saint_%d" % k), Vector2(16, 62), false]
		_bodies[FixtureView.FABLE_SHRINE] = [&"shrine", Vector2(24, 47), false]
		_bodies[FixtureView.FABLE_SHRINE_BROKEN] = [&"shrine_broken", Vector2(24, 47), false]
		_bodies[FixtureView.FABLE_EXITS[Config.MAP_DUNGEON]] = [&"exit_1", Vector2(24, 38), true]
		_bodies[FixtureView.FABLE_EXITS[Config.MAP_DUNGEON2]] = [&"exit_2", Vector2(24, 38), true]
	return _bodies


func _give_body(c: Card) -> void:
	if cave == null:
		return
	for n: Node in c.node.get_children():
		var s: Sprite2D = n as Sprite2D
		if s != null and s.texture != null and bodies().has(s.texture):
			c.of = s
			c.body = MeshInstance3D.new()
			c.body.layers = 2  # its own fire throws no shadow of it
			c.body.visible = false
			add_child(c.body)
			c.push = 1.0
			c.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_body_parts(c, Flat3D.NOWHERE)
			return


## Who shows what the body stands for: the picture, and the lines that made a pillar's cracks readable in the flat dark.
func _body_parts(c: Card, layer: int) -> void:
	for path: NodePath in [c.node.get_path_to(c.of) if is_instance_valid(c.of) else ^"Sprite", ^"Glints"] as Array[NodePath]:
		var part: CanvasItem = c.node.get_node_or_null(path) as CanvasItem
		if part != null:
			part.visibility_layer = layer


func _show_body(c: Card) -> void:
	if c.tex != c.of.texture and bodies().has(c.of.texture):
		c.tex = c.of.texture
		var is_a: Array = bodies()[c.tex]
		var key: StringName = is_a[0]
		var px: Vector2 = is_a[1]
		var hangs: bool = is_a[2]
		c.body.mesh = Solids3D.mesh(key, "dungeon")
		var at: Vector2 = c.node.position + c.of.position + px
		c.body.position = cave.surface(at - Vector2(0, 8))[0] * Vector3(1, 0, 1) if hangs else ground.at(at)
	var m: Color = c.of.modulate
	c.body.set_instance_shader_parameter(&"tint", Vector3(m.r, m.g, m.b))


func _take_lights(c: Card) -> void:
	for l: Node in c.node.find_children("*", "PointLight2D", true, false):
		var light: PointLight2D = l as PointLight2D
		if not c.lights.has(light):
			c.lights.append(light)
			light.visible = false  # the flat light would shine on the floor's picture; View3D has a lamp for it


static func _is_big(n: Node2D) -> bool:
	if n is Player or n is Heretic or n is CreatureView:
		return false
	for s: Node in n.find_children("*", "Sprite2D", true, false):
		var r: Rect2 = (s as Sprite2D).get_rect()
		if r.size.x > SMALL.x - 8 or r.size.y > SMALL_FOOT.y - 8:
			return true
	return false


## A card's mesh: 1 x 1, its foot at the middle of the lower edge.
static func unit() -> ArrayMesh:
	if _unit_mesh == null:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0)])
		arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_unit_mesh = ArrayMesh.new()
		_unit_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _unit_mesh


func _material(tex: Texture2D, sway: float) -> ShaderMaterial:
	var key: String = "%d/%.2f" % [tex.get_instance_id(), sway]
	if not _mats.has(key):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load("res://view3d/card.gdshader") as Shader
		m.set_shader_parameter(&"sheet", tex)
		m.set_shader_parameter(&"sway", sway)
		if sway == 0.0:
			var soft: ShaderMaterial = ShaderMaterial.new()
			soft.shader = load("res://view3d/card_soft.gdshader") as Shader
			soft.set_shader_parameter(&"sheet", tex)
			m.next_pass = soft
		_mats[key] = m
	return _mats[key]


## Lays card `c` so that the px box `box` (from the node's foot, y down) shows px `src` of its sheet.
func _lay(c: Card, at: Vector2, box: Rect2, src: Rect2, flip: bool = false) -> void:
	var up: float = 1.0 / cos(PITCH)
	c.mesh.position = ground.at(at) + Vector3((box.position.x + box.size.x / 2.0) * Ground3D.PX, -box.end.y * Ground3D.PX * up, 0.0) + Vector3(0.0, sin(PITCH), cos(PITCH)) * c.push
	c.mesh.scale = Vector3(box.size.x * Ground3D.PX * (-1.0 if flip else 1.0), box.size.y * Ground3D.PX * up, 1.0)
	if src != c.src:
		c.src = src
		c.mesh.set_instance_shader_parameter(&"cell", Vector4(src.position.x, src.position.y, src.size.x, src.size.y))


func _show_plain(c: Card) -> void:
	var s: Sprite2D = c.node as Sprite2D
	var on: bool = s.visible and s.texture != null and s.modulate.a > 0.02
	c.mesh.visible = on
	if not on:
		return
	if c.tex != s.texture:
		c.tex = s.texture
		var plant: bool = s.name.begins_with("VillagePlant") or s.name.begins_with("@Sprite2D@") and s.material != null
		c.mesh.material_override = _material(s.texture, PLANT_SWAY if plant else 0.0)
		c.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if plant else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var src: Rect2 = s.region_rect
	if not s.region_enabled:
		var one: Vector2 = s.texture.get_size() / Vector2(s.hframes, s.vframes)
		src = Rect2(Vector2(s.frame_coords) * one, one)
	_lay(c, s.position, s.get_rect(), src, s.flip_h)


## Every frame, once everyone has moved: `center` is the middle of the view (world px).
func follow(center: Vector2) -> void:
	for n: Node2D in _fresh:
		_dress(n)
	_fresh.clear()
	for k: int in mini(_plain.size(), 40):
		_turn = (_turn + 1) % _plain.size()
		_show_plain(_plain[_turn])
	for c: Card in _over:
		RenderingServer.canvas_item_set_transform(c.loft, Transform2D(0.0, -_up_of(c.node.position)))
	for c: Card in _alive:
		var n: Node2D = c.node
		var at: Vector2 = hero_at if n == hero else n.position
		if not n.visible or not near.has_point(at - center):
			c.mesh.visible = false
			if c.body != null:
				c.body.visible = false
			_far(c, true)
			continue
		if c.body != null:
			c.body.visible = true
			_show_body(c)
		if c.cell < 0 and not _near(c):
			continue
		var size: Vector2i = BIG if c.big else SMALL
		var foot: Vector2i = BIG_FOOT if c.big else SMALL_FOOT
		var corner: Vector2i = _corner(c)
		RenderingServer.canvas_item_set_transform(c.item, Transform2D(0.0, Vector2(foot) - n.position))
		if c.kids != n.get_child_count():
			_raise_words(c)
		if c.loft.is_valid():
			RenderingServer.canvas_item_set_transform(c.loft, Transform2D(0.0, n.position - _up_of(at)))
		c.mesh.visible = true
		_lay(c, at, Rect2(-Vector2(foot), Vector2(size)), Rect2(corner, size))


func _raise_words(c: Card) -> void:
	c.kids = c.node.get_child_count()
	_take_lights(c)
	for n: Node in c.node.get_children():
		if (n is HeadName or n is SpeechBubble or n.name in WORDS) and not c.lofted.has(n):
			if not c.loft.is_valid():
				c.loft = _new_loft()
			var item: CanvasItem = n as CanvasItem
			RenderingServer.canvas_item_set_parent(item.get_canvas_item(), c.loft)
			c.lofted.append(n as Node2D)


func _new_loft() -> RID:
	var r: RID = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(r, _entities.get_canvas())
	RenderingServer.canvas_item_set_visibility_layer(r, Flat3D.ABOVE)
	RenderingServer.canvas_item_set_default_texture_filter(r, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	return r


## How far up the upper picture (which is flat) what belongs to a place on a bank is moved.
func _up_of(at: Vector2) -> Vector2:
	return Vector2(0.0, roundf((ground.height(at) - floor_at) / Ground3D.PX * cos(PITCH)))


func _corner(c: Card) -> Vector2i:
	if c.big:
		return Vector2i(SMALL.x * SMALL_COLS + (c.cell % BIG_COLS) * BIG.x, c.cell / BIG_COLS * BIG.y)
	return Vector2i(c.cell % SMALL_COLS, c.cell / SMALL_COLS) * SMALL


## Onto the sheet; false: it is full.
func _near(c: Card) -> bool:
	var from: Array[int] = _free_big if c.big else _free_small
	if from.is_empty():
		c.mesh.visible = false
		return false
	c.cell = from.pop_back()
	c.frame = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(c.frame, sheet.world_2d.canvas)
	RenderingServer.canvas_item_set_transform(c.frame, Transform2D(0.0, Vector2(_corner(c))))
	RenderingServer.canvas_item_set_custom_rect(c.frame, true, Rect2(Vector2.ZERO, BIG if c.big else SMALL))
	RenderingServer.canvas_item_set_clip(c.frame, true)
	c.item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(c.item, c.frame)
	RenderingServer.canvas_item_set_default_texture_filter(c.item, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	RenderingServer.canvas_item_set_parent(c.node.get_canvas_item(), c.item)
	for n: Node in c.node.find_children("*", "Sprite2D", true, false):
		var g: Sprite2D = n as Sprite2D
		if g.material == FixtureView.unshaded_material():
			RenderingServer.canvas_item_set_material(g.get_canvas_item(), glow_mark().get_rid())
			c.glows.append(g)
	return true


static func glow_mark() -> ShaderMaterial:
	if _mark == null:
		_mark = ShaderMaterial.new()
		_mark.shader = load("res://view3d/glow_mark.gdshader") as Shader
	return _mark


## The lights that things standing here carry, with how high they are.
func lights() -> Dictionary[PointLight2D, Card]:
	var out: Dictionary[PointLight2D, Card] = {}
	for c: Card in _loose:
		out[c.node as PointLight2D] = c
	for c: Card in _alive:
		if c.cell >= 0:
			for l: Variant in c.lights:
				if is_instance_valid(l):
					var light: PointLight2D = l
					out[light] = c
	return out


func count() -> Vector3i:
	return Vector3i(_plain.size(), _alive.size(), SMALL_COLS * SMALL_ROWS + BIG_COLS * BIG_ROWS - _free_small.size() - _free_big.size())
