extends "res://tests/base_test.gd"
## 2-3 (● gameplay-design §7 R79): the altar's tier 2 and the cleanse.
##   - golden: what the piece must not move, measured on the build before it
##   - the two upgrades, each from its own tier: every refusal (nothing spent) and the altar carried
##   - the cleanse: exactly the corrupted tiles of the new light and its edge (counted here tile by tile), no crop at the edge withers
##   - the moment: the ring's pace, the cleansed tiles waiting for it, gone again
##   - the world and the character of the build before this piece (r79_world.evw, r79_character.json): opened, raised at the bench, saved, opened
## Silver gear: test_gear.gd. No flinch: test_steady.gd. The saint: test_boss2.gd. A session: test_net_boss.gd.

const SpreadTest := preload("res://tests/test_spread.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const FIXTURE_WORLD: String = "res://tests/fixtures/saves/r79_world.evw"
const FIXTURE_CHARACTER: String = "res://tests/fixtures/saves/r79_character.json"
const TICK: float = 1.0 / 60.0

var _dir: String = ""

## Measured on the build before this piece (main 5fa7043): surfaces_md5 of a tier-0 and a tier-1 world, the first 63 item ids and the first 35
## recipes (their indices are in the files and on the wire). The surfaces again since the second entrance keeps out from behind a tree
## (SurfaceGen.ENTRANCE2_CROWN_FRONT_TILES): of the six only seed 9 without the village changed (12,47 -> 13,47).
const GOLDEN_SURFACES: PackedStringArray = ["9c63523ade5a2d314fcb5083003532a3", "683d5997f287bf611db9a3ed5d8e4356"]
const GOLDEN_ITEMS: String = "4e00c4067e2e237163367180e123e7fb"
const ITEMS_BEFORE: int = 63
## With the hats the iron armour takes two bars of iron, not three (its hat the third): with that one line as it was this is a34e69a0..., as before.
const GOLDEN_RECIPES: String = "c7ac6960bc74ce4ab5d446e2a75b9e6c"
const RECIPES_BEFORE: int = 35


func run() -> Array[String]:
	_check_upgrades()
	_check_third()
	_check_cleanse()
	_check_crops()
	await _check_view()
	_dir = OS.get_temp_dir().path_join("evensong_test_altar2_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	await _check_old_world()
	SaveWorldTest._remove_dir(_dir)
	_check_golden()
	return failures


static func surface(seed: int, tier: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(seed)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	return d


## Ash on every grass tile within `far` tiles of the altar that takes it (none nearer than `near`).
static func ash_round(d: WorldData, near: int, far: int) -> int:
	var mid: Vector2i = Aim.feet_cell(d.altar_center_px())
	var n: int = 0
	for y: int in range(mid.y - far, mid.y + far + 1):
		for x: int in range(mid.x - far, mid.x + far + 1):
			var c: Vector2i = Vector2i(x, y)
			if maxi(absi(x - mid.x), absi(y - mid.y)) < near or not d.in_bounds(c) or d.terrain_at(c) != Terrain.GRASS or not d.can_set_terrain(c, Terrain.ASH):
				continue
			SpreadTest.put(d, [EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, c, 1), EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.ASH)] as Array[EditLog.WorldEdit])
			n += 1
	return n


## The bench shows a raise until this world's altar is past it, and past it only to who has its relic with him (from another world): he is told why. A window
## that is open keeps the row a friend's raise is past, where it stood.
func _check_rows(one: Crafting.Recipe, two: Crafting.Recipe) -> void:
	var inv: Inventory = Inventory.new()
	for id: StringName in [Config.BOSS_RELIC, Config.SAINT_RELIC, &"ingot_copper", &"planks"] as Array[StringName]:
		inv.note_seen(id)
	var progress: WorldProgress = WorldProgress.new()
	progress.defeat_boss()
	progress.heard_calls = 0
	for tier: int in 3:
		progress.altar_tier = tier
		var rows: Array[Crafting.Recipe] = Crafting.shown_recipes(Crafting.RELIC, inv, progress)
		check_eq([rows.has(one), rows.has(two)], [tier < 1, tier < 2], "tier %d: the raises left" % tier)
		for k: int in 2:
			var with_it: Inventory = Inventory.new()
			with_it.add(Config.BOSS_RELIC if k == 0 else Config.SAINT_RELIC, 1)
			check(Crafting.shown_recipes(Crafting.RELIC, with_it, progress).has(one if k == 0 else two), "tier %d: its relic in the bag: the row tells" % tier)
	progress.altar_tier = 0
	var panel: CraftingPanel = add_node(CraftingPanel.new()) as CraftingPanel
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.RELIC
	panel.progress = progress
	panel.open_for(at, inv, "paladin")
	var before: Array[Crafting.Recipe] = panel.recipes.duplicate()
	check(before.has(one) and before.has(two) and before.any(func(r: Crafting.Recipe) -> bool: return not r.call.is_empty()), "setup: both raises, and a call under them")
	progress.altar_tier = 1
	panel.refresh()
	check(panel.recipes == before, "raised by a friend while it is open: nothing moves under the mouse")
	panel.open_for(at, inv, "paladin")
	check(not panel.recipes.has(one) and panel.recipes.has(two) and panel.recipes.size() == before.size() - 1, "opened again: that one is gone")
	panel.queue_free()


func _check_upgrades() -> void:
	var one: Crafting.Recipe = Crafting.recipe(Config.ALTAR_UPGRADE)
	var two: Crafting.Recipe = Crafting.recipe(Config.ALTAR_UPGRADE2)
	check(one.from_tier() == 0 and two.from_tier() == 1 and not one.cleanses() and two.cleanses(), "each from its own tier, the second cleans")
	check(two.station == Crafting.RELIC and two.classes.is_empty() and two.inputs.size() == 1 and two.inputs[0].item == Config.SAINT_RELIC
		and two.inputs[0].count == 1, "the saint's relic alone, at the relic bench, anyone's")
	check_eq(Array(Config.ALTAR_TIER_RADIUS_TILES), [7, 9, 12, 15], "the light: 7, 9, 12, 15 tiles")
	var want: Dictionary[int, PackedStringArray] = {0: ["", Crafting.WHY_TIER_LOW], 1: [Crafting.WHY_TIER_PAST, ""], 2: [Crafting.WHY_TIER_MAX, Crafting.WHY_TIER_MAX]}
	var d: WorldData = surface(1, 0)
	ash_round(d, 8, 16)
	var hash: String = d.content_hash()
	for class_id: String in Config.CLASSES:
		for tier: int in want:
			for k: int in 2:
				d.progress.altar_tier = tier
				var r: Crafting.Recipe = [one, two][k]
				var inv: Inventory = Inventory.new()
				inv.add(Config.BOSS_RELIC, 1)
				inv.add(Config.SAINT_RELIC, 1)
				var o: Crafting.Outcome = Crafting.craft(r, class_id, inv, d.progress, d)
				var ok: bool = want[tier][k].is_empty()
				check_eq(o.why, want[tier][k], "%s, tier %d, %s" % [class_id, tier, r.id])
				check_eq(d.progress.altar_tier, tier + (1 if ok else 0), "%s, tier %d, %s: the tier after" % [class_id, tier, r.id])
				check_eq([inv.count_of(Config.BOSS_RELIC), inv.count_of(Config.SAINT_RELIC)], [1 - int(ok and k == 0), 1 - int(ok and k == 1)],
					"%s, tier %d, %s: only its own relic, only when raised" % [class_id, tier, r.id])
				check((o.cleansed.size() > 0) == (ok and k == 1) and (ok or o.edits.is_empty()), "only the second cleans")
				if not ok:
					var said: String = NamesKo.refusal(o.why, "recipe")
					check(not said.is_empty() and said != NamesKo.REFUSED_ANY, "%s: the player is told why (%s)" % [o.why, said])
	_check_rows(one, two)
	d.progress.altar_tier = 0
	check_eq(d.content_hash(), hash, "the craft itself edits nothing (its caller applies the edits)")
	# carried, missing, unseen, no world
	var held: Inventory = Inventory.new()
	check_eq(Crafting.refusal(two, "paladin", held, d.progress, d), Crafting.WHY_LOCKED, "never seen the saint's relic: locked")
	held.add(Config.SAINT_RELIC, 1)
	check_eq(Crafting.refusal(two, "paladin", held, null, null), Crafting.WHY_NO_ALTAR, "no world to raise")
	d.progress.altar_tier = 1
	var at: Rect2i = d.altar_rect
	d.altar_rect = Rect2i()
	var o2: Crafting.Outcome = Crafting.craft(two, "paladin", held, d.progress, d)
	check(o2.why == Crafting.WHY_ALTAR_CARRIED and held.count_of(Config.SAINT_RELIC) == 1 and d.progress.altar_tier == 1 and o2.edits.is_empty(),
		"the altar carried: refused, nothing spent")
	check(NamesKo.refusal(o2.why, "recipe") != NamesKo.REFUSED_ANY, "and told: %s" % NamesKo.refusal(o2.why, "recipe"))
	d.altar_rect = at
	check(Crafting.craft(two, "paladin", held, d.progress, d).ok(), "put down again: raised")
	check_eq(Crafting.refusal(two, "paladin", held, WorldProgress.new(), d), Crafting.WHY_TIER_LOW, "another world at tier 0: the tier is said before the missing relic")


## docs/design/life-third.md 6: in a world with the third way down its relic raises 2 -> 3 and no other, and cleans the new light's land too; in one without
## tier 2 is the top, and a relic brought there stays in the bag.
func _check_third() -> void:
	var three: Crafting.Recipe = Crafting.recipe(Config.ALTAR_UPGRADE3)
	check(three.from_tier() == 2 and three.cleanses() and three.station == Crafting.RELIC and three.classes.is_empty() and three.inputs.size() == 1
		and three.inputs[0].item == Config.DEMON_RELIC and three.inputs[0].count == 1, "the third's relic alone, at the relic bench, anyone's")
	check(ItemIcons.texture_for(Config.ALTAR_UPGRADE3) != null, "its row has a picture")
	var relics: Array[StringName] = WorldProgress.RELICS
	var ups: Array[StringName] = [Config.ALTAR_UPGRADE, Config.ALTAR_UPGRADE2, Config.ALTAR_UPGRADE3]
	for third: bool in [false, true]:
		var d: WorldData = surface(1, 0)
		if third:
			d.put_placeable(Rect2i(0, 0, 2, 2), WorldData.PLACEABLE_ENTRANCE3)
		ash_round(d, 13, 18)
		check_eq(WorldProgress.top_of(d), 3 if third else 2, "third %s: its highest tier" % third)
		for tier: int in Config.ALTAR_TIER_MAX + 1:
			for k: int in relics.size():
				var r: Crafting.Recipe = Crafting.recipe(ups[k])
				d.progress.altar_tier = tier
				var inv: Inventory = Inventory.new()
				for id: StringName in relics:
					inv.add(id, 1)
				var ok: bool = tier == k and (third or k < 2)
				var o: Crafting.Outcome = Crafting.craft(r, "paladin", inv, d.progress, d)
				var at: String = "third %s, tier %d, %s" % [third, tier, r.id]
				check_eq([o.ok(), d.progress.altar_tier, inv.count_of(relics[k])], [ok, tier + int(ok), 1 - int(ok)], at)
				if not ok:
					var said: String = NamesKo.refusal(o.why, "recipe")
					check(said != NamesKo.REFUSED_ANY and (o.why == Crafting.WHY_TIER_MAX) == (tier >= WorldProgress.top_of(d)), "%s: told why: %s" % [at, said])
					check_eq(o.why == Crafting.WHY_TIER_NEVER, k == 2 and not third and tier < 2, "%s: never here, and told so" % at)
					check(o.why in [Crafting.WHY_TIER_MAX, Crafting.WHY_TIER_NEVER] or said.contains("%d단계" % tier), "%s: with the tier it is at: %s" % [at, said])
				elif k == 2:
					check(not o.cleansed.is_empty() and o.cleansed == CorruptionSpread.cleanse_cells(d, 3), "%s: the new light's land is cleaned" % at)
		d.progress.altar_tier = 2
		var bag: Inventory = Inventory.new()
		bag.add(Config.SAINT_RELIC, 1)
		var made: InfoCard.Content = InfoCard.of_recipe(Crafting.recipe(Config.ALTAR_UPGRADE2), "paladin", bag, d.progress, d)
		check(made.says(NamesKo.UPGRADE_DONE) and made.says(NamesKo.upgrade_next(Config.DEMON_RELIC)) == third, "third %s: the card names what is next: %s" % [third, made.blocks])


func _check_cleanse() -> void:
	for seed: int in [1, 9]:
		var d: WorldData = surface(seed, 1)
		# on corrupted land in the new light: a crop on tilled soil (corrupted, no ash: the corruption goes, the soil stays), a built wall, a floor piece
		var field: Vector2i = _open_grass(d, [])
		var wall: Vector2i = _open_grass(d, [field])
		var laid: Vector2i = _open_grass(d, [field, wall])
		SpreadTest.put(d, [EditLog.WorldEdit.new(WorldData.Layer.FLOOR, field, Terrain.SOIL), EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, field, 1),
			EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, field, Farming.Field.new(Farming.KIND_HEALING, 2).value()),
			Building.edit_for(Building.STONE_WALL, wall), Building.edit_for(Building.STONE_FLOOR, laid)] as Array[EditLog.WorldEdit])
		var put: int = ash_round(d, 5, 18)
		var other: Array[PackedByteArray] = []
		for bytes: PackedByteArray in d.layers:
			other.append(bytes.duplicate())
		var bare: Array[Vector2i] = []
		var zone: SafeZone = SafeZone.new(d.altar_center_px(), 192.0)
		var want: Array[Vector2i] = []
		var lit: int = 0
		for y: int in d.size.y:
			for x: int in d.size.x:
				var c: Vector2i = Vector2i(x, y)
				if d.get_value(WorldData.Layer.CORRUPTION, c) == 0:
					continue
				var near: bool = false
				for dy: int in range(-Config.CROP_CORRUPTION_REACH_TILES, Config.CROP_CORRUPTION_REACH_TILES + 1):
					for dx: int in range(-Config.CROP_CORRUPTION_REACH_TILES, Config.CROP_CORRUPTION_REACH_TILES + 1):
						near = near or _lit(c + Vector2i(dx, dy), zone)
				if near:
					want.append(c)
					lit += 1 if _lit(c, zone) else 0
				else:
					bare.append(c)
		check_eq(CorruptionSpread.cleanse_cells(d, 2), want, "seed %d: the lit tiles and those within a crop's reach of one, no other" % seed)
		check(want.has(field) and want.has(wall) and want.has(laid) and d.terrain_at(field) == Terrain.SOIL and d.terrain_at(wall) == Terrain.ASH
			and d.terrain_at(laid) == Terrain.ASH, "seed %d: the field, the wall and the floor piece stand on corrupted land in it" % seed)
		check(lit > 0 and want.size() > lit and not bare.is_empty(), "seed %d: %d lit, %d at the edge, %d stay (of %d put)" % [seed, lit, want.size() - lit, bare.size(), put])
		var inv: Inventory = Inventory.new()
		inv.add(Config.SAINT_RELIC, 1)
		var o: Crafting.Outcome = Crafting.craft(Crafting.recipe(Config.ALTAR_UPGRADE2), "miner", inv, d.progress, d)
		check(o.ok() and o.cleansed == want, "seed %d: the craft names them" % seed)
		SpreadTest.put(d, o.edits)
		var left: Array[Vector2i] = []
		for i: int in d.layers[WorldData.Layer.CORRUPTION].size():
			if d.layers[WorldData.Layer.CORRUPTION][i] != 0:
				left.append(Vector2i(i % d.size.x, i / d.size.x))
		check_eq(left, bare, "seed %d: only those went clean" % seed)
		var floor_after: PackedByteArray = other[WorldData.Layer.FLOOR]
		for c2: Vector2i in want:
			if floor_after[c2.y * d.size.x + c2.x] == Terrain.ASH:
				floor_after[c2.y * d.size.x + c2.x] = Terrain.GRASS
		check(d.layers[WorldData.Layer.FLOOR] == floor_after and d.terrain_at(field) == Terrain.SOIL, "seed %d: their ash is grass, every other floor as it was" % seed)
		for layer: int in WorldData.LAYER_COUNT:
			if layer != WorldData.Layer.FLOOR and layer != WorldData.Layer.CORRUPTION:
				check(d.layers[layer] == other[layer], "seed %d: nothing else touched (%s)" % [seed, WorldData.LAYER_NAMES[layer]])
		check(CorruptionSpread.cleanse_cells(d, 2).is_empty(), "seed %d: nothing left to clean" % seed)


