extends "res://tests/base_test.gd"
## 2-2c, the front village (R92: of the worlds made before the oak village, tests/test_oak_village.gd; game-concept §14 ● R68, gameplay-design §3.1; world/village.gd, world/village_view.gd): a world made with
## the village gets it stamped at the start, the altar on its plaza at the map's middle and the start soil in the garden in front of the
## well (the person's choice), the rest of the generator off it; without it the world is unchanged. Its buildings and walls block walking
## and lines, its stream walking only; its floor is walkable but takes no field, and the altar lifted off its spot leaves the floor. The
## spawn slots on the plaza are standable and a player walks out of the village from each, a save or a world sent to a joiner (both
## WorldSnapshot.raw_bytes) keeps the village, and the view draws it on such a map only. A storage chest goes down on the village's free
## ground, in sight. Nothing spawns in the strip by the stream nobody can walk to.

const SEED: int = 4242
const NewWorldsTest := preload("res://tests/test_new_worlds.gd")
const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const B := preload("res://tests/test_building.gd")


func run() -> Array[String]:
	_check_generation()
	_check_cells()
	_check_altar_and_slots()
	_check_chest()
	_check_closed_strip()
	_check_merchant_in_sight()
	_check_round_trip()
	await _check_view()
	await _check_behind_main()
	return failures


func _village_world() -> WorldData:
	return SurfaceGen.generate(SEED, Config.MAP_SIZE, Village.Kind.FRONT)


func _check_generation() -> void:
	var plain: WorldData = SurfaceGen.generate(SEED)
	check(not Village.present(plain), "a world made without the village has none")
	check_eq(SurfaceGen.generate(SEED, Config.MAP_SIZE, Village.Kind.NONE).content_hash(), plain.content_hash(), "village off = the old world")
	var d: WorldData = _village_world()
	if not check(Village.present(d), "a world made with the village holds it"):
		return
	check_eq(d.content_hash(), _village_world().content_hash(), "the same seed makes the same village world")
	check_eq(d.altar_rect, plain.altar_rect, "the altar starts where it would without the village (the map's middle)")
	check_eq(d.altar_rect, Village.altar_home(d), "on the village's plaza")
	var l: Village.Layout = Village.layout(Village.Kind.FRONT)
	var o: Vector2i = Village.origin_of(d)
	var counts: Dictionary[int, int] = {}
	var r: Rect2i = Village.rect(d)
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var p: int = d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y))
			counts[p] = counts.get(p, 0) + 1
	check_eq(counts.get(WorldData.PLACEABLE_VILLAGE, 0), l.solid.size(), "every solid cell stamped")
	check_eq(counts.get(WorldData.PLACEABLE_VILLAGE_WATER, 0), l.water.size(), "every water cell stamped")
	check_eq(counts.get(WorldData.PLACEABLE_VILLAGE_FLOOR, 0), l.floor_cells.size(), "every floor cell stamped")
	check(l.soil.size() >= 6, "the garden has start soil")
	var soil_ok: bool = true
	for c: Vector2i in l.soil:
		soil_ok = soil_ok and d.terrain_at(o + c) == Terrain.SOIL and Farming.in_light(d, o + c)
	check(soil_ok, "the start soil is tilled and inside the altar's light")
	# steps 3-6 keep off the village
	var entrance: Rect2i = SurfaceGen.entrance_rect(d)
	check(entrance.has_area() and not entrance.intersects(r.grow(1)), "the dungeon entrance lies outside the village")
	var clean: bool = true
	for y: int in range(r.position.y - 1, r.end.y + 1):
		for x: int in range(r.position.x - 1, r.end.x + 1):
			var c: Vector2i = Vector2i(x, y)
			if d.get_value(WorldData.Layer.VEGETATION, c) != 0 or d.terrain_at(c) == Terrain.ASH \
					or d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE:
				clean = false
	check(clean, "no gatherable, ash or tree on or next to the village")
	check(not RareZone.site_ok(d, Village.rect(d).get_center(), 3), "no rare zone on the village")
	check_eq(DecorView.pick(d, o + l.anchor + Vector2i(4, 4)), -1, "the ground decor keeps off the village")


