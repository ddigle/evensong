extends "res://tests/base_test.gd"
## 2-2c, the start village (game-concept §14 ● R68, gameplay-design §3.1; world/village.gd, world/village_view.gd): a world made with
## the village gets it stamped at the start, the altar on its plaza at the map's middle and the start soil in the garden in front of the
## well (the person's choice), the rest of the generator off it; without it the world is unchanged. Its buildings and walls block walking
## and lines, its stream walking only; its floor is walkable but takes no field, and the altar lifted off its spot leaves the floor. The
## spawn slots on the plaza are standable, a save or a world sent to a joiner keeps the village, and the view draws it on such a map only.

const SEED: int = 4242


func run() -> Array[String]:
	_check_generation()
	_check_cells()
	_check_altar_and_slots()
	_check_round_trip()
	await _check_view()
	return failures


func _village_world() -> WorldData:
	return SurfaceGen.generate(SEED, Config.MAP_SIZE, true)


func _check_generation() -> void:
	var plain: WorldData = SurfaceGen.generate(SEED)
	check(not Village.present(plain), "a world made without the village has none")
	check_eq(SurfaceGen.generate(SEED, Config.MAP_SIZE, false).content_hash(), plain.content_hash(), "village off = the old world")
	var d: WorldData = _village_world()
	if not check(Village.present(d), "a world made with the village holds it"):
		return
	check_eq(d.content_hash(), _village_world().content_hash(), "the same seed makes the same village world")
	check_eq(d.altar_rect, plain.altar_rect, "the altar starts where it would without the village (the map's middle)")
	check_eq(d.altar_rect, Village.altar_rect_for(d.size), "on the village's plaza")
	var l: Village.Layout = Village.layout()
	var o: Vector2i = Village.origin_for(d.size)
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
	var l: Village.Layout = Village.layout()
	var o: Vector2i = Village.origin_for(d.size)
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
		check_eq(Farming.till_refusal(d, _feet_beside(floor_lit), floor_lit), WorldItems.WHY_BLOCKED, "no field on the village floor")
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
	check(WorldItems.reserved_feet(d).has(centre + Vector2(Village.layout().slots[0])), "the reserved feet are the plaza's slots")
	# lifted, the altar leaves the village floor; it may go back on its spot
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(d):
		EditLog.apply_to_data(d, e)
	d.refresh_altar_rect()
	check(not d.altar_rect.has_area(), "the altar is lifted")
	check_eq(d.get_value(WorldData.Layer.PLACEABLE, home.position), WorldData.PLACEABLE_VILLAGE_FLOOR, "its spot is village floor again")
	check_eq(AltarMove.place_refusal(d, home), "", "the altar may go back on its plaza")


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
	check_eq(w.spawn_point(0), w.data.altar_center_px() + Vector2(Village.layout().slots[0]), "spawn slot 0 is the plaza's")
	w.load_data(SurfaceGen.generate(SEED))
	check_eq(w.village.get_child_count(), 0, "a map without the village draws none")
	check(w.entities.get_node_or_null(^"Village_chapel") == null, "and its pieces are gone")