## An empty grass tile 8 to 10 tiles from the altar (the new light's, not the old one's), three tiles or more from each of `taken`.
func _open_grass(d: WorldData, taken: Array[Vector2i]) -> Vector2i:
	var mid: Vector2i = Aim.feet_cell(d.altar_center_px())
	var zone: SafeZone = SafeZone.new(d.altar_center_px(), 192.0)
	var old: SafeZone = SafeZone.new(d.altar_center_px(), 144.0)
	for y: int in range(mid.y - 10, mid.y + 11):
		for x: int in range(mid.x - 10, mid.x + 11):
			var c: Vector2i = Vector2i(x, y)
			var free: bool = _lit(c, zone) and not _lit(c, old) and d.can_set_terrain(c, Terrain.SOIL) and d.can_set_terrain(c, Terrain.ASH)
			for layer: int in WorldData.LAYER_COUNT:
				free = free and d.get_value(layer, c) == 0
			for t: Vector2i in taken:
				free = free and maxi(absi(t.x - x), absi(t.y - y)) >= 3
			if free:
				return c
	check(false, "an empty grass tile in the new light")
	return mid


static func _lit(c: Vector2i, zone: SafeZone) -> bool:
	for corner: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE]:
		if Vector2((c + corner) * Config.TILE).distance_to(zone.center) > zone.radius:
			return false
	return true


