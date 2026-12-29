extends "res://tests/base_test.gd"
## Save corpus maker (game/tests/fixtures/saves/README.md). Copied as tests/test_corpus_make.gd into the build of a commit that shipped a save format
## (with tests/save_corpus_state.gd), it plays a short scripted session through main.tscn offline the way that build's own tests do
## (test_save_main: save flags, the game's handlers stepped by hand) and quits, so that build writes its world and character files:
##   the dungeon: walls mined (broken and cracked), heretics left there, the leader killed (a pillar rubble, one cracked);
##   the altar raised a tier and carried to a new place; around it stone walls, a door, floor pieces, a lantern, a storage chest with items
##   stored, a workbench, three fields (tilled, planted, watered); a tree chopped and one felled; corrupted ground purified; a death (its
##   bag); a character with money, fine herbs, a worn sword and worn armour. Where the build has it: the clock at the afternoon (2-3),
##   heretic kinds and an elite (2-3), the corruption spread run fast with a shrine hit and one broken (2-3), the second dungeon mined (R75),
##   the corrupted saint killed (R77), the altar's second tier (R79), the body colours (2-2). format-29 (world 7, character 2): every
##   cell of the wider formats a game can hold, set by hand (_wider_cells), and what only a file holds written into the files, which the
##   build then opens, carries and writes again (_patch_files).
## Then it opens the files again in the same build and checks they give back what it saw (save_corpus_state.gd), and copies them to
## --corpus-out as <tag>_world.evw, <tag>_character.json and <tag>_expect.json. Flags after "--": --corpus-out=<dir>, --corpus-tag=<commit>,
## --corpus-class=<class>, --corpus-seed=<n>, --corpus-hair=<n>, --corpus-outfit=<n> (2-2 builds).

const State := preload("res://tests/save_corpus_state.gd")
const TICK: float = 1.0 / 60.0
const WORLD: String = "corpus"
const CHARACTER: String = "corpus"
## The surface's clock where a build has one (2-3, DayClock.set_ticks as --time=<tick>): the afternoon, not the morning a file without a
## clock opens at.
const AFTERNOON_TICKS: int = 30000

var _out: String = ""
var _dir: String = ""
var _cells: Array = []
var _did: PackedStringArray = []