func _check_cells() -> void:
	var d: WorldData = _village_world()
	var l: Village.Layout = Village.layout(Village.Kind.FRONT)
	var o: Vector2i = Village.origin_of(d)
	var solid: Vector2i = o + l.solid[0]
	var water: Vector2i = o + l.anchor
	check(Movement.is_blocked(d, solid) and Combat.blocks_line(d, solid), "a building blocks walking and a shot")
	check(Movement.is_blocked(d, water) and not Combat.blocks_line(d, water), "the stream blocks walking, not a shot")
	var walk: bool = true
	for c: Vector2i in l.floor_cells:
		walk = walk and not Movement.is_blocked(d, o + c)
	check(walk, "the village floor (paths, cobble, bridge) is walkable")
	# the floor takes no field; the garden's grass does
	var floor_lit: Vector2i = Walls.NO_CELL
	for c: Vector2i in l.floor_cells:
		if Farming.in_light(d, o + c) and d.terrain_at(o + c) == Terrain.GRASS:
			floor_lit = o + c
			break
	if check(floor_lit != Walls.NO_CELL, "lit village floor exists"):
		var feet: Vector2 = _feet_beside(floor_lit)
		check_eq(Farming.till_refusal(d, feet, floor_lit), Building.WHY_PAVED, "no field on the village floor")
		check_eq(Building.refusal(d, feet, Building.STONE_WALL, floor_lit, 99), Building.WHY_PAVED, "no wall on the village floor")
		check_eq(Building.refusal(d, feet, Building.STONE_FLOOR, floor_lit, 99), Building.WHY_PAVED, "no floor piece on it")
		var inv: Inventory = Inventory.new()
		inv.add(&"torch", 1)
		check_ne(WorldItems.place(d, feet, inv, 0, floor_lit).why, "", "no torch put down on it")
		inv.add(&"stone_a", 3)
		check_eq(WorldItems.drop(d, feet, inv, 1, 1, floor_lit).why, "", "an item may be dropped on it")
		check(WorldItems.bag_spot_ok(d, floor_lit), "a death bag may lie on the village floor")
		check_eq(Village.under(d, floor_lit), WorldData.PLACEABLE_VILLAGE_FLOOR, "the floor comes back under a bag or the merchant")
	var grass: Vector2i = Walls.NO_CELL
	var r: Rect2i = Village.rect(d)
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var c: Vector2i = Vector2i(x, y)
			if grass == Walls.NO_CELL and d.terrain_at(c) == Terrain.GRASS and Farming.in_light(d, c) \
					and d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE:
				grass = c
	if check(grass != Walls.NO_CELL, "the garden leaves grass to till in the light"):
		check_eq(Farming.till_refusal(d, _feet_beside(grass), grass), "", "the garden's grass can be tilled")
	check_eq(Village.under(d, Vector2i(1, 1)), WorldData.PLACEABLE_NONE, "outside the village nothing comes back")
	check(EditLog.check(d, EditLog.WorldEdit.new(WorldData.Layer.FLOOR, o + l.floor_cells[0], Terrain.SOIL)) != "",
		"the debug floor edit leaves the village alone")


## Feet a tile below `c`'s centre (in reach of it).
func _feet_beside(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 1.6)) * Config.TILE


func _check_altar_and_slots() -> void:
	var d: WorldData = _village_world()
	var home: Rect2i = d.altar_rect
	var centre: Vector2 = d.altar_center_px()
	var px: Rect2 = Rect2(Vector2(home.position * Config.TILE), Vector2(home.size * Config.TILE))
	var feet: Array[Vector2] = AltarMove.slot_feet(home, d)
	var ok: bool = feet.size() == Config.SPAWN_SLOTS.size()
	for f: Vector2 in feet:
		ok = ok and Movement.can_stand(d, f) and not px.intersects(Movement.feet_box(f))
	check(ok, "every spawn slot on the plaza is standable and off the altar")
	_check_walk_out(d, feet)
	check(WorldItems.reserved_feet(d).has(centre + Vector2(Village.layout(Village.Kind.FRONT).slots[0])), "the reserved feet are the plaza's slots")
	# lifted, the altar leaves the village floor; it may go back on its spot
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(d):
		EditLog.apply_to_data(d, e)
	d.refresh_altar_rect()
	check(not d.altar_rect.has_area(), "the altar is lifted")
	check_eq(d.get_value(WorldData.Layer.PLACEABLE, home.position), WorldData.PLACEABLE_VILLAGE_FLOOR, "its spot is village floor again")
	check_eq(AltarMove.place_refusal(d, home), "", "the altar may go back on its plaza")
	# put down elsewhere, its old slots on the plaza stay free: a station (nothing takes one away) may not keep it from coming back
	var away: Rect2i = Rect2i(Vector2i(88, 40), Config.ALTAR_FOOTPRINT)
	check_eq(AltarMove.place_refusal(d, away), "", "the altar goes down outside the village")
	for e: EditLog.WorldEdit in AltarMove.place_edits(away):
		EditLog.apply_to_data(d, e)
	d.refresh_altar_rect()
	for row: Array in [[&"workbench", Vector2i(60, 50), WorldItems.WHY_RESERVED], [&"anvil", Vector2i(60, 43), Building.WHY_SEALS]]:
		var id: StringName = row[0]
		var at: Vector2i = row[1]
		var inv: Inventory = Inventory.new()
		inv.add(id, 1)
		var why: String = WorldItems.WHY_REACH
		# playtest (craft-2): from north or south, where the footprint is the one centred on `at` (aimed east or west it runs away from the
		# placer's feet: WorldItems.place_rect_from, another footprint).
		for step: Vector2i in [Vector2i(0, 1), Vector2i(0, -1)]:
			if why in [WorldItems.WHY_REACH, WorldItems.WHY_BODY] and Movement.can_stand(d, Arena.spawn_feet(at + step)):
				why = WorldItems.place(d, Arena.spawn_feet(at + step), inv, 0, at).why
		check_eq(why, row[2], "the altar away: no %s on the plaza's slots" % id)
		# From east or west (its footprint away from the feet): still never over a reserved slot nor sealing one (refused, or put where
		# neither holds).
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0)]:
			var side_feet: Vector2 = Arena.spawn_feet(at + step)
			if not Movement.can_stand(d, side_feet):
				continue
			var side: Inventory = Inventory.new()
			side.add(id, 1)
			var rect: Rect2i = WorldItems.place_rect_from(WorldItems.placeable_in(side, 0), at, side_feet)
			var o: WorldItems.Outcome = WorldItems.place(d, side_feet, side, 0, at)
			var side_px: Rect2 = Rect2(Vector2(rect.position * Config.TILE), Vector2(rect.size * Config.TILE))
			var on_slot: bool = false
			for f: Vector2 in WorldItems.reserved_feet(d):
				on_slot = on_slot or side_px.intersects(Movement.feet_box(f))
			check(rect.size.x > 1 and (not o.ok() or not on_slot), "the altar away: %s from the side not on a plaza slot (%s)" % [id, o.why])
			check(o.ok() or o.why in [WorldItems.WHY_RESERVED, Building.WHY_SEALS, WorldItems.WHY_VILLAGE, WorldItems.WHY_BODY,
				WorldItems.WHY_SELF], "from the side: refused for the plaza or a body ('%s')" % o.why)