## A crop on every lit tile of the new light's outermost ring grows, with ash wherever the cleanse leaves it, also after the spread has run.
func _check_crops() -> void:
	var d: WorldData = surface(5, 1)
	ash_round(d, 5, 18)
	var inv: Inventory = Inventory.new()
	inv.add(Config.SAINT_RELIC, 1)
	SpreadTest.put(d, Crafting.craft(Crafting.recipe(Config.ALTAR_UPGRADE2), "paladin", inv, d.progress, d).edits)
	var sp: CorruptionSpread = CorruptionSpread.new()
	sp.setup(d, DungeonGen.generate(5), 5, d.ash_centres)
	for after: int in [0, 400]:
		SpreadTest.spread_ticks(sp, after)
		var edge: int = 0
		var withered: int = 0
		var zone: SafeZone = SafeZone.for_world(d)
		for y: int in d.size.y:
			for x: int in d.size.x:
				var c: Vector2i = Vector2i(x, y)
				if _lit(c, zone):
					edge += 1
					withered += 0 if Farming.withers_at(d, c).is_empty() else 1
		check(edge > 350 and withered == 0, "after %d spreads: no lit tile withers a crop (%d of %d)" % [after, withered, edge])


func _check_view() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.free_camera = false
	add_node(w)
	w.generate(Config.DEFAULT_SEED)
	await await_frames(1)
	var d: WorldData = w.data
	if d.progress == null:
		d.progress = WorldProgress.new()
	d.progress.altar_tier = 1
	w.altar_tier_changed()
	check(w.raise_view == null, "a tier set by a load or a flag: no ring")
	ash_round(d, 8, 16)
	var told: Array[Array] = []
	w.altar_raised.connect(func(tier: int, cleansed: int) -> void: told.append([tier, cleansed]))
	var inv: Inventory = Inventory.new()
	inv.add(Config.SAINT_RELIC, 1)
	var o: Crafting.Outcome = Crafting.craft(Crafting.recipe(Config.ALTAR_UPGRADE2), "paladin", inv, d.progress, d)
	w.altar_tier_changed()
	for e: EditLog.WorldEdit in o.edits:
		w.apply_edit(e)
	w.purify_view.auto_tick = false
	w.purify_view.flash(o.cleansed)
	w.show_altar_raise()
	var v: AltarRaise = w.raise_view
	v.auto_tick = false
	var lamp: AltarLight = w.lighting.altar_light
	check(is_equal_approx(lamp.ground_light.texture_scale, 144.0 / 192.0) and is_equal_approx(lamp.actor_light.texture_scale, 144.0 / 192.0), "the light starts at the old edge")
	check_eq(told, [[2, o.cleansed.size()]], "the HUD is told the tier and the tiles")
	check(v.position == d.altar_center_px() and v.radius == 192.0 and w.safe_zone.radius == 192.0 and w.altar.tier == 2, "the ring runs to the new light's edge")
	check(v.reach(0) == AltarRaise.START_PX and is_equal_approx(v.reach(Config.ALTAR_RAISE_RING_TICKS), 192.0)
		and v.reach(10) - v.reach(0) > v.reach(48) - v.reach(38), "fast first, slowing at the edge")
	check(Config.ALTAR_RAISE_RING_TICKS <= 60 and Config.ALTAR_RAISE_FLARE_TICKS <= 60, "within a second")
	var waits: bool = true
	var far: int = 0
	for f: PurifyView.Flash in w.purify_view.flashes:
		waits = waits and f.age == -v.arrives(f.cell) and PurifyView.flash_pixels(f.age - 1).is_empty()
		far = maxi(far, v.arrives(f.cell))
		var px: float = ((Vector2(f.cell) + Vector2(0.5, 0.5)) * Config.TILE).distance_to(v.position)
		waits = waits and (px > 192.0 or absf(v.reach(v.arrives(f.cell)) - px) < 10.0)
	check(waits and w.purify_view.flashes.size() == o.cleansed.size() and far == Config.ALTAR_RAISE_RING_TICKS, "each cleansed tile flashes as the ring passes it")
	w.purify_view.advance(far)
	var shown: int = 0
	for f2: PurifyView.Flash in w.purify_view.flashes:
		shown += 1 if f2.age >= 0 else 0
	check(shown > 0 and shown == w.purify_view.flashes.size(), "once it is out: all of them")
	v.advance(Config.ALTAR_RAISE_RING_TICKS)
	check(v.over() or v.flare != null, "the ring is over")
	check(lamp.ground_light.texture_scale == 1.0 and lamp.actor_light.texture_scale == 1.0, "the light is whole, a texel a pixel")
	v.advance(Config.ALTAR_RAISE_FLARE_TICKS)
	check(v.over(), "and the flare")
	w.show_altar_raise()
	check(w.raise_view != null and not is_instance_valid(v), "another raise takes the last one's place")
	_check_glance(w)