func run() -> Array[String]:
	var args: Dictionary = _args()
	_out = str(args.get("corpus-out", ""))
	if not check(not _out.is_empty(), "--corpus-out=<dir> given"):
		return failures
	var tag: String = str(args.get("corpus-tag", "corpus"))
	_dir = str(args.get("corpus-saves", ""))
	if not check(not _dir.is_empty() and not FileAccess.file_exists(SaveStore.new(_dir).world_path(WORLD)),
			"--corpus-saves=<an empty folder> given"):
		return failures
	DirAccess.make_dir_recursive_absolute(_dir)
	var flags: Array = ["--world=" + WORLD, "--character=" + CHARACTER, "--class=" + str(args.get("corpus-class", "miner")),
		"--seed=" + str(args.get("corpus-seed", "7"))]
	var probe: CliOptions = CliOptions.parse(PackedStringArray())
	if probe.get("hair") != null and args.has("corpus-hair"):
		flags.append_array(["--hair=" + str(args["corpus-hair"]), "--outfit=" + str(args["corpus-outfit"])])
	if probe.get("spread_fast") != null:
		flags.append("--spread-fast")
	var main: Main = await _open(flags)
	if not check(main.player != null, "the game opened with a new world and character"):
		return failures
	var clock: Object = main.get("day_clock")
	if clock != null:
		clock.call("set_ticks", AFTERNOON_TICKS)  # what --time=<tick> does (a test's Main takes only the save flags from save_flags)
	_step(main, 1)
	var p: Player = main.player
	_dungeon(main, p, Config.MAP_DUNGEON)
	check(main.world_progress().raise_altar(), "the altar goes up a tier")
	main.world.altar_tier_changed()
	_did.append("tier %d" % main.world_progress().altar_tier)
	var m2: Variant = _k("MAP_DUNGEON2")
	if m2 != null:
		var second: int = m2
		_dungeon(main, p, second)
		if main.world_progress().raise_altar():  # R79: the second tier, once the saint is dead
			main.world.altar_tier_changed()
			_did.append("tier %d" % main.world_progress().altar_tier)
	_move_altar(main, p)
	_build(main, p)
	_farm(main, p)
	_trees(main, p)
	_purify(main, p)
	_spread(main)
	_die(main, p)
	_character(p)
	if main.prayer != null:
		main.prayer.prayers = 3  # prayers made (the next one's directions), as the build's own restart test
	_step(main, 120)
	var wider: bool = _wider_cells(main, p)  # format-29 (after the last tick: nothing moves them before the save)
	var want: Dictionary = State.describe(main, _cells)
	_quit(main)
	var store: SaveStore = SaveStore.new(_dir)
	if wider:
		# format-29: what only a file holds goes into the files by hand; the build opens them (nothing fitted, and what it saw live is
		# there), carries them and writes them again: those are the files kept, and what it saw then is the expectation.
		_patch_files(store.world_path(WORLD), store.character_path(CHARACTER))
		var mid: Main = await _open(["--world=" + WORLD, "--character=" + CHARACTER])
		if not check(mid.loaded != null and mid.player != null and mid.loaded.fitted.is_empty(), "the build opens the files with the hand-made cells, nothing fitted"):
			return failures
		var seen: Dictionary = State.describe(mid, _cells)
		for line: String in State.differences(want, seen, "", PackedStringArray(["/gifts", "/kept", "/boss3", "/procession"])):
			check(false, "opened again the build gives back what it had live: " + line)
		check_eq(State.normal([seen["gifts"], seen["kept"], seen["boss3"], seen["procession"]]),
			State.normal([GIFTS, LATER_KEYS, [2, 77, 5, 9, [3, 0], [true, false]], [1, _priest, 2400, 20]]), "and what the files were given by hand")
		want = seen
		_quit(mid)
		var c: CharacterSave.Result = CharacterSave.load_from(store.character_path(CHARACTER))
		check(c.ok() and c.fitted.is_empty(), "the character file it wrote again reads with nothing fitted: %s %s" % [c.error, c.fitted])
	want["made"] = {"tag": tag, "did": _did}
	_copy(store.world_path(WORLD), _out.path_join(tag + "_world.evw"))
	_copy(store.character_path(CHARACTER), _out.path_join(tag + "_character.json"))
	var f: FileAccess = FileAccess.open(_out.path_join(tag + "_expect.json"), FileAccess.WRITE)
	f.store_string(State.to_text(want))
	f.close()
	note("did: " + ", ".join(_did))
	# The same build opens them again and gives back what it saw (else the fixture would test the maker, not the loader).
	var again: Main = await _open(["--world=" + WORLD, "--character=" + CHARACTER])
	if check(again.loaded != null and again.player != null, "the same build opens them again"):
		var got: Dictionary = State.describe(again, _cells)
		for line: String in State.differences(want, got, "", PackedStringArray(["/made"])):
			check(false, "the same build gives back: " + line)
	_quit(again)
	return failures


# --- the session ------------------------------------------------------------------------------------------------------------------