## From every spawn slot a player walks out of the village: one walk of 1 px steps between places where Movement.can_stand holds (the
## real rule, with the altar's side bands) from the village's edge reaches every slot (none boxed in between the well and the altar).
func _check_walk_out(d: WorldData, feet: Array[Vector2]) -> void:
	var t0: int = Time.get_ticks_msec()
	var r: Rect2i = Village.rect(d)
	var lo: Vector2i = r.position * Config.TILE + Vector2i(5, 4)  # feet places whose box lies in the village
	var hi: Vector2i = r.end * Config.TILE - Vector2i(5, 0)
	var w: int = hi.x - lo.x + 1
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(w * (hi.y - lo.y + 1))
	var queue: Array[Vector2i] = []
	for x: int in range(lo.x, hi.x + 1):
		for y: int in [lo.y, hi.y]:
			queue.append(Vector2i(x, y))
	for y: int in range(lo.y + 1, hi.y):
		for x: int in [lo.x, hi.x]:
			queue.append(Vector2i(x, y))
	var start: Array[Vector2i] = []
	for p: Vector2i in queue:
		if Movement.can_stand(d, Vector2(p)):
			seen[(p.y - lo.y) * w + p.x - lo.x] = 1
			start.append(p)
	queue = start
	var head: int = 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		for n: Vector2i in [p + Vector2i.RIGHT, p + Vector2i.LEFT, p + Vector2i.DOWN, p + Vector2i.UP]:
			if n.x < lo.x or n.x > hi.x or n.y < lo.y or n.y > hi.y:
				continue
			var k: int = (n.y - lo.y) * w + n.x - lo.x
			if seen[k] == 0 and Movement.can_stand(d, Vector2(n)):
				seen[k] = 1
				queue.append(n)
	var all_out: bool = true
	for f: Vector2 in feet:
		var q: Vector2i = Vector2i(f.round())
		if seen[(q.y - lo.y) * w + q.x - lo.x] == 0:
			all_out = false
			fail("spawn slot at %s is boxed in" % f)
	check(all_out, "a player walks out of the village from every spawn slot")
	note("walk-out flood %d places, %d ms" % [queue.size(), Time.get_ticks_msec() - t0])


## A storage chest at the altar's tier 0: one place at least in sight (not behind the chapel), also once a torch stands behind the chapel;
## never on the village floor, nor outside both the village and the light.
func _check_chest() -> void:
	var d: WorldData = _village_world()
	NewWorldsTest.put(d, Merchant.settle_edits(d))
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, Aim.feet_cell(AltarMove.slot_feet(d.altar_rect, d)[0]))
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(63, 41), WorldData.PLACEABLE_TORCH)
	var spot: Vector2i = NewWorldsTest.chest_spot(d, walk, NewWorldsTest.Sight.new(d))
	check(spot != Walls.NO_CELL, "a storage chest goes down in sight in the start village (at %s)" % spot)
	var r: Rect2i = Village.rect(d)
	var on_floor: int = 0
	var outside: int = 0
	for y: int in range(r.position.y - 3, r.end.y + 3):
		for x: int in range(r.position.x - 3, r.end.x + 3):
			var c: Vector2i = Vector2i(x, y)
			var rect: Rect2i = WorldItems.place_rect(WorldData.PLACEABLE_CHEST, c)
			var inv: Inventory = Inventory.new()
			inv.add(&"storage_chest", 1)
			if not WorldItems.place(d, Arena.spawn_feet(c + Vector2i.DOWN), inv, 0, c).ok():
				continue
			outside += 0 if r.encloses(rect) else 1
			for t: int in rect.size.x:
				on_floor += 0 if d.get_value(WorldData.Layer.PLACEABLE, rect.position + Vector2i(t, 0)) == WorldData.PLACEABLE_NONE else 1
	check_eq(on_floor, 0, "no chest on the village floor (R68)")
	check_eq(outside, 0, "no chest past the village's edge, outside the light")


