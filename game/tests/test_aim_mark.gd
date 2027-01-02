extends "res://tests/base_test.gd"
## AimMark3D's pictures (a whole ring, sixteen tips that differ, a tile's outline) and which of them what is in his hand asks for.

const WIDE: int = 40
const HIGH: int = 20
const Tall := preload("res://tests/test_tall.gd")


func run() -> Array[String]:
	_check_ring()
	_check_tips()
	_check_tile()
	_check_what()
	_check_at_work()
	_check_way()
	_check_under()
	_check_friend()
	return failures


## Every dot has one before and one after it, and no more: no gap, nowhere two thick.
func _check_ring() -> void:
	var dots: Array[Vector2i] = AimMark3D.oval(WIDE, HIGH)
	var next: Dictionary[int, int] = {}
	for d: Vector2i in dots:
		var by: int = 0
		for y: int in range(-1, 2):
			for x: int in range(-1, 2):
				by += int(Vector2i(x, y) != Vector2i.ZERO and dots.has(d + Vector2i(x, y)))
		next[by] = next.get(by, 0) + 1
	check(next.keys() == [2], "the ring is whole and one dot thick (neighbours: %s)" % next)
	check(dots.has(Vector2i(WIDE, 0)) and dots.has(Vector2i(0, -HIGH)), "as wide and as high as asked")


func _check_tips() -> void:
	var seen: Dictionary[Array, int] = {}
	for way: int in AimMark3D.WAYS:
		var dots: Array[Vector2i] = AimMark3D.tip(way, WIDE, HIGH)
		var sum: Vector2 = Vector2.ZERO
		var far: float = 0.0
		var to: Vector2 = Vector2.from_angle(way * TAU / AimMark3D.WAYS)
		for d: Vector2i in dots:
			sum += Vector2(d)
			far = maxf(far, Vector2(d).dot(to))
		seen[dots] = way
		var on: float = 1.0 / (to / Vector2(WIDE, HIGH)).length()
		check(absf(far - on - AimMark3D.TIP_LONG + AimMark3D.TIP_IN) < 2.0, "way %d: its point is before the ring (%.1f, the ring %.1f)" % [way, far, on])
		check(absf((sum / dots.size()).angle_to(to)) < deg_to_rad(12.0), "way %d: it lies that way of him" % way)
		var other: Array[Vector2i] = AimMark3D.tip(posmod(AimMark3D.WAYS / 2 - way, AimMark3D.WAYS), WIDE, HIGH)
		check(dots.size() == other.size() and dots.all(func(d: Vector2i) -> bool: return other.has(Vector2i(-d.x, d.y))), "way %d: the one across is its mirror" % way)
	check(seen.size() == AimMark3D.WAYS, "sixteen pictures")
	# The hollow one where only his skills still go (Pad.kept_way): beside the whole one, the same tip with its middle dark; the whole one as without it.
	var bright: Array[int] = []
	var both: Image = AimMark3D.ring_picture(8, WIDE, HIGH, 12)
	var mid: Vector2i = both.get_size() / 2
	for way: int in [8, 12] as Array[int]:
		var dots: Array[Vector2i] = AimMark3D.tip(way, WIDE, HIGH)
		bright.append(dots.filter(func(d: Vector2i) -> bool: return both.get_pixelv(mid + d) == AimMark3D.ON_BRIGHT).size())
		if way == 8:
			check_eq(bright[0], dots.size(), "the whole tip: all of it bright")
	check(bright[1] > 20 and bright[1] < bright[0] * 0.75, "the hollow one: its edge alone (%s dots)" % [bright])


func _check_tile() -> void:
	var was: MapCam = MapCam.now
	MapCam.now = MapCam.MA
	var to: PackedVector2Array = AimMark3D.corners([0.0, 0.0, 0.0, 0.0])
	check(to == PackedVector2Array([Vector2(0, -22), Vector2(44, 0), Vector2(0, 22), Vector2(-44, 0)]), "a level tile, two dots a step (%s)" % to)
	var up: PackedVector2Array = AimMark3D.corners([0.5, 0.0, 0.0, 0.0])
	check(up[0].y < to[0].y and up[2] == to[2], "a corner that is higher is drawn higher")
	check(AimMark3D.seen_way(Vector2(1, 1)) == 4 and AimMark3D.seen_way(Vector2(1, -1)) == 0, "the way on the picture is turned with the ground (%d, %d)" % [
		AimMark3D.seen_way(Vector2(1, 1)), AimMark3D.seen_way(Vector2(1, -1))])
	MapCam.now = was
	var side: Array[Vector2i] = AimMark3D.line(Vector2i(0, -22), Vector2i(44, 0))
	check(side.size() == 45 and side[0] == Vector2i(0, -22) and side[44] == Vector2i(44, 0), "from corner to corner")