## Down to map `m`: walls mined (two broken, one cracked), two heretics left standing (2-3: a kind and an elite), its boss killed (the leader's pillars: one rubble, one cracked), back up.
func _dungeon(main: Main, p: Player, m: int) -> void:
	if not check(main.travel(m), "down to map %d" % m):
		return
	var d: WorldData = main.worlds[m].data
	var start: Vector2i = Aim.feet_cell(p.sim_position)
	var mined: int = 0
	var cracked: int = 0
	for r: int in range(1, 30):
		if mined >= 2 and cracked >= 1:
			break
		for c: Vector2i in _ring(start, r):
			if mined >= 2 and cracked >= 1:
				break
			if not d.in_bounds(c) or not Walls.is_wall(d, c) or Walls.owner_of(d, c) != c:
				continue
			if Walls.hardness(d, c) > Mining.hardness_cap(p.class_id()):
				continue
			var stand: Vector2i = _open_next_to(d, c)
			if stand == Walls.NO_CELL:
				continue
			_stand(p, stand)
			_box(m, Rect2i(c - Vector2i(2, 2), Vector2i(5, 5)))
			if mined < 2:
				for i: int in 40:
					if not Walls.is_wall(d, c):
						break
					main._on_action_impact(Mining.PICKAXE, 0, c)
				if not Walls.is_wall(d, c):
					mined += 1
			else:
				main._on_action_impact(Mining.PICKAXE, 0, c)
				if Walls.is_wall(d, c) and Walls.hits_at(d, c) > 0:
					cracked += 1
	check(mined >= 2 and cracked >= 1, "map %d: walls mined (%d) and cracked (%d)" % [m, mined, cracked])
	_did.append("map %d mined %d cracked %d" % [m, mined, cracked])
	# Two heretics away from the stairs (they stay where they stand when the map empties).
	var a: Arena = main.arenas.get(m, null)
	if a != null:
		var kinds: Variant = _k("HERETIC_KINDS")
		var put: int = 0
		for r2: int in range(6, 30):
			if put >= 2:
				break
			for c2: Vector2i in _ring(start, r2):
				if put >= 2:
					break
				if d.in_bounds(c2) and not Walls.is_wall(d, c2) and d.get_value(WorldData.Layer.PLACEABLE, c2) == 0 and r2 % 3 == 0:
					if kinds == null:
						a.call("spawn_heretic", Arena.spawn_feet(c2))
					else:
						var kd: Dictionary = kinds
						var names: Array = kd.keys()
						a.call("spawn_heretic", Arena.spawn_feet(c2), names[(put + 1) % names.size()], put == 1)
					put += 1
		_did.append("map %d heretics %d" % [m, put])
	# Its boss (its relic comes to whoever the fight has on the map: back at the stairs, a few ticks there).
	_stand(p, start)
	_step(main, 2)
	var f: BossFight = main.arenas[m].boss if main.arenas.has(m) else null
	if f != null and f.sim != null:
		var saint: bool = false
		if f.has_method("saint"):
			saint = f.call("saint")
		if not saint and f.pillars.size() >= 3:
			f.set_pillar_hits(1, BossFight.Pillar.hits_per_state() * 3)
			f.set_pillar_hits(2, BossFight.Pillar.hits_per_state())
		f.wake([] as Array[Player])
		for i: int in 50:
			if f.sim.hp <= 0:
				break
			f.hit(f.sim.hp, p.get_instance_id())
		_step(main, 2)
		check(f.sim.hp <= 0, "map %d: its boss is dead" % m)
		_did.append("map %d boss dead %s" % [m, str(f.sim.hp <= 0)])
	check(main.travel(Config.MAP_SURFACE), "back up from map %d" % m)


## The altar picked up and put down a few tiles away (AltarMove's rules).
func _move_altar(main: Main, p: Player) -> void:
	var d: WorldData = main.world.data
	var was: Rect2i = d.altar_rect
	_box(Config.MAP_SURFACE, was.grow(1))
	_stand(p, was.position + Vector2i(was.size.x / 2, was.size.y + 1))
	main.pick_up_altar(p)
	if not check(p.carrying_altar, "the altar is carried"):
		return
	for r: int in range(6, 20):
		for c: Vector2i in _ring(was.position, r):
			_stand(p, c + Vector2i(1, 3))
			if main.place_altar(p, c).is_empty():
				_box(Config.MAP_SURFACE, d.altar_rect.grow(1))
				_did.append("altar from %d,%d to %d,%d" % [was.position.x, was.position.y, d.altar_rect.position.x, d.altar_rect.position.y])
				return
	check(false, "the altar is put down somewhere new")


## Plain ground (grass, nothing on any layer) at `c` and the tile below it (a wall's face).
static func _plain(d: WorldData, c: Vector2i) -> bool:
	for t: Vector2i in [c, c + Vector2i(0, 1)]:
		if not d.in_bounds(t) or d.terrain_at(t) != Terrain.GRASS:
			return false
		for layer: int in [WorldData.Layer.WALL, WorldData.Layer.ORE, WorldData.Layer.VEGETATION, WorldData.Layer.CORRUPTION,
				WorldData.Layer.PLACEABLE, WorldData.Layer.FLOOR_PIECE]:
			if d.get_value(layer, t) != 0:
				return false
	return true