## The grass between the stream and the east houses is closed on every side: neither the night's free spawns round a player on the plaza
## nor the herd put anyone there.
func _check_closed_strip() -> void:
	var d: WorldData = _village_world()
	var feet: Vector2 = AltarMove.slot_feet(d.altar_rect, d)[0]
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, Aim.feet_cell(feet))
	var a: Arena = Arena.new()
	a.setup(d, SEED)
	var herd: Creatures = Creatures.new()
	herd.setup(d, SEED, false)
	var p: Player = Player.new()
	p.setup(d, "paladin", feet)
	var ps: Array[Player] = [p]
	var alone: Array[Player] = []
	var strip: int = 0
	var herd_takes: int = 0
	var r: Rect2i = Village.rect(d)
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var c: Vector2i = Vector2i(x, y)
			if not walk.has(c) and Arena.terrain_can_stand(d, Arena.spawn_feet(c)):
				strip += 1
				herd_takes += 1 if herd.spawn_ok(Arena.spawn_feet(c), alone) else 0
	check(strip > 10, "the village has a closed strip (%d tiles)" % strip)
	check_eq(herd_takes, 0, "no creature is put in it")
	var came: int = 0
	var shut_in: int = 0
	for i: int in 1500:
		var h: HereticSim = a._try_spawn_free(ps)
		if h != null:
			came += 1
			shut_in += 0 if walk.has(Aim.feet_cell(h.pos)) else 1
		a.heretics.clear()
	check(came > 1000 and shut_in == 0, "no heretic of the night is put in it (%d of %d)" % [shut_in, came])
	p.free()
	# A house of the player's own outside the light: a closed door is a wall to them, so nobody comes up inside; with the door open one may.
	var field: WorldData = C.open_world(Vector2i(60, 60))
	for y: int in range(20, 30):
		for x: int in range(38, 48):
			if x == 38 or x == 47 or y == 20 or y == 29:
				B.put(field, Vector2i(x, y), Walls.KIND_DOOR if Vector2i(x, y) == Vector2i(42, 29) else Walls.KIND_STONE)
	var outside: Player = add_node(Player.new()) as Player
	outside.teleport(Vector2(30 * 16, 25 * 16))
	for open: bool in [false, true] as Array[bool]:
		if open:
			B.put(field, Vector2i(42, 29), Walls.KIND_DOOR_OPEN)
		var night: Arena = K.kind_arena(field)
		var inside: int = 0
		for i: int in 600:
			var one: HereticSim = night._try_spawn_free([outside] as Array[Player])
			inside += 1 if one != null and Rect2i(39, 21, 8, 8).has_point(Aim.feet_cell(one.pos)) else 0
			night.heretics.clear()
		check(inside > 0 if open else inside == 0, "a house with its door %s: %d of the night inside" % ["open" if open else "closed", inside])


## Wherever the altar may go on the village's meadow and just round it, the merchant goes to a tile where he is seen: not under the oak, not
## behind a house or a tree (he did, wholly, for 16 places).
func _check_merchant_in_sight() -> void:
	var d: WorldData = _village_world()
	NewWorldsTest.put(d, Merchant.settle_edits(d))
	check_eq(Merchant.tile_of(d), Vector2i(66, 48), "at the start he stands where he did")
	var sight: NewWorldsTest.Sight = NewWorldsTest.Sight.new(d)
	NewWorldsTest.put(d, AltarMove.pickup_edits(d))
	d.refresh_altar_rect()
	var tried: int = 0
	var hidden: PackedStringArray = []
	var places: Array[Vector2i] = [Vector2i(49, 35), Vector2i(50, 34), Vector2i(48, 36), Vector2i(52, 34)]
	var r: Rect2i = Village.rect(d).grow(2)
	for y: int in range(r.position.y, r.end.y, 3):
		for x: int in range(r.position.x, r.end.x, 3):
			places.append(Vector2i(x, y))
	for at: Vector2i in places:
		var rect: Rect2i = Rect2i(at, Config.ALTAR_FOOTPRINT)
		if not AltarMove.place_refusal(d, rect).is_empty():
			continue
		tried += 1
		NewWorldsTest.put(d, AltarMove.place_edits(rect))
		d.refresh_altar_rect()
		var to: Vector2i = Merchant.target(d)
		if to == Walls.NO_CELL or sight.hidden_body(Merchant.feet_of(to)) > 0.5:
			hidden.append("altar %s: he at %s" % [at, to])
		NewWorldsTest.put(d, AltarMove.pickup_edits(d))
		d.refresh_altar_rect()
	check(tried > 12 and hidden.is_empty(), "the merchant is in sight for each of %d altar places: %s" % [tried, hidden.slice(0, 6)])


func _check_round_trip() -> void:
	var d: WorldData = _village_world()
	var back: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d))
	check(back != null and Village.present(back) and back.content_hash() == d.content_hash(),
		"the world a joiner receives keeps the village")


func _check_view() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	add_node(w)
	await await_frames(1)
	w.load_data(_village_world())
	check(w.village != null and w.village.get_child_count() > 0, "the village view draws its ground on a village map")
	check(w.entities.get_node_or_null(^"Village_chapel") != null, "the chapel stands among the entities (y-sorted)")
	check_eq(w.spawn_point(0), w.data.altar_center_px() + Vector2(Village.layout(Village.Kind.FRONT).slots[0]), "spawn slot 0 is the plaza's")
	# lifted through the world (as a carrier's F), the altar's node goes and its spot is floor; put back, it stands again
	var home: Rect2i = w.data.altar_rect
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(w.data):
		w.apply_edit(e)
	check(not w.data.altar_rect.has_area() and w.altar == null, "lifted, the altar leaves the world view")
	check_eq(w.data.get_value(WorldData.Layer.PLACEABLE, home.get_center()), WorldData.PLACEABLE_VILLAGE_FLOOR, "the plaza is floor")
	for e2: EditLog.WorldEdit in AltarMove.place_edits(home):
		w.apply_edit(e2)
	check(w.data.altar_rect == home and w.altar != null, "put back on its spot, the altar stands again")
	_check_behind(w)
	_check_tree_fade(w)
	_check_ground_art(w)
	var lamp: PointLight2D = w.fixtures.lamp_light
	var glass: Color = (load(VillageView.ART + "props/lamp.png") as Texture2D).get_image().get_pixelv(FixtureView.VILLAGE_LAMP_GLASS)
	check(lamp != null and lamp.get_parent() == w.lighting.torches and lamp.position == FixtureView.village_lamp_at(w.data)
		and glass.a > 0.5 and glass.r > 0.9 and glass.g > 0.7 and glass.b < 0.6,
		"the lamp post's glass has a light (playtest craft-13: lit at night, scaled by day like the torches)")
	_check_arch_fade(w)
	w.load_data(SurfaceGen.generate(SEED))
	check(w.fixtures.lamp_light == null and w.lighting.torches.get_node_or_null(^"VillageLamp") == null, "no village, no lamp light")
	check_eq(w.village.get_child_count(), 0, "a map without the village draws none")
	check(w.entities.get_node_or_null(^"Village_chapel") == null, "and its pieces are gone")