## The altar is off the screen of whoever raises it: the camera goes over (no farther than it must, the player stays on the screen) and the moment
## waits for it with the old picture and light; taken away half way, everything is as after it.
func _check_glance(w: GameWorld) -> void:
	var view: Vector2 = Vector2(Config.VIEW_SIZE)
	check_eq(PlayerCamera.glance_shift(Vector2(500, 500), Vector2(560, 460), view), Vector2.ZERO, "well on the screen: the camera stays")
	var shift: Vector2 = PlayerCamera.glance_shift(Vector2(500, 500), Vector2(490, 320), view)
	check_eq([shift.x, 500.0 + shift.y - view.y / 2.0], [0.0, 320.0 - Config.GLANCE_INSET_PX.y], "180 px up: only as far as shows it")
	check(absf(PlayerCamera.glance_shift(Vector2(500, 500), Vector2(500, 0), view).y) <= view.y / 2.0 - Config.GLANCE_KEEP_PX.y, "never past the player")
	var hold: float = Config.ALTAR_RAISE_GLANCE_SEC
	check_eq([PlayerCamera.glance_share(0.0, hold), PlayerCamera.glance_share(Config.GLANCE_GO_SEC, hold), PlayerCamera.glance_share(Config.GLANCE_GO_SEC + hold, hold),
		PlayerCamera.glance_share(Config.GLANCE_GO_SEC + hold + Config.GLANCE_BACK_SEC, hold)], [0.0, 1.0, 1.0, 0.0], "there, a while, and back")
	check(hold * Config.NET_TICK_RATE >= maxi(Config.ALTAR_RAISE_RING_TICKS, Config.ALTAR_RAISE_FLARE_TICKS), "it stays for the ring and the flare")
	var v: AltarRaise = w.raise_view
	v.auto_tick = false
	w.hold_altar_raise(24)
	v.advance(23)
	check(w.altar.tier == 1 and w.safe_zone.radius == 192.0 and is_equal_approx(w.lighting.altar_light.ground_light.texture_scale, 0.75), "it waits: the old picture and light, the new rule")
	v.advance(1)
	check(w.altar.tier == 2 and v.age == 0, "then the new one")
	w.hold_altar_raise(24)
	v.free()
	check(w.altar.tier == 2 and w.lighting.altar_light.ground_light.texture_scale == 1.0, "cut short: as after it")
	# the altar's node is made anew while the moment waits (in a session someone lifts it, or it goes up again): the wait ends on what stands then
	for cut: bool in [false, true]:
		w.show_altar_raise()
		v = w.raise_view
		v.auto_tick = false
		w.hold_altar_raise(24)
		var was: Altar = w.altar
		w.altar_tier_changed()
		check(not is_instance_valid(was) and w.altar.tier == 2, "made anew with the data's tier")
		if cut:
			v.free()
		else:
			v.advance(24)
		check(w.altar.tier == 2, "its picture stays (%s)" % ("cut short" if cut else "waited out"))
	w.show_altar_raise()
	v = w.raise_view
	v.auto_tick = false
	w.hold_altar_raise(24)
	var stood: Rect2i = w.data.altar_rect
	w.data.altar_rect = Rect2i()
	w._altar_moved()
	v.advance(24)
	check(w.altar == null and v.age == 0, "lifted meanwhile: no altar to change")
	w.data.altar_rect = stood
	w._altar_moved()
	check(w.altar.tier == 2, "put down: tier 2")