func _check_what() -> void:
	var p: Player = Player.new()
	add_node(p)
	p.data = WorldData.new(Vector2i(20, 20))
	p.sim_position = Vector2(160, 168)
	var cell: Vector2i = Vector2i(11, 10)
	var rows: Dictionary[StringName, AimMark3D.What] = {&"sword": AimMark3D.What.WAY, &"bow": AimMark3D.What.WAY, &"holy_light": AimMark3D.What.WAY,
		&"sickle": AimMark3D.What.WAY, &"pickaxe": AimMark3D.What.WAY, &"axe": AimMark3D.What.TILE, &"hoe": AimMark3D.What.TILE, &"torch": AimMark3D.What.TILE,
		&"holy_water": AimMark3D.What.TILE, &"log": AimMark3D.What.WAY}
	for id: StringName in rows:
		p.inventory = Inventory.new()
		p.inventory.add(id, 1)
		check(p.inventory.selected_stack() != null and AimMark3D.what(p, null, cell, 0) == rows[id], "%s: %d" % [id, AimMark3D.what(p, null, cell, 0)])
	p.inventory = Inventory.new()
	check(AimMark3D.what(p, null, cell, 0) == AimMark3D.What.WAY, "an empty hand: the skills go that way")
	p.carrying_altar = true
	check(AimMark3D.what(p, null, cell, 0) == AimMark3D.What.NONE, "the altar in his arms has its own outline")


## A pick at a wall is for the wall, and a sickle at a crop for the crop, till a foe stands before it; and what he is at already goes on being shown.
func _check_at_work() -> void:
	var d: WorldData = WorldData.new(Vector2i(20, 20))
	var c: Vector2i = Vector2i(11, 10)
	var right: int = Combat.aim_code(Vector2.RIGHT)
	d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, 0))
	var p: Player = Player.new()
	add_node(p)
	p.setup(d, "miner", Vector2(c * Config.TILE) + Vector2(-9.0, 8.0))
	p.inventory = Inventory.new()
	p.inventory.add(&"pickaxe", 1)
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	check(AimMark3D.what(p, a, c, right) == AimMark3D.What.TILE, "a pick at a wall: the wall")
	a.spawn_heretic(p.sim_position + Vector2(8.0, 2.0))
	check(a.pick_points_at(p, &"pickaxe", right) and AimMark3D.what(p, a, c, right) == AimMark3D.What.WAY, "a foe before that wall: the blow's way")
	p.action_anim = RigData.Anim.AXE
	p.action_item = &"axe"
	p.action_aim = Combat.aim_code(Vector2.UP)
	check(AimMark3D.what(p, a, c, right) == AimMark3D.What.TILE and AimMark3D.code(p) == p.action_aim, "an axe that is already swung: its tile, its way, whatever he points at now")
	p.action_skill = Skills.PIERCING_ARROW
	check(AimMark3D.what(p, a, c, right) == AimMark3D.What.WAY, "a skill: its way")


## The tip goes where a blow or a shot begun in that moment does, with any thing in hand and none.
func _check_way() -> void:
	var p: Player = Player.new()
	add_node(p)
	for class_id: String in ["archer", "paladin"]:
		p.setup(WorldData.new(Vector2i(20, 20)), class_id, Vector2(160, 168))
		for id: StringName in [&"", &"log", &"sword", &"bow", &"pickaxe"] as Array[StringName]:
			p.inventory = Inventory.new()
			if not id.is_empty():
				p.inventory.add(id, 1)
			for i: int in 6:
				var mouse: Vector2 = p.sim_position + Vector2.from_angle(i * 1.1) * 30.0
				p._aim_past = Vector2(-4.0, -9.0)
				var held: ItemStack = p.inventory.selected_stack()
				var strikes: bool = held != null and Combat.attack_of(p, held.id) != null
				var f: NetProtocol.InputFrame = p.make_frame(Vector2i.ZERO, mouse, true, strikes, false, false, false, not strikes)
				check_eq(p.aims(), f.aim, "%s, '%s' in hand, way %d" % [class_id, id, i])
				p.clear_input_buffer()