## Quality 12-11 (art review 1-3, view only): every ground set is three 4x4 blocks whose tiles keep block 0's outer rows and columns (the
## seams), the cells draw more than one block; the shades are warm pictures (VillageView.SHADE_COLOR at the layout's alpha); the scribble
## stamp (atlas 71,266 32x18) is out of the decor.
func _check_ground_art(w: GameWorld) -> void:
	var t: int = Config.TILE
	for s: String in VillageView.SETS:
		var img: Image = (load(VillageView.ART + "tiles/%s.png" % s) as Texture2D).get_image()
		var blocks: int = img.get_height() / (4 * t)
		var seams_kept: bool = true
		for b: int in range(1, blocks):
			for ty: int in 4:
				for tx: int in 4:
					for k: int in t:
						for e: Vector2i in [Vector2i(k, 0), Vector2i(k, t - 1), Vector2i(0, k), Vector2i(t - 1, k)]:
							var p0: Vector2i = Vector2i(tx, ty) * t + e
							seams_kept = seams_kept and img.get_pixelv(p0) == img.get_pixelv(p0 + Vector2i(0, 4 * t * b))
		check(blocks == 3 and seams_kept, "ground set %s: %d blocks, every variant tile keeps block 0's outer rows and columns" % [s, blocks])
	var layer: TileMapLayer = null
	var shades: Array[Sprite2D] = []
	for n: Node in w.village.get_children():
		if n is TileMapLayer:
			layer = n
		elif n is Sprite2D and (n as Sprite2D).texture is ImageTexture:  # the shades (named Shade, Godot renames the second)
			shades.append(n)
	var drawn: Dictionary[int, int] = {}
	for c: Vector2i in layer.get_used_cells():
		var b2: int = layer.get_cell_atlas_coords(c).y / 4
		drawn[b2] = drawn.get(b2, 0) + 1
	check(drawn.size() == 3, "the village cells draw all three blocks (%s)" % drawn)
	var l: Village.Layout = Village.layout(Village.Kind.FRONT)
	var shade_c: Color = VillageView.SHADE_COLOR
	var water_c: Color = VillageView.SHADE_WATER
	check(shades.size() == l.shade.size() and shade_c.r > shade_c.b + 0.05 and shade_c.v > 0.1 and water_c.b > water_c.r,
		"%d shades; the shade is warm (not black), over water cool" % shades.size())
	# Review of quality 12-11: over the stream's water (VillageView.wet_at: a blue ground pixel) the chapel's shade is SHADE_WATER, elsewhere
	# SHADE_COLOR, each at the layout's alpha (8 bits a channel).
	var kinds: Dictionary[String, int] = {}
	for i: int in shades.size():
		var img2: Image = shades[i].texture.get_image()
		var entry: Array = l.shade[i]
		var alpha: float = entry[1]
		var origin: Vector2i = Vector2i(shades[i].position - Vector2(Village.origin_of(w.data) * Config.TILE))
		for y: int in img2.get_height():
			for x: int in img2.get_width():
				var px: Color = img2.get_pixel(x, y)
				if px.a == 0.0:
					continue
				var wet: bool = w.village.wet_at(origin + Vector2i(x, y))
				var want: Color = Color(water_c if wet else shade_c, alpha)
				var off: Vector4 = (Vector4(px.r, px.g, px.b, px.a) - Vector4(want.r, want.g, want.b, want.a)).abs()
				var kind: String = ("water" if wet else "land") if maxf(maxf(off.x, off.y), maxf(off.z, off.w)) < 1.5 / 255.0 else "wrong"
				kinds[kind] = kinds.get(kind, 0) + 1
	var wet_water: int = 0
	for c: Vector2i in l.water:
		wet_water += 1 if w.village.wet_at(c * Config.TILE + Vector2i(8, 8)) else 0
	var wet_soil: int = 0
	for c2: Vector2i in l.soil:
		wet_soil += 1 if w.village.wet_at(c2 * Config.TILE + Vector2i(8, 8)) else 0
	check(wet_water * 10 >= l.water.size() * 9 and wet_soil == 0, "wet_at: %d of %d water cells' middles are water, %d of %d soil cells'" % [
		wet_water, l.water.size(), wet_soil, l.soil.size()])
	var land_n: int = kinds.get("land", 0)
	var water_n: int = kinds.get("water", 0)
	check(land_n > 1000 and water_n > 100 and not kinds.has("wrong"),
		"the shades' pixels: warm on land, cool on the stream, none else (%s)" % kinds)
	var scribble: bool = false
	var scene_decor: int = 0
	var tufts: int = 0
	var tufts_on_edges: int = 0
	for e2: Variant in l.decor:
		var d: Array = e2
		scribble = scribble or (Village.num(d[2]) == 71 and Village.num(d[3]) == 266 and Village.num(d[4]) == 32 and Village.num(d[5]) == 18)
		if Village.num(d[3]) < TUFT_ROW:
			scene_decor += 1
			continue
		# polish 3: a tuft stands on a straight edge (a tile whose blocks differ) of the block drawn there: its foot's middle on that tile
		tufts += 1
		var foot: Vector2i = Vector2i(Village.num(d[0]) + Village.num(d[4]) / 2, Village.num(d[1]) + Village.num(d[5]) - 1)
		var cell: Vector2i = Vector2i(floori((foot.x - t / 2) / float(t)), floori((foot.y - t / 2) / float(t)))
		if layer.get_cell_source_id(cell) >= 0:
			var src: TileSetAtlasSource = layer.tile_set.get_source(layer.get_cell_source_id(cell)) as TileSetAtlasSource
			var at: Vector2i = layer.get_cell_atlas_coords(cell)
			var sheet: Image = src.texture.get_image()
			var tile0: Image = sheet.get_region(Rect2i(Vector2i(at.x, at.y % 4) * t, Vector2i(t, t)))
			var straight: bool = false
			var blocks: int = sheet.get_height() / (4 * t)
			for b3: int in range(1, blocks):
				straight = straight or sheet.get_region(Rect2i(Vector2i(at.x, at.y % 4 + 4 * b3) * t, Vector2i(t, t))).get_data() != tile0.get_data()
			# build.py's copy of edge_block's hash (edge_hash) chose the cell (hash // blocks a multiple of TUFT_EVERY) and its block (hash %
			# blocks): both are edge_block(cell, blocks * TUFT_EVERY) = the block drawn there, which fails if edge_block changes without a rebuild
			var chosen: bool = VillageView.edge_block(cell, blocks * TUFT_EVERY) == at.y / 4
			tufts_on_edges += 1 if straight and chosen else 0
	check(scene_decor == 50 and not scribble, "the scene's decor has %d stamps, the cobble scribble not among them" % scene_decor)
	check(tufts >= 8 and tufts_on_edges == tufts, "%d meadow tufts, %d of them on a straight edge of the block build.py chose there" % [tufts,
		tufts_on_edges])
	# Polish 3: the variant blocks' straight edges have other teeth, not block 0's moved across by up to 2 px (polish 2): in every set some
	# line along such an edge holds 4 or more px of the far ground more or fewer than block 0's line (_edge_change)
	for s2: String in VillageView.SETS:
		var img3: Image = (load(VillageView.ART + "tiles/%s.png" % s2) as Texture2D).get_image()
		check(_edge_change(img3) >= 4, "ground set %s: its variant edges change by %d px across (polish 2: 2)" % [s2, _edge_change(img3)])


