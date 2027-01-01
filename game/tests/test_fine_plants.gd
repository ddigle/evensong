extends "res://tests/base_test.gd"
## The fine pictures of what grows and what was dropped, for the turned look (view3d/fine_plants.gd, fine_drops.gd): every crop at every stage and every herb of the open has one of its own on the
## sheet, nothing else has, and a plant stays the plant it is.


func run() -> Array[String]:
	var sheet: Image = FinePlants.sheet().get_image()
	check_eq(sheet.get_size(), Vector2i(FinePlants.WET_MOUND + 1, (Farming.KIND_COUNT - 1) * FinePlants.VARIANTS) * FinePlants.CELL, "the sheet's size")
	var s: Sprite2D = Sprite2D.new()
	var seen: Dictionary[Rect2, String] = {}
	for kind: int in range(1, Farming.KIND_COUNT):
		var row: Array[String] = []
		for wet: bool in [false, true] as Array[bool]:
			for stage: int in Farming.STAGES + 1:
				var f: Farming.Field = Farming.Field.new(kind, mini(stage, Farming.STAGES - 1), wet, false, stage == Farming.STAGES)
				s.texture = FieldView.crop_sheet(wet)
				s.region_enabled = true
				s.region_rect = Rect2(FieldView.crop_region(f))
				_check_cell(s, sheet, seen, "%d at %s" % [kind, "%d" % stage if stage > 0 or not wet else "0, watered"])
		s.region_enabled = false
		s.texture = ItemView.world_picture(Farming.HERBS[kind])
		_check_cell(s, sheet, seen, "%s in the open" % Farming.HERBS[kind])
	check_eq(seen.size(), (Farming.KIND_COUNT - 1) * (FinePlants.WET_MOUND + 1), "each has its own")
	for i: int in (Farming.KIND_COUNT - 1) * FinePlants.VARIANTS * (FinePlants.WET_MOUND + 1):
		var at: Vector2i = Vector2i(i % (FinePlants.WET_MOUND + 1), i / (FinePlants.WET_MOUND + 1))
		_check_whole(sheet, Rect2i(at * FinePlants.CELL, Vector2i.ONE * FinePlants.CELL), "the plant at %s" % at)
	for id: StringName in WorldItems.GATHERABLES:
		s.texture = ItemView.world_picture(id)
		check_eq(FinePlants.cell_of(s).has_area(), Farming.HERBS.has(id), "%s in the open" % id)
	for id: StringName in [&"wild_healing", &"seed_healing"] as Array[StringName]:
		s.texture = ItemIcons.texture_for(id)
		check(not FinePlants.cell_of(s).has_area(), "%s dropped is what was dropped" % id)
	s.texture = ItemView.world_picture(&"wild_buff")
	var rows: Dictionary[float, bool] = {}
	var over: Dictionary[bool, bool] = {}
	for x: int in 40:
		s.position = FieldView.crop_position(Vector2i(x, 7))
		rows[FinePlants.cell_of(s).position.y] = true
		over[FinePlants.turned(s)] = true
	check(rows.size() == FinePlants.VARIANTS and over.size() == 2, "by the tile it is one of %d, some turned over" % FinePlants.VARIANTS)
	_check_finds(s)
	s.free()
	_check_drops()
	_check_dropped()
	_check_corners()
	_check_flies()
	_check_feet()
	return failures