func _open(args: Array) -> Main:
	var all: PackedStringArray = ["--save-dir=" + _dir]
	for a: Variant in args:
		all.append(str(a))
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(all)
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


## The build before this piece wrote it: tier 1, the altar moved beside an ash zone, the saint dead, its relic and ten silver ore in the bag.
func _check_old_world() -> void:
	var store: SaveStore = SaveStore.new(_dir)
	SaveWorldTest._write(store.world_path("Old"), FileAccess.get_file_as_bytes(FIXTURE_WORLD))
	SaveWorldTest._write(store.character_path("r79"), FileAccess.get_file_as_bytes(FIXTURE_CHARACTER))
	var saved: WorldSave.Saved = WorldSave.load_from(store.world_path("Old"))
	if not check(saved.ok() and SaveWorldTest.only_his_goods(saved), "it loads: %s" % saved.error):
		return
	var before: String = saved.maps[Config.MAP_SURFACE].content_hash()
	var flags: Array = ["--world=Old", "--character=r79", "--test-no-spawns"]
	var main: Main = await _open(flags)
	var d: WorldData = main.world.data
	var p: Player = main.player
	check(main.world_progress().altar_tier == 1 and main.world_progress().boss2_defeated and main.world.safe_zone.radius == 144.0, "opened: tier 1, 9 tiles, the saint dead")
	check_eq(d.content_hash(), before, "its surface as written")
	check(p.inventory.count_of(Config.SAINT_RELIC) == 1 and p.inventory.count_of(&"ore_silver") == 10 and p.inventory.armor.id == &"armor_t1"
		and p.inventory.armor.durability == 60, "its character too")
	var cells: Array[Vector2i] = CorruptionSpread.cleanse_cells(d, 2)
	var corrupted: int = Purify.corrupted_count(d)
	check(cells.size() > 20 and cells.size() < corrupted, "%d of %d corrupted tiles in the new light's reach" % [cells.size(), corrupted])
	var rare: Vector2i = d.rare_zone.center
	# the raise at a relic bench, as a player does it
	var at: Vector2i = Vector2i(-1, -1)
	for y: int in range(d.altar_rect.end.y, d.altar_rect.end.y + 8):
		for x: int in range(d.altar_rect.position.x - 6, d.altar_rect.end.x + 6):
			var free: bool = at.x < 0
			for i: int in Config.RELIC_BENCH_FOOTPRINT.x:
				var t: Vector2i = Vector2i(x + i, y)
				free = free and Movement.can_stand(d, Arena.spawn_feet(t)) and Movement.can_stand(d, Arena.spawn_feet(t + Vector2i(0, 1)))
			if free:
				at = Vector2i(x, y)
	for i2: int in Config.RELIC_BENCH_FOOTPRINT.x:
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at + Vector2i(i2, 0), WorldData.PLACEABLE_RELIC))
	p.teleport(Arena.spawn_feet(at + Vector2i(1, 1)))
	main.open_crafting(Crafting.station_near(d, p.sim_position))
	check(main.crafting_open() and not main.hud.crafting.recipes.has(Crafting.recipe(Config.ALTAR_UPGRADE)), "the leader's raise, done long ago: no row of it")
	main.close_crafting()
	p.inventory.add(Config.BOSS_RELIC, 1)
	main.craft_row(_open_row(main, Config.ALTAR_UPGRADE))
	check(main.world_progress().altar_tier == 1 and p.inventory.count_of(Config.SAINT_RELIC) == 1 and p.inventory.count_of(Config.BOSS_RELIC) == 1 and main.hud.refused_now() ==
		NamesKo.refusal(Crafting.WHY_TIER_PAST, "recipe"), "with another of its relics at tier 1: refused, and told")
	p.inventory.remove(SessionHost.slot_with(p.inventory, Config.BOSS_RELIC), 1)
	main.craft_row(_open_row(main, Config.ALTAR_UPGRADE2))
	check(main.world_progress().altar_tier == 2 and p.inventory.count_of(Config.SAINT_RELIC) == 0, "the saint's raises it")
	check(main.world.safe_zone.radius == 192.0 and main.world.altar.tier == 2 and main.world.raise_view != null and not main.crafting_open(), "12 tiles, the ring, the panel closed")
	check(main.hud._note_texts.has(NamesKo.altar_raised(2)) and main.hud._note_texts.has(NamesKo.altar_cleansed(cells.size())), "the HUD says both")
	check(Purify.corrupted_count(d) == corrupted - cells.size() and CorruptionSpread.cleanse_cells(d, 2).is_empty(), "the land round it is clean")
	for i3: int in 3:
		main._physics_process(TICK)
	check_eq(main.arenas[Config.MAP_SURFACE].safe.radius, 192.0, "the heretics' light rule")
	var after: String = d.content_hash()
	main.save_now("test")
	_quit(main)
	var again: Main = await _open(flags)
	check(again.world_progress().altar_tier == 2 and again.world.safe_zone.radius == 192.0 and again.world.altar.tier == 2 and again.world.raise_view == null,
		"saved and opened: tier 2, 12 tiles, no ring")
	check_eq(again.world.data.content_hash(), after, "the clean land stays")
	check_eq(again.world.data.rare_zone.center, rare, "the rare zone where it was")
	check_eq(again.player.inventory.count_of(Config.SAINT_RELIC), 0, "the relic stays spent")
	_quit(again)