## An attack's warning is over all of it, and it over what else is half clear on the ground.
func _check_under() -> void:
	var mark: AimMark3D = AimMark3D.new()
	add_node(mark)
	mark.setup(null)
	for n: Node in mark.get_children():
		var m: MeshInstance3D = n as MeshInstance3D
		var look: ShaderMaterial = m.material_override
		check(look.render_priority == AimMark3D.TURN and look.shader.code.contains("aim_mark.gdshaderinc"), "a sheet of it is drawn in its turn")
	check(mark._mats.size() == mark.get_child_count(), "and all of them are told where the warnings lie")
	check(FileAccess.get_file_as_string("res://view3d/aim_mark.gdshaderinc").contains("1.0 - warned(map)"), "where they give way")


## Whom the heal goes to has a ring within the player's own, and the flat oval AllyMark lays on the map is not drawn while the ground is turned.
func _check_friend() -> void:
	var high: int = AimMark3D.FRIEND / 2
	var img: Image = AimMark3D.friend_picture(AimMark3D.FRIEND, high)
	var mid: Vector2i = img.get_size() / 2
	var own: Array[Vector2i] = AimMark3D.oval(WIDE, HIGH)
	var bright: int = 0
	var out: bool = false
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			bright += int(c.b > 0.5)
			out = out or c != Color(0, 0, 0, 0) and own.has(Vector2i(x, y) - mid)
	check(bright == AimMark3D.oval(AimMark3D.FRIEND, high).size() and not out, "the friend's ring is whole and does not touch his own (%d dots)" % bright)
	var was: MapCam = MapCam.now
	var p: Player = Player.new()
	add_node(p)
	var mark: AllyMark = AllyMark.new()
	add_node(mark)
	mark.show_for(p)
	check(mark.visible and mark.sprite.visible, "through the game's own camera it is as it was")
	MapCam.now = MapCam.MA
	mark.show_for(p, true)
	check(mark.visible and mark.dim and not mark.sprite.visible, "in the turned look it says whose, and AimMark3D draws it")
	MapCam.now = was
	mark.show_for(p)
	check(mark.sprite.visible, "and back")
	var ground: Ground3D = Ground3D.new()
	var rings: AimMark3D = AimMark3D.new()
	add_node(rings)
	rings.setup(ground)
	MapCam.now = MapCam.MA
	for refused: bool in [false, true]:
		mark.show_for(p, refused)
		rings.follow_friends([mark] as Array[AllyMark], p)
		check_eq(rings.friends[0].visible, not refused, "his own ring while a heal would go to him, none while he needs none")
	rings.follow_friends([mark] as Array[AllyMark], null)
	check(rings.friends[0].visible, "a friend who needs none has the pale one")
	_check_raised(rings, p)
	MapCam.now = was


## The ring round one who is to be raised goes round all of him: he lies there, or is on one knee.
func _check_raised(rings: AimMark3D, p: Player) -> void:
	var mark: AllyMark = AllyMark.new(true)
	add_node(mark)
	mark.show_for(p)
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	for down: String in ["", "death", "down"]:
		TallSheet._known = {}
		p.character.be_tall(false)
		if not down.is_empty():
			var of: Dictionary = Tall.said({"idle": [1, 24.0, 0.0], down: [2, 24.0, 0.0]})
			of["anims"][down]["enter"] = 1.0
			TallSheet._known[Thief.look(p.character.class_id)] = TallSheet.made(Tall.picture(of), of, "test")
		p.character.be_tall(not down.is_empty())
		rings.follow_friends([mark] as Array[AllyMark], null)
		var ring: Variant = (rings.friends[0].material_override as ShaderMaterial).get_shader_parameter(&"drawn")
		check_eq(ring, rings._friend_ring_of(AimMark3D.FRIEND if down == "down" else AimMark3D.FALLEN), "raised, with '%s' to show him by" % down)
	p.character.be_tall(false)
	TallSheet._known = kept
	mark.queue_free()