## A stone or a mushroom of the open: each kind and each of its three is another picture, whole within its cell and on its foot; what was dropped is none.
func _check_finds(s: Sprite2D) -> void:
	var sheet: Image = FineFinds.sheet().get_image()
	check_eq(sheet.get_size(), Vector2i(FineFinds.WAYSTONE + 1, FineFinds.VARIANTS) * FineFinds.CELL, "the finds' sheet")
	check_eq(FineFinds.WAYSTONE, FineFinds.KINDS.size(), "the waystones after them")
	var pictures: Dictionary[PackedByteArray, bool] = {}
	for i: int in FineFinds.KINDS.size() * FineFinds.VARIANTS:
		var at: Vector2i = Vector2i(i % FineFinds.KINDS.size(), i / FineFinds.KINDS.size())
		var one: Image = sheet.get_region(Rect2i(at * FineFinds.CELL, Vector2i.ONE * FineFinds.CELL))
		pictures[one.get_data()] = true
		var used: Rect2i = one.get_used_rect()
		check(used.size.x >= 20 and used.size.x <= 34 and used.size.y >= 10 and used.size.y <= 28 and used.end.y == FineFinds.CELL - 2, "%s, %d: no larger than it should be, on its foot (%s)" % [FineFinds.KINDS[at.x], at.y, used])
		check(absi(used.position.x + used.end.x - FineFinds.CELL) <= 1, "%s, %d: in the middle (%s)" % [FineFinds.KINDS[at.x], at.y, used])
	check_eq(pictures.size(), FineFinds.KINDS.size() * FineFinds.VARIANTS, "each another picture")
	s.texture = RareZoneView.picture()
	var tall: Dictionary[Rect2, bool] = {}
	for x: int in 40:
		s.position = FieldView.crop_position(Vector2i(x, 7))
		var of: Rect2 = FineFinds.cell_of(s)
		if tall.has(of):
			continue
		tall[of] = true
		var used: Rect2i = sheet.get_region(Rect2i(of)).get_used_rect()
		check(of.position.x == FineFinds.WAYSTONE * FineFinds.CELL and used.size.y >= 26 and used.size.y <= 34 and used.end.y == FineFinds.CELL - 2, "a waystone is over his knee and under his chin, on its foot (%s)" % used)
		var wick: Vector2 = FineFinds.top(of) / FineFinds.DOT
		check(wick.y == FineFinds.CELL - used.position.y and absf(wick.x) <= 3.0, "its candle is its top (%s)" % wick)
	check_eq(tall.size(), FineFinds.VARIANTS, "three of them")
	for id: StringName in WorldItems.GATHERABLES:
		s.texture = ItemView.world_picture(id)
		var rows: Dictionary[float, bool] = {}
		for x: int in 40:
			s.position = FieldView.crop_position(Vector2i(x, 7))
			var cell: Rect2 = FineFinds.cell_of(s)
			if FineFinds.KINDS.has(id):
				check(cell.position.x == FineFinds.KINDS.find(id) * FineFinds.CELL and Rect2(Vector2.ZERO, sheet.get_size()).encloses(cell), "%s: its own column (%s)" % [id, cell])
			rows[cell.position.y if cell.has_area() else -1.0] = true
		check(rows.size() == FineFinds.VARIANTS if FineFinds.KINDS.has(id) else rows.has(-1.0) and rows.size() == 1, "%s: one of %d by its tile, or none (%s)" % [id, FineFinds.VARIANTS, rows.keys()])
		check(FineFinds.KINDS.has(id) or FinePlants.cell_of(s).has_area() or id == &"herb_clump", "%s has a fine picture" % id)
	for id: StringName in [&"stone_a", &"mushroom_c"] as Array[StringName]:
		s.texture = ItemIcons.texture_for(id)
		check(not FineFinds.cell_of(s).has_area(), "%s dropped is what was dropped" % id)


## Two like px that meet at a corner of another fill it, at each of the four alike; and the outline goes by what can be seen, not by the colour of what cannot.
func _check_corners() -> void:
	var im: Image = Image.create_empty(3, 3, false, Image.FORMAT_RGBA8)
	im.fill(Color.BLUE)
	for at: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)] as Array[Vector2i]:
		im.set_pixelv(at, Color.RED)
	im.set_pixel(2, 1, Color.GREEN)
	for turns: int in 4:
		for times: int in [2, 3] as Array[int]:
			var out: Image = FineDrops.twice(im) if times == 2 else FineDrops.finer(im)
			for i: int in turns:
				out.rotate_90(COUNTERCLOCKWISE)
			var middle: Image = out.get_region(Rect2i(times, times, times, times))
			var red: int = 0
			for k: int in times * times:
				red += int(middle.get_pixel(k % times, k / times) == Color.RED)
			check(red == 1 and middle.get_pixel(0, 0) == Color.RED and middle.get_pixel(times - 1, times - 1) == Color.BLUE, "%d times, turned %d times: one corner (%d)" % [times, turns, red])
		im.rotate_90(CLOCKWISE)
	for id: StringName in [&"bow", &"wild_poison"] as Array[StringName]:
		var icon: Image = LightGen.to_rgba8(ItemIcons.texture_for(id).get_image())
		var bare: Image = icon.duplicate()
		for y: int in icon.get_height():
			for x: int in icon.get_width():
				if icon.get_pixel(x, y).a == 0.0:
					bare.set_pixel(x, y, Color(0, 0, 0, 0))
		check(_seen(FineDrops.finer(icon)) == _seen(FineDrops.finer(bare)) and _seen(FineDrops.twice(icon)) == _seen(FineDrops.twice(bare)), "%s: its outline" % id)