## The decor.png row where the meadow tufts' strips start (start-village build.py TUFT_ROW: the dev scene's atlas height).
const TUFT_ROW: int = 312
## One straight grass edge in this many gets a tuft (start-village build.py TUFT_EVERY).
const TUFT_EVERY: int = 4


## Polish 3: the most a straight edge line of a village ground set's variant blocks differs from block 0's, in px of the far ground across it:
## per tile that differs between blocks (the straight edges), per line along the edge (its outer lines are pure ground: the far one's colours
## not in the near one's count), lines 2..13.
static func _edge_change(img: Image) -> int:
	var t: int = Config.TILE
	var blocks: int = img.get_height() / (4 * t)
	var most: int = 0
	for ty: int in 4:
		for tx: int in 4:
			var o: Vector2i = Vector2i(tx, ty) * t
			var same: bool = true
			for b: int in range(1, blocks):
				same = same and img.get_region(Rect2i(o, Vector2i(t, t))).get_data() == img.get_region(Rect2i(o + Vector2i(0, 4 * t * b), Vector2i(t, t))).get_data()
			if same:
				continue
			var rows_differ: int = 0
			var cols_differ: int = 0
			for k: int in t:
				rows_differ += 1 if img.get_pixelv(o + Vector2i(k, 0)) != img.get_pixelv(o + Vector2i(k, t - 1)) else 0
				cols_differ += 1 if img.get_pixelv(o + Vector2i(0, k)) != img.get_pixelv(o + Vector2i(t - 1, k)) else 0
			var across: Vector2i = Vector2i(0, 1) if rows_differ >= cols_differ else Vector2i(1, 0)
			var along: Vector2i = Vector2i(1, 1) - across
			var near: Dictionary[Color, bool] = {}
			var far: Dictionary[Color, bool] = {}
			for a: int in t:
				near[img.get_pixelv(o + along * a)] = true
				far[img.get_pixelv(o + along * a + across * (t - 1))] = true
			var counts: Array[PackedInt32Array] = []
			for b2: int in blocks:
				var line: PackedInt32Array = []
				for a2: int in t:
					var n: int = 0
					for c: int in range(1, t - 1):
						var px: Color = img.get_pixelv(o + Vector2i(0, 4 * t * b2) + along * a2 + across * c)
						n += 1 if far.has(px) and not near.has(px) else 0
					line.append(n)
				counts.append(line)
			for b4: int in range(1, blocks):
				for a3: int in range(2, t - 2):
					most = maxi(most, absi(counts[b4][a3] - counts[0][a3]))
	return most