## Item `id` placed with a right click (Main._on_place_requested: a build piece, a station or the chest, a seed) on the plain tile nearest
## the altar where the rules take it (`light`: only in its light), the feet beside it. Returns the tile (Walls.NO_CELL: nowhere).
func _place_near(main: Main, p: Player, id: StringName, light: bool) -> Vector2i:
	var d: WorldData = main.world.data
	var centre: Vector2i = d.altar_rect.get_center()
	for r: int in range(3, 16):
		for c: Vector2i in _ring(centre, r):
			if not _plain(d, c) or (light and not Farming.in_light(d, c)):
				continue
			_put(p, 6, id, 5)
			_stand(p, c + Vector2i(1, 1))  # beside the face tile a wall blocks (the tile below it)
			var before: String = _top(d, c)
			main._on_place_requested(6, c)
			if _top(d, c) != before:
				_box(Config.MAP_SURFACE, Rect2i(c - Vector2i(2, 1), Vector2i(5, 4)))
				return c
	return Walls.NO_CELL


## Near the altar: stone walls, a door, floor pieces, a lantern, a storage chest with items stored in it, a workbench.
func _build(main: Main, p: Player) -> void:
	var placed: PackedStringArray = []
	for id: StringName in [&"stone_floor", &"stone_floor", &"stone_wall", &"stone_wall", &"door", &"lantern", &"workbench", &"storage_chest"]:
		if ItemDB.has(id) and _place_near(main, p, id, id == &"workbench" or id == &"storage_chest") != Walls.NO_CELL:
			placed.append(String(id))
	_did.append("built " + " ".join(placed))
	check(placed.size() == 8, "walls, a door, floor pieces, a lantern, a workbench and a chest built: %s" % " ".join(placed))
	var d: WorldData = main.world.data
	var held: Array[Vector2i] = []
	for r0: Rect2i in d.footprints(WorldData.PLACEABLE_CHEST):
		held.append(r0.position)
	if held.is_empty():
		return
	var chest_at: Vector2i = held[0]
	_stand(p, chest_at + Vector2i(1, 1))
	main.open_chest(d.footprint_at(chest_at))
	if not check(main.chest_open(), "the chest opens"):
		return
	for e2: Array in [[&"wild_healing", 5, ItemDB.Grade.FINE], [&"ingot_copper", 3, -1], [&"log", 7, -1], [&"pickaxe_t1", 1, -1]]:
		var id2: StringName = e2[0]
		var n2: int = e2[1]
		var g2: int = e2[2]
		if ItemDB.has(id2):
			_put(p, 6, id2, n2, g2)
			if id2 == &"pickaxe_t1":
				p.inventory.slots[6].durability = maxi(1, p.inventory.slots[6].max_durability() - 30)  # a worn tool
			main.chest_store(6)
	main.close_chest()
	_did.append("chest " + d.chest_at(chest_at).describe())


## Three fields in the light: tilled, planted and watered (the hoe, a seed, the can); tilled and planted; tilled.
func _farm(main: Main, p: Player) -> void:
	var d: WorldData = main.world.data
	var centre: Vector2i = d.altar_rect.get_center()
	var tilled: int = 0
	for r: int in range(3, 16):
		for c: Vector2i in _ring(centre, r):
			if tilled >= 3:
				break
			if not _plain(d, c) or not _plain(d, c + Vector2i(1, 0)) or not Farming.in_light(d, c):
				continue
			_stand(p, c + Vector2i(1, 0))
			main.farm_impact(p, Farming.HOE, c)
			if d.terrain_at(c) != Terrain.SOIL:
				continue
			_box(Config.MAP_SURFACE, Rect2i(c - Vector2i(1, 1), Vector2i(3, 3)))
			if tilled < 2:
				_put(p, 6, Farming.SEEDS[1 + tilled], 2)
				main._on_place_requested(6, c)
			if tilled == 0:
				main.farm_impact(p, Farming.WATERING_CAN, c)
			tilled += 1
	_did.append("fields tilled %d" % tilled)
	check(tilled == 3, "three fields tilled")