static func _seen(im: Image) -> PackedByteArray:
	var out: PackedByteArray = []
	for y: int in im.get_height():
		for x: int in im.get_width():
			out.append(im.get_pixel(x, y).a8)
	return out


## What flies to the hand: in whole dots an icon's own ones, twice as many till it is nearly there; anywhere else the icon as it was, only smaller there.
func _check_flies() -> void:
	var ground: Ground3D = Ground3D.new()
	for look: MapCam in [MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		var t: Takes3D = add_node(Takes3D.new()) as Takes3D
		t.setup(ground, func() -> float: return 0.0)
		var p: Player = Player.new()
		t._throw(&"log", Vector2(20.0, 20.0))
		var pic: Sprite3D = t.flying[0].pic
		t.follow(p, Takes3D.SEC * 0.3)
		var first: ShaderMaterial = pic.material_override as ShaderMaterial
		t.follow(p, Takes3D.SEC * 0.5)
		var then: ShaderMaterial = pic.material_override as ShaderMaterial
		if look.dotted:
			var wide: int = pic.texture.get_width()
			check_eq([_wide(first), _wide(then)], [wide * 2, wide], "in the picture's dots, smaller in the hand")
		else:
			check(first == null and then == null and pic.scale.x < 1.0, "a picture of its own size")
		p.free()
	MapCam.use(MapCam.OLD)


static func _wide(m: ShaderMaterial) -> int:
	var icon: Texture2D = m.get_shader_parameter(&"icon")
	return icon.get_width()


## A dropped thing: its icon with the steps smoothed and nothing else: the middle dots are its own px, no colour is new, and a lone px, a row and a block keep
## their shape.
## No clump of the village's plants stands on a ruler's edge (FieldPlants.frayed): only its edge changes, and always the same way.
func _check_feet() -> void:
	var c: Vector2i = FieldPlants.CELL
	var all: Image = Image.create_empty(c.x * 3, c.y * 2, false, Image.FORMAT_RGBA8)
	all.fill_rect(Rect2i(4, 12, 40, 20), Color.GREEN)  # a box on its cell's foot, and a heap whose every step is short, one high dot among them
	for i: int in 8:
		all.fill_rect(Rect2i(c.x + 4 + i * 3, c.y + 10 + absi(i - 4) * 2, 3, 4), Color.GREEN)
	all.fill_rect(Rect2i(c.x * 2 + 8, c.y + 31, 30, 1), Color.GREEN)  # no more than a line
	var got: Image = FieldPlants.frayed(all)
	check(got.get_data() == FieldPlants.frayed(all).get_data(), "the same leaves each time")
	var feet: PackedInt32Array = []
	var grew: int = 0
	var deep: int = 0
	for y: int in all.get_height():
		for x: int in all.get_width():
			if got.get_pixel(x, y).a > all.get_pixel(x, y).a:
				grew += 1
			elif got.get_pixel(x, y).a < all.get_pixel(x, y).a and Rect2i(4 + 3, 12, 40 - 6, 20 - 3).has_point(Vector2i(x, y)):
				deep += 1
	check_eq(grew, 0, "nothing is added")
	check_eq(deep, 0, "the clump itself is whole")
	for x: int in range(4, 44):
		var y: int = c.y - 1
		while got.get_pixel(x, y).a == 0.0:
			y -= 1
		feet.append(y)
	var run: int = 1
	var longest: int = 1
	for i: int in range(1, feet.size()):
		run = run + 1 if feet[i] == feet[i - 1] else 1
		longest = maxi(longest, run)
	check(longest < FieldPlants.LEVEL, "its foot is level for %d dots at most" % longest)
	check(feet.has(c.y - 1), "and still stands on the ground")
	var heap: Rect2i = Rect2i(c.x, c.y, c.x, c.y)
	check(got.get_region(heap).get_data() == all.get_region(heap).get_data(), "one with no level edge stays as it was")


func _check_drops() -> void:
	for id: StringName in [&"log", &"sword", &"herb_clump", &"potion_healing"] as Array[StringName]:
		var icon: Image = LightGen.to_rgba8(ItemIcons.texture_for(id).get_image())
		var fine: Image = FineDrops.finer(icon)  # a renderer without a window keeps a texture's first px (none here), whatever it is given later
		check(fine.get_size() == icon.get_size() * FineDrops.TIMES and Vector2(fine.get_size()) == FineDrops.of(ItemIcons.texture_for(id)).get_size(), "%s: its size" % id)
		var colours: Dictionary[Color, bool] = {}
		var other: int = 0
		var turned: int = 0
		for y: int in icon.get_height():
			for x: int in icon.get_width():
				colours[icon.get_pixel(x, y)] = true
				other += int(fine.get_pixel(x * 3 + 1, y * 3 + 1) != icon.get_pixel(x, y))
		for y: int in fine.get_height():
			for x: int in fine.get_width():
				turned += int(fine.get_pixel(x, y).a8 + icon.get_pixel(x / 3, y / 3).a8 > 0 and fine.get_pixel(x, y) != icon.get_pixel(x / 3, y / 3))
				if fine.get_pixel(x, y).a > 0.0 and not colours.has(fine.get_pixel(x, y)):
					other += 1
		check(other == 0 and turned > 40, "%s: smoothed (%d dots) out of its own colours (%d others)" % [id, turned, other])
	var plain: Image = Image.create_empty(5, 5, false, Image.FORMAT_RGBA8)
	plain.fill_rect(Rect2i(1, 1, 3, 1), Color.RED)
	plain.fill_rect(Rect2i(2, 3, 1, 1), Color.BLUE)
	var out: Image = FineDrops.finer(plain)
	for y: int in 15:
		for x: int in 15:
			check(out.get_pixel(x, y) == plain.get_pixel(x / 3, y / 3), "a row and a lone px are as they were (%d, %d)" % [x, y])


## What was dropped: what fits a palm as many dots as its icon has px, the rest twice as many with an outline of one dot; where the rules have it.
func _check_dropped() -> void:
	MapCam.use(MapCam.MA)
	for id: StringName in ItemDB.ids():
		var icon: Texture2D = ItemIcons.texture_for(id)
		if icon == null:
			continue
		var tex: Texture2D = FineDrops.dropped(id)
		check_eq(tex.get_size(), icon.get_size() * 2.0 if FineDrops.big(id) else icon.get_size() + Vector2(2.0, 2.0), "%s: its size" % id)
		if not FineDrops.big(id):
			_check_rim(id, LightGen.to_rgba8(icon.get_image()))
		var feet: Vector3 = FineDrops.feet(tex)
		check(feet.y > 1.0 and absf(feet.x) + feet.y / 2.0 <= FineDrops.box(tex).size.x / 2.0 + 0.01, "%s: how wide it lies on the ground (%s)" % [id, feet])
		var at: Vector2 = Vector2(200.0, 120.0)
		var shown: Vector2 = MapCam.now.in_picture(FineDrops.foot(tex, at) - at) * Vector2(1.0, sin(MapCam.now.angle)) + FineDrops.box(tex).get_center()
		check(shown.length() < 0.27 * FineDrops.box(tex).size.y and is_zero_approx(shown.x), "%s: about its place (%s)" % [id, shown])
	var hands: PackedInt32Array = []
	for id: StringName in [&"log", &"sword_t1", &"boss_relic", &"stone_a", &"money", &"crystal_ice", &"potion_healing", &"torch", &"meat"] as Array[StringName]:
		hands.append(int(FineDrops.big(id)))
	check_eq(hands, PackedInt32Array([1, 1, 1, 1, 0, 0, 0, 0, 0]), "a log, a sword, a relic and a stone take both hands")
	# a dark square with a light middle, and a dark line two dots wide beside it
	var im: Image = Image.create_empty(12, 8, false, Image.FORMAT_RGBA8)
	im.fill_rect(Rect2i(0, 0, 8, 8), Color.BLACK)
	im.fill_rect(Rect2i(2, 2, 4, 4), Color.WHITE)
	im.fill_rect(Rect2i(10, 0, 2, 8), Color.BLACK)
	var out: Image = FineDrops.thinned(im)
	check_eq(out.get_region(Rect2i(0, 0, 9, 8)).get_used_rect(), Rect2i(1, 1, 6, 6), "an outline of two dots is one")
	check(out.get_pixel(1, 1) == Color.BLACK and out.get_pixel(2, 2) == Color.WHITE, "and nothing else")
	check_eq(out.get_region(Rect2i(9, 0, 3, 8)).get_used_rect(), Rect2i(1, 0, 2, 8), "a line alone stays")
	for id: StringName in ItemDB.ids():
		if FineDrops.big(id) and ItemIcons.texture_for(id) != null:
			var whole: Image = FineDrops.twice(LightGen.to_rgba8(ItemIcons.texture_for(id).get_image()))
			check_eq(_pieces(FineDrops.thinned(whole)), _pieces(whole), "%s: nothing of it comes apart" % id)
	MapCam.use(MapCam.OLD)


## What fits a palm has a light line over it and on its left, a dot wide, and is else the icon itself.
func _check_rim(id: StringName, icon: Image) -> void:
	var out: Image = FineDrops.rimmed(icon)
	var wrong: int = 0
	var lit: int = 0
	for i: int in out.get_width() * out.get_height():
		var p: Vector2i = Vector2i(i % out.get_width(), i / out.get_width())
		var was: Vector2i = p - Vector2i.ONE
		var here: bool = FineDrops._there(icon, was)
		var beside: bool = FineDrops._there(icon, was + Vector2i.DOWN) or FineDrops._there(icon, was + Vector2i.RIGHT)
		var c: Color = out.get_pixelv(p)
		lit += int(not here and beside)
		wrong += int(c != icon.get_pixelv(was) if here else c != FineDrops.RIM if beside else c.a8 > 0)
	check(wrong == 0 and lit > 12, "%s: a line of %d dots on it, %d dots are wrong" % [id, lit, wrong])


## How many pieces `im` is in (dots that touch, by a corner too, are one).
func _pieces(im: Image) -> int:
	var left: Dictionary[Vector2i, bool] = {}
	for i: int in im.get_width() * im.get_height():
		var p: Vector2i = Vector2i(i % im.get_width(), i / im.get_width())
		if im.get_pixelv(p).a8 > 0:
			left[p] = true
	var pieces: int = 0
	while not left.is_empty():
		pieces += 1
		var at: Array[Vector2i] = [left.keys()[0]]
		left.erase(at[0])
		while not at.is_empty():
			var p: Vector2i = at.pop_back()
			for by: Vector2i in FineDrops.ROUND:
				if left.erase(p + by):
					at.append(p + by)
	return pieces


## The plant `s` shows is on the sheet: whole within its cell, on its foot.
func _check_cell(s: Sprite2D, sheet: Image, seen: Dictionary[Rect2, String], what: String) -> void:
	s.position = FieldView.crop_position(Vector2i(3, 4))
	var cell: Rect2 = FinePlants.cell_of(s)
	if not check(cell.has_area() and Rect2(Vector2.ZERO, sheet.get_size()).encloses(cell), "%s: on the sheet (%s)" % [what, cell]):
		return
	var of_it: String = seen.get(cell, what)
	check(of_it == what, "%s: not the one of %s" % [what, of_it])
	seen[cell] = what
	_check_whole(sheet, Rect2i(cell), what)


func _check_whole(sheet: Image, cell: Rect2i, what: String) -> void:
	var used: Rect2i = sheet.get_region(cell).get_used_rect()
	check(used.size.x > 12 and used.size.y > 6 and used.end.y >= FinePlants.CELL - 5 and used.position.y > 0 and used.position.x > 0 and used.end.x < FinePlants.CELL,
		"%s: a plant on its foot, whole (%s)" % [what, used])