## Playtest start-12: a tree's crown turns see-through while this machine's player, or an awake heretic, stands behind it (the village's
## fade), and comes back once nobody is; another player or a sleeping heretic there changes nothing.
func _check_tree_fade(w: GameWorld) -> void:
	var tree: Vector2i = Walls.NO_CELL
	for i: int in w.data.size.x * w.data.size.y:
		var c: Vector2i = Vector2i(i % w.data.size.x, i / w.data.size.x)
		if c.y > 2 and w.data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE:
			tree = c
			break
	if not check(tree != Walls.NO_CELL, "the world has a tree"):
		return
	var sprite: Sprite2D = w.fixtures.nodes[tree].get_node(^"Sprite") as Sprite2D
	var behind: Vector2 = Arena.spawn_feet(tree + Vector2i(0, -1))
	var away: Vector2 = Arena.spawn_feet(tree + Vector2i(0, 2))
	check(FixtureView.trees_hiding(w.data, behind).has(tree) and not FixtureView.trees_hiding(w.data, away).has(tree),
		"its crown hides the tile behind it, not one in front")
	# loop 12-23: the same trees in the same order as every tile asked by itself, at the map's edges too.
	var was: bool = ArtStyle.fable
	for fable: bool in [false, true] as Array[bool]:  # R93: the new set's trees by their models
		ArtStyle.fable = fable
		var differ: int = 0
		var found: int = 0
		var box: Rect2i = FixtureView.tree_box(FixtureView.TREE)
		for y: int in range(-2, w.data.size.y + 2, 3):
			for x: int in range(-2, w.data.size.x + 2, 3):
				var feet: Vector2 = Vector2(x * Config.TILE + (y % 5) * 3, y * Config.TILE + (x % 7) * 2)
				var want: Array[Vector2i] = []
				var at: Vector2i = Aim.cell_of(feet)
				for ty: int in range(at.y, at.y + 9):
					for tx: int in range(at.x - 9, at.x + 10):
						var c: Vector2i = Vector2i(tx, ty)
						if w.data.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_TREE:
							continue
						var foot: Vector2 = FixtureView.tree_foot(c)
						if (foot.y > feet.y and SolidArt.spec(SolidArt.tree_key(c, w.data.size)).covers(feet - Vector2(0.0, 8.0) - foot)) if fable \
								else VillageView.covers(Rect2(FixtureView.tree_origin(c) + box.position, box.size), foot.y, feet, 0.0):
							want.append(c)
				found += want.size()
				differ += 1 if FixtureView.trees_hiding(w.data, feet) != want else 0
		check(found > 15 and differ == 0, "every foot of the map: the trees over it (%d trees, %d feet differ, new set %s)" % [found, differ, fable])
	ArtStyle.fable = was
	var me: Player = Player.new()
	me.local_input = false
	w.entities.add_child(me)
	me.setup(w.data, "paladin", behind)
	var other: Player = Player.new()  # a friend (no controls) behind it: his own screen fades it, not this one
	other.local_input = false
	w.entities.add_child(other)
	other.setup(w.data, "archer", behind)
	for i: int in 30:
		w.fixtures.fade_trees()
	check_eq(sprite.modulate.a, 1.0, "a friend behind it: whole on this screen")
	me.controls = true
	w.fixtures._scan_in = 0
	for i: int in 30:
		w.fixtures.fade_trees()
	check(is_equal_approx(sprite.modulate.a, VillageView.BEHIND_ALPHA), "this machine's player behind it: see-through (%.2f)" % sprite.modulate.a)
	me.teleport(away)
	for i: int in 30:
		w.fixtures.fade_trees()
	check_eq(sprite.modulate.a, 1.0, "whole again once he steps out")
	var h: Heretic = Heretic.new()
	w.entities.add_child(h)
	h.position = behind
	h.anim = HereticSim.Anim.IDLE
	w.fixtures._scan_in = 0
	for i: int in 30:
		w.fixtures.fade_trees()
	check_eq(sprite.modulate.a, 1.0, "a sleeping heretic behind it: whole")
	h.anim = HereticSim.Anim.WALK
	for i: int in 30:
		w.fixtures.fade_trees()
	check(is_equal_approx(sprite.modulate.a, VillageView.BEHIND_ALPHA), "an awake one there (a crossbow aiming from behind it): see-through")
	for n: Node in [me, other, h]:
		w.entities.remove_child(n)
		n.free()
	for i: int in 30:
		w.fixtures.fade_trees()
	check_eq(sprite.modulate.a, 1.0, "and whole when they are gone")


## Playtest p2-menus-7: a dungeon entrance's arch (the first and the second, either picture set) turns see-through the trees' way while this
## machine's player stands behind it (the row over its one-row footprint is walkable and the 48 px arch hid him), whole again once he is in front.
func _check_arch_fade(w: GameWorld) -> void:
	var was: bool = ArtStyle.fable
	for fable: bool in [false, true]:
		ArtStyle.fable = fable
		w.load_data(_village_world())
		for e: EditLog.WorldEdit in SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(w.data)):
			w.apply_edit(e)
		var me: Player = Player.new()
		me.local_input = false
		w.entities.add_child(me)
		me.setup(w.data, "paladin", Vector2.ZERO)
		me.controls = true
		for rect: Rect2i in [SurfaceGen.entrance_rect(w.data), SurfaceGen.entrance2_rect(w.data)]:
			var arch: Node2D = w.fixtures.nodes.get(rect.position, null)
			var what: String = "%s entrance at %s (fable %s)" % ["first" if rect == SurfaceGen.entrance_rect(w.data) else "second", rect.position, fable]
			if not check(rect.has_area() and arch != null, what + ": drawn"):
				continue
			me.teleport(Arena.spawn_feet(rect.position + Vector2i(1, -1)))
			w.fixtures._scan_in = 0
			for i: int in 30:
				w.fixtures.fade_trees()
			check(is_equal_approx(arch.modulate.a, VillageView.BEHIND_ALPHA), what + ": see-through with him behind it (%.2f)" % arch.modulate.a)
			me.teleport(Arena.spawn_feet(rect.position + Vector2i(0, 1)))
			for i: int in 30:
				w.fixtures.fade_trees()
			check_eq(arch.modulate.a, 1.0, what + ": whole with him in front")
		w.entities.remove_child(me)
		me.free()
	ArtStyle.fable = was