## The tree nearest the altar chopped once (its axe hits) and the next one felled (a stump growing back).
func _trees(main: Main, p: Player) -> void:
	var d: WorldData = main.world.data
	var centre: Vector2i = d.altar_rect.get_center()
	var done: int = 0
	for r: int in range(3, 60):
		if done >= 2:
			break
		for c: Vector2i in _ring(centre, r):
			if done >= 2:
				break
			if not d.in_bounds(c) or d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_TREE:
				continue
			var stand: Vector2i = c + Vector2i(0, 1)
			if not d.in_bounds(stand) or d.get_value(WorldData.Layer.PLACEABLE, stand) != 0 or Walls.is_wall(d, stand):
				continue
			_stand(p, stand)
			_box(Config.MAP_SURFACE, Rect2i(c - Vector2i(2, 3), Vector2i(5, 5)))
			for i: int in (1 if done == 0 else 30):
				if d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_TREE:
					break
				main.chop_impact(p, Forest.AXE, c)
			done += 1
	_did.append("trees %d" % done)
	check(done == 2, "two trees chopped")


## Holy water poured on the corrupted ground nearest the altar.
func _purify(main: Main, p: Player) -> void:
	var d: WorldData = main.world.data
	var before: int = Purify.corrupted_count(d)
	var centre: Vector2i = d.altar_rect.get_center()
	for r: int in range(3, 200):
		for c: Vector2i in _ring(centre, r):
			if not d.in_bounds(c) or d.get_value(WorldData.Layer.CORRUPTION, c) == 0:
				continue
			for n: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var stand: Vector2i = c + n
				if not d.in_bounds(stand) or Walls.is_wall(d, stand) or d.get_value(WorldData.Layer.PLACEABLE, stand) != 0:
					continue
				_stand(p, stand)
				_put(p, 6, Purify.HOLY_WATER, 1)
				p.action_slot = 6
				main.holy_water_impact(p, c)
				if Purify.corrupted_count(d) < before:
					_box(Config.MAP_SURFACE, Rect2i(c - Vector2i(2, 2), Vector2i(5, 5)))
					_did.append("purified %d" % (before - Purify.corrupted_count(d)))
					return
	check(false, "corrupted ground purified")


## 2-3 (a build with the spread): a small shrine hit and another broken, then the spread run (--spread-fast) a while.
func _spread(main: Main) -> void:
	var spread: Object = main.get("spread")
	if spread == null:
		return
	var standing: Array = spread.call("standing_shrines")
	var sources: Array = spread.get("sources")
	for k: int in mini(2, standing.size()):
		var i: int = standing[k]
		var src: Object = sources[i]
		var hp: int = src.get("hp")
		var edits: Array = spread.call("damage", i, 3 if k == 0 else hp)
		for e: EditLog.WorldEdit in edits:
			main.world.apply_edit(e)
	_step(main, 600)
	_did.append("spread " + str(spread.call("describe")))


## A death near the altar: its bag (half of each stack) on the ground.
func _die(main: Main, p: Player) -> void:
	var d: WorldData = main.world.data
	_put(p, _free_slot(p), &"stone_a", 6)
	var at: Vector2i = d.altar_rect.get_center() + Vector2i(0, 5)
	for r: int in range(0, 10):
		var found: bool = false
		for c: Vector2i in _ring(at, r):
			if _plain(d, c):
				at = c
				found = true
				break
		if found:
			break
	_stand(p, at)
	_box(Config.MAP_SURFACE, Rect2i(at - Vector2i(3, 3), Vector2i(7, 7)))
	var bags: int = d.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_BAG)
	main._on_died(p)
	check(d.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_BAG) == bags + 1, "a death bag lies there")
	_did.append("deaths %d" % main.deaths)
	_stand(p, Aim.feet_cell(main.world.spawn_point(0)))


## What the character carries out besides what it got (the relics, ore, logs): money, fine herbs, a worn sword (in free slots), worn
## armour, hotbar slot 3 selected.
func _character(p: Player) -> void:
	_put(p, _free_slot(p), ItemDB.MONEY, 137)
	_put(p, _free_slot(p), &"wild_healing", 3, ItemDB.Grade.FINE)
	var sword: int = _free_slot(p)
	_put(p, sword, &"sword_t1", 1)
	p.inventory.slots[sword].durability = 41
	if p.inventory.armor == null:
		p.inventory.wear(ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 23))
	if ItemDB.has(&"hat_t1_ice"):  # the hats (docs/design/gear.md 1)
		p.inventory.wear(ItemStack.new(&"hat_t1_ice", 1, ItemDB.Grade.NONE, 57))
	p.inventory.select(2)
	p.inventory.changed.emit()