## Opens the panel of the station next to the player; the row of recipe `id` (-1: not shown).
func _open_row(main: Main, id: StringName) -> int:
	main.open_crafting(Crafting.station_near(main.world.data, main.player.sim_position))
	for i: int in main.hud.crafting.recipes.size():
		if main.hud.crafting.recipes[i].id == id:
			return i
	check(false, "the panel shows %s" % id)
	return -1


func _check_golden() -> void:
	for tier: int in GOLDEN_SURFACES.size():
		check_eq(surfaces_md5(tier), GOLDEN_SURFACES[tier], "tier %d worlds: the shrines, the second entrance, the guard and 400 spreads as before" % tier)
	check_eq(",".join(ItemDB.ids().slice(0, ITEMS_BEFORE)).md5_text(), GOLDEN_ITEMS, "the first %d items keep their indices" % ITEMS_BEFORE)
	var lines: PackedStringArray = []
	for r: Crafting.Recipe in Crafting.recipes().slice(0, RECIPES_BEFORE):
		lines.append(r.describe())
	check_eq("\n".join(lines).md5_text(), GOLDEN_RECIPES, "the first %d recipes keep their indices and what they take" % RECIPES_BEFORE)


## The small shrines' places, the second entrance's, the guard's radius and the corruption and floor after 400 spread ticks, over six surfaces at
## altar tier `tier`.
static func surfaces_md5(tier: int) -> String:
	var h: HashingContext = HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	for seed: int in [1, 5, 9]:
		for village: int in [Village.Kind.NONE, Village.Kind.FRONT]:
			var d: WorldData = SurfaceGen.generate(seed, Config.MAP_SIZE, village)
			d.progress = WorldProgress.new()
			d.progress.altar_tier = tier
			var spots: Array[Vector3i] = SurfaceGen.ash_shrine_spots(d, d.ash_centres)
			h.update(str(spots).to_utf8_buffer())
			SpreadTest.put(d, SurfaceGen.ash_shrine_edits(spots))
			var way2: Rect2i = SurfaceGen.entrance2_spot(d)
			h.update(str(way2).to_utf8_buffer())
			SpreadTest.put(d, SurfaceGen.entrance2_edits(way2))
			h.update(str(CorruptionSpread.guard_zone(d).radius).to_utf8_buffer())
			var sp: CorruptionSpread = CorruptionSpread.new()
			sp.setup(d, DungeonGen.generate(seed), seed, d.ash_centres)
			SpreadTest.spread_ticks(sp, 400)
			h.update(d.layers[WorldData.Layer.CORRUPTION])
			h.update(d.layers[WorldData.Layer.FLOOR])
	return h.finish().hex_encode()