## A death bag under the oak or behind the chapel is found: the piece the player walks behind turns see-through, and no tile of the village
## hides a body or a bag from someone standing on it or beside it.
func _check_behind(w: GameWorld) -> void:
	var oak: Sprite2D = w.entities.get_node(^"Village_oak") as Sprite2D
	var chapel: Sprite2D = w.entities.get_node(^"Village_chapel") as Sprite2D
	var under: Vector2 = Arena.spawn_feet(Vector2i(56, 38))
	for i: int in 30:
		w.village.show_behind(under)
	check(is_equal_approx(oak.modulate.a, VillageView.BEHIND_ALPHA) and chapel.modulate.a == 1.0, "under its crown the oak turns see-through, the chapel stays")
	for i: int in 30:
		w.village.show_behind(AltarMove.slot_feet(w.data.altar_rect, w.data)[0])
	check(oak.modulate.a == 1.0 and chapel.modulate.a == 1.0, "on the plaza both are whole")
	var pieces: Dictionary[Sprite2D, NewWorldsTest.Sight.Piece] = {}
	for s: Node2D in w.village.standing:
		var sp: Sprite2D = s as Sprite2D
		var p: NewWorldsTest.Sight.Piece = NewWorldsTest.Sight.Piece.new()
		p.image = NewWorldsTest.Sight.image_of(sp.texture)
		p.at = Vector2i((sp.position + sp.offset).round())
		pieces[sp] = p
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(w.data, Aim.feet_cell(AltarMove.slot_feet(w.data.altar_rect, w.data)[0]))
	var hidden: int = 0
	var still: PackedStringArray = []
	for c: Vector2i in walk:
		if not Village.rect(w.data).has_point(c):
			continue
		var box: Rect2i = Rect2i(Vector2i(Arena.spawn_feet(c)) - Vector2i(5, 12), Vector2i(10, 12))  # a bag, or a body's lower half
		hidden += 1 if _covered(box, pieces, Vector2.INF) else 0
		for step: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if walk.has(c + step) and _covered(box, pieces, Arena.spawn_feet(c + step)):
				still.append("%s from %s" % [c, c + step])
	check(hidden > 40 and still.is_empty(), "%d tiles lie behind a building or the oak; hidden from beside them: %s" % [hidden, still.slice(0, 5)])


## The same in the running game (Main's tick asks the view): a new game in the new set, the player under the oak, then back on the plaza.
func _check_behind_main() -> void:
	var was: bool = ArtStyle.fable
	ArtStyle.fable = true
	Village.test_new_kind = Village.Kind.FRONT  # R92: a new game is the oak village's; the fade is asked under the front one's oak
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	main.set_physics_process(false)
	await await_frames(2)
	var oak: Sprite2D = main.world.entities.get_node_or_null(^"Village_oak") as Sprite2D
	if check(oak != null and main.player != null, "a new game in the new set starts in the village"):
		main.player.local_input = false
		var home: Vector2 = main.player.sim_position
		for row: Array in [[Arena.spawn_feet(Vector2i(56, 38)), VillageView.BEHIND_ALPHA], [home, 1.0]]:
			var feet: Vector2 = row[0]
			var alpha: float = row[1]
			main.player.teleport(feet)
			for i: int in 30:
				main._physics_process(1.0 / 60.0)
			check(is_equal_approx(oak.modulate.a, alpha), "the game's tick shows him behind the oak: its alpha %.2f at %s, not %.2f" % [oak.modulate.a, feet, alpha])
		# perf [11]: behind the oak, then down the stairs: the hidden village's pieces come back whole and then wait; the merchant looks south
		# with no prompt; back up, the fade follows him again.
		main.player.teleport(Arena.spawn_feet(Vector2i(56, 38)))
		for i: int in 30:
			main._physics_process(1.0 / 60.0)
		if check(main.travel(Config.MAP_DUNGEON), "perf [11]: down the stairs"):
			for i: int in 30:
				main._physics_process(1.0 / 60.0)
			var whole: bool = true
			for piece: Node2D in main.world.village.standing:
				whole = whole and piece.modulate.a == 1.0
			check(whole and main._village_rested, "perf [11]: the hidden village is whole again and rests")
			var t: Vector2i = Merchant.tile_of(main.world.data)
			var mv: MerchantView = main.world.fixtures.merchant_at(t) if t != Walls.NO_CELL else null
			check(mv == null or mv.facing == RigData.Dir.SOUTH and not mv.prompt.visible, "perf [11]: the merchant looks south, no prompt")
			check(main.travel(Config.MAP_SURFACE), "and up again")
			main.player.teleport(Arena.spawn_feet(Vector2i(56, 38)))
			for i: int in 30:
				main._physics_process(1.0 / 60.0)
			check(is_equal_approx(oak.modulate.a, VillageView.BEHIND_ALPHA) and not main._village_rested,
				"perf [11]: back on the surface the oak fades again (%.2f)" % oak.modulate.a)
	main.queue_free()
	await await_frames(1)
	Village.test_new_kind = Village.Kind.OAK
	ArtStyle.fable = was


## Whether the pieces in front of px box `box` cover it wholly, those that let a player with his feet at `feet` see through left out.
static func _covered(box: Rect2i, pieces: Dictionary[Sprite2D, NewWorldsTest.Sight.Piece], feet: Vector2) -> bool:
	var front: Array[NewWorldsTest.Sight.Piece] = []
	for sp: Sprite2D in pieces:
		if sp.position.y > box.end.y and Rect2i(pieces[sp].at, pieces[sp].image.get_size()).intersects(box) \
				and (feet == Vector2.INF or not VillageView.hides(sp, feet)):
			front.append(pieces[sp])
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			var over: bool = false
			for p: NewWorldsTest.Sight.Piece in front:
				over = over or p.covers(Vector2i(x, y))
			if not over:
				return false
	return true