## The first empty inventory slot past the hotbar slot the placing uses (6), else the last slot.
static func _free_slot(p: Player) -> int:
	for i: int in p.inventory.slots.size():
		if i != 6 and p.inventory.slots[i] == null:
			return i
	return p.inventory.slots.size() - 1


# --- format-29: the wider formats' cells --------------------------------------------------------------------------------------------

## The third boss's section of a world file (BOS3) as only a file can have it: killed, and its fight's record (dead, two pillars, one
## fallen after three hits).
const BOS3_RECORD: PackedByteArray = [1, 1, 8, 7, 6, 5, 4, 3, 2, 1, 9, 0, 0, 0, 2, 77, 0, 0, 0, 5, 0, 0, 0, 2, 3, 0, 1, 0, 0, 0]
## What a later build may have put into the files: gifts it has had, two keys of the character and a villager this build has no word for.
## Names no build will give a meaning of its own (the fixture is never made again: a real name would one day be read as what it then is).
const GIFTS: Array = ["hat", "corpus_gift"]
const LATER_KEYS: Dictionary = {"corpus_records": {"first": [1200, 4294967295], "second": [0.5, -3]}, "corpus_marks": [3, 17]}
const STRANGER: StringName = &"corpus_stranger"
## The clock of the wider cells: into the night (day 10 min, then night), as the procession they hold has it.
const NIGHT_TICKS: int = 40000

var _priest: int = 0


## A build with the wider formats (world 7, character 2: the cells of a piece, the six worn parts, the foes' and the day's cells): every
## cell a running game can hold gets a value of its own, by hand, as that build's tests set them (nothing in play fills most of them
## yet). False in a build without them. What only a file holds comes after the first quit (_patch_files).
func _wider_cells(main: Main, p: Player) -> bool:
	var progress: WorldProgress = main.world_progress()
	if not State.has_marks() or progress.get("paid") == null or p.inventory.get("worn") == null:
		return false
	# A piece's cells: in the bag, worn, in the chest.
	var keeps: int = _k("HAMMER_KEEPS")
	for st: ItemStack in p.inventory.slots:
		if st != null and st.id == &"sword_t1":
			st.set("rune", 7)
			st.set("element2", 1)
			st.set("tempered", 3)
	if p.inventory.armor != null:
		p.inventory.armor.set("rune", 1)
		p.inventory.armor.set("element2", 2)
		p.inventory.armor.set("tempered", 1)
	var parts: Array[ItemStack] = p.inventory.get("worn")
	for part: ItemStack in parts:
		if part != null:
			part.set("rune", 4)
			part.set("tempered", 2)
	var d: WorldData = main.world.data
	# The merchant: the first thing he has more than one of one short, the last of all gone, the one before it whole.
	for i: int in Shop.offers().size():
		if Shop.offers()[i].cap > 1:
			check(d.shop.set_left(i, Shop.offers()[i].cap - 1), "one of offer %d sold" % i)
			break
	check(d.shop.set_left(Shop.offers().size() - 1, 0), "his last offer sold out")
	for at: Vector2i in d.held_chests():
		for st2: ItemStack in d.chest_at(at).slots:
			if st2 != null and st2.id == &"pickaxe_t1":
				st2.set("rune", 15)
				st2.set("element2", 3)
				st2.set("tempered", keeps)
	# The character: the hat hidden, a recipe kept on the screen.
	p.inventory.call("set_hide_hat", true)
	var pin: Crafting.Recipe = null
	for r: Crafting.Recipe in Crafting.recipes():
		if pin == null and not r.is_upgrade() and main.hud.call("can_pin", r, p.class_id()):
			pin = r
	if check(pin != null and main.hud.has_method("pin_saved"), "a recipe to keep on the screen"):
		main.hud.call("pin_saved", pin)
	# The collection: twelve deer killed (two rows registered) and a third row, two rows' counts (the first, the last of this build's table),
	# every class's chosen skill.
	var col: Collection = main.world_collection()
	for i: int in 12:
		col.note_kill(&"deer")
	check(col.register(&"first_hide_fine") and col.count() == 3, "three rows of the collection registered: %s" % col.describe())
	check_eq([col.call("put_count", 0, 258), col.call("put_count", Collection.total() - 1, 65535)], [true, true], "two rows of the collection get a count")
	for i: int in Config.CLASSES.size():
		check_eq(col.call("choose", i, 1 + i % 2), true, "class %d's chosen skill" % i)
	# The day: the second one, into its night, the farmer served on it and someone this build does not know, money bought in two lanes,
	# favours, the day's marks (one bit without a meaning yet), all four pilgrim roads.
	progress.call("pass_time", 1, 0)
	var clock: Object = main.get("day_clock")
	clock.call("set_ticks", NIGHT_TICKS)
	progress.call("serve", &"farmer")
	progress.set("served_unknown", [STRANGER] as Array[StringName])
	var bought: Dictionary = progress.get("bought")
	bought[&"stone"] = 60
	bought[&"herb"] = 7
	var tales: Dictionary = progress.get("tales")
	tales[&"farmer"] = 3
	tales[STRANGER] = 2
	progress.call("mark", 0x82)
	for road: int in 4:
		progress.call("set_road_place", road, [14, 0, 9, 3][road])
	# The foes: the third boss killed, who paid for each call, the elites' rest, every mark of a heretic, a priest on the surface for the
	# night's procession to follow.
	progress.set("boss3_defeated", true)
	for boss: int in 3:
		progress.call("set_paid", boss, [0x09, 0x1F, 0x04][boss])
	var given: Array = [[true, 0, false, false], [false, 2, false, false], [false, 0, true, true], [false, 1, false, false]]
	var n: int = 0
	for m: int in main.arenas:
		var a: Arena = main.arenas[m]
		a.set("elite_rest", 1234 if m == Config.MAP_SURFACE else 700 + m)
		for h: HereticSim in a.heretics:
			if h.alive():
				var row: Array = given[n % given.size()]
				h.set("spent", row[0])
				h.set("sinks", row[1])
				h.set("bearer", row[2])
				h.set("torch", row[3])
				n += 1
	var surface: Arena = main.arenas[Config.MAP_SURFACE]
	var from: Vector2i = d.altar_rect.position + Vector2i(-12, -12)
	for r2: int in range(0, 12):
		if _priest != 0:
			break
		for c: Vector2i in _ring(from, r2):
			if _plain(d, c):
				var priest: HereticSim = surface.call("spawn_heretic", Arena.spawn_feet(c), &"priest", true)
				priest.set("spent", true)
				priest.set("torch", true)
				_priest = priest.id
				break
	check(_priest != 0 and n >= 2, "a priest stands on the surface, %d heretics have marks" % n)
	_did.append("wider cells: pieces, hat hidden, pinned %s, collection counts and chosen skills, day %d, calls paid, marks on %d heretics, priest %d"
		% [pin.id if pin != null else &"", progress.get("day"), n, _priest])
	return true


## What only a file holds (no game fills it): the third boss's fight and the night's procession in the world file `world`, the gifts had
## and a later build's keys in the character file `character`. Written into the files the build just wrote; the build then opens them,
## carries them and writes them again (run).
func _patch_files(world: String, character: String) -> void:
	var walk: PackedByteArray = [1, 1, 0, 0, 0, 0, 0x60, 0x09, 20, 0]  # from the second shrine, 2400 ticks prayed, 20 escorts gone
	walk.encode_u32(2, _priest)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(world)
	var out: PackedByteArray = bytes.slice(0, 12)  # "EVSW", u16 version, u16 flags, u32 sections
	var at: int = 12
	var put: int = 0
	for i: int in bytes.decode_u32(8):
		var tag: String = bytes.slice(at, at + 4).get_string_from_ascii()
		var size: int = bytes.decode_u32(at + 4)
		var payload: PackedByteArray = bytes.slice(at + 8, at + 8 + size)
		if tag == "BOS3" or tag == "PROC":
			payload = BOS3_RECORD if tag == "BOS3" else walk
			put += 1
		var head: PackedByteArray = tag.to_ascii_buffer()
		head.resize(8)
		head.encode_u32(4, payload.size())
		out.append_array(head)
		out.append_array(payload)
		at += 8 + size
	var md5: HashingContext = HashingContext.new()
	md5.start(HashingContext.HASH_MD5)
	md5.update(out)
	out.append_array(md5.finish())
	check(put == 2 and at + 16 == bytes.size(), "the world file's BOS3 and PROC found")
	var wf: FileAccess = FileAccess.open(world, FileAccess.WRITE)
	wf.store_buffer(out)
	wf.close()
	var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(character))
	sheet["gifts"] = GIFTS
	for key: String in LATER_KEYS:
		sheet[key] = LATER_KEYS[key]
	var cf: FileAccess = FileAccess.open(character, FileAccess.WRITE)
	cf.store_string(JSON.stringify(sheet, "\t", false))
	cf.close()
	_did.append("by hand into the files: BOS3's fight, PROC, gifts, a later build's keys")


# --- helpers ----------------------------------------------------------------------------------------------------------------------

func _args() -> Dictionary:
	var out: Dictionary = {}
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--"):
			var eq: int = raw.find("=")
			out[raw.substr(2, eq - 2) if eq > 0 else raw.substr(2)] = raw.substr(eq + 1) if eq > 0 else ""
	return out


## A Config constant by name (null in a build without it).
func _k(name: String) -> Variant:
	var script: Script = load("res://core/config.gd") as Script
	return script.get_script_constant_map().get(name, null)


func _open(args: Array) -> Main:
	var all: PackedStringArray = ["--save-dir=" + _dir]
	for a: Variant in args:
		all.append(str(a))
	var o: CliOptions = CliOptions.parse(all)
	check(o.errors.is_empty(), "flags %s parse: %s" % [str(args), ", ".join(o.errors)])
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = o
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	if main.player != null:
		main.player.local_input = false
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


static func _step(main: Main, n: int) -> void:
	for i: int in n:
		main._physics_process(TICK)


func _copy(from: String, to: String) -> void:
	check(DirAccess.copy_absolute(from, to) == OK, "copied %s" % to.get_file())


## The feet on the middle of tile `c`.
static func _stand(p: Player, c: Vector2i) -> void:
	p.sim_position = Vector2(c * Config.TILE) + Vector2(Config.TILE / 2.0, Config.TILE / 2.0)


## Hotbar (or inventory) slot `slot` holds `n` of `id` (its default grade unless given).
static func _put(p: Player, slot: int, id: StringName, n: int, grade: int = -1) -> void:
	p.inventory.slots[slot] = ItemStack.new(id, n, ItemDB.normalize_grade(id, grade))
	p.inventory.seen[id] = true  # what it has held (as a pickup marks it)
	p.inventory.changed.emit()


## The cells of the square ring at Chebyshev distance `r` around `c` (row by row).
static func _ring(c: Vector2i, r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(-r, r + 1):
		for x: int in range(-r, r + 1):
			if maxi(absi(x), absi(y)) == r:
				out.append(c + Vector2i(x, y))
	return out


## An open tile next to `c` (not a wall, nothing placed) for the feet, else Walls.NO_CELL.
static func _open_next_to(d: WorldData, c: Vector2i) -> Vector2i:
	for n: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		var s: Vector2i = c + n
		if d.in_bounds(s) and not Walls.is_wall(d, s) and d.get_value(WorldData.Layer.PLACEABLE, s) == 0:
			return s
	return Walls.NO_CELL


## What stands on tile `c` (any layer a piece or a placeable writes), to see whether a placing took.
static func _top(d: WorldData, c: Vector2i) -> String:
	return "%d/%d/%d" % [d.get_value(WorldData.Layer.WALL, c), d.get_value(WorldData.Layer.PLACEABLE, c),
		d.get_value(WorldData.Layer.FLOOR_PIECE, c)]


## Every cell of `box` on map `m` goes into the cells the expectations describe (once each).
func _box(m: int, box: Rect2i) -> void:
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			var e: Array = [m, x, y]
			if not _cells.has(e):
				_cells.append(e)
