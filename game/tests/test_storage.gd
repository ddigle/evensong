extends "res://tests/base_test.gd"
## M7a, the shared storage chest (offline first; ○ gameplay-design §5 "공유 창고: 제단 옆"; PROVISIONAL README "임시값" M7a 공유
## 창고): placement (the alchemy table's rule, plus the whole footprint in the altar's light with Config.CHEST_ONLY_IN_LIGHT:
## outside, half lit, the altar carried and the dungeon refused; spawn slots, crops, gatherables, the altar, another chest
## refused; a station may touch it), the transfer rules (whole stacks, merging, a full chest, a partial move both ways,
## grades and durability kept), the chest in the world (one per footprint, the map's, the content hash covers what it
## holds and nothing else changes for an empty one), the altar moving (the chest stays with its contents and still opens;
## the altar never lands on it; a new chest follows the new light), main.tscn (a click puts it down, F at it opens the
## panel with the inventory and stands the player, clicks move stacks, Tab / F close it, going down closes it) and
## determinism.

const TICK: float = 1.0 / 60.0
## Seed 1: a chest footprint south of the altar wholly in its light, clear of the spawn slots (row 51).
const LIT: Vector2i = Vector2i(63, 51)

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_placement()
	_check_transfer()
	_check_stow()
	_check_stays()
	_check_stay_cards()
	_check_peek()
	_check_world()
	_check_altar_moves()
	await _check_main()
	_check_determinism()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


static func chest_inv(n: int = 1) -> Inventory:
	var inv: Inventory = Inventory.new()
	inv.add(&"storage_chest", n)
	return inv


static func place(d: WorldData, c: Vector2i, inv: Inventory = null, bodies: Array[Vector2] = []) -> WorldItems.Outcome:
	var i: Inventory = inv if inv != null else chest_inv()
	return WorldItems.place(d, Arena.spawn_feet(c + Vector2i(0, 1)), i, 0, c, bodies)


static func apply(d: WorldData, o: WorldItems.Outcome) -> void:
	for e: EditLog.WorldEdit in o.edits:
		EditLog.apply_to_data(d, e)


## Written out here: every corner of every tile of `rect` within the safe radius of the altar centre.
static func lit(d: WorldData, rect: Rect2i) -> bool:
	if not d.altar_rect.has_area():
		return false
	var centre: Vector2 = d.altar_center_px()
	for y: int in range(rect.position.y, rect.end.y + 1):
		for x: int in range(rect.position.x, rect.end.x + 1):
			if Vector2(x * Config.TILE, y * Config.TILE).distance_to(centre) > Config.safe_radius_px():
				return false
	return true


func _check_placement() -> void:
	check(Config.CHEST_ONLY_IN_LIGHT, "CHEST_ONLY_IN_LIGHT on (PROVISIONAL default)")
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var o: WorldItems.Outcome = place(d, LIT)
	check(o.ok(), "a chest south of the altar, in its light (%s)" % o.why)
	var rect: Rect2i = WorldItems.place_rect(WorldData.PLACEABLE_CHEST, LIT)
	check_eq(rect.size, Vector2i(3, 1), "3x1 footprint")
	check(lit(d, rect), "that footprint is lit (written-out rule)")
	check_eq(o.edits.size(), 3, "three edits")
	apply(d, o)
	check(WorldData.placeable_blocks(WorldData.PLACEABLE_CHEST), "it blocks")
	check(Movement.is_blocked(d, LIT), "walking stops at it")
	# Every footprint whose tiles are all in reach of a placer: lit (written-out rule) = allowed, else refused.
	var fresh: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var centre: Vector2i = Aim.cell_of(fresh.altar_center_px())
	var mismatched: int = 0
	var lit_ok: int = 0
	var dark_refused: int = 0
	for y: int in range(centre.y - 10, centre.y + 11):
		for x: int in range(centre.x - 10, centre.x + 11):
			var c: Vector2i = Vector2i(x, y)
			var r: Rect2i = WorldItems.place_rect(WorldData.PLACEABLE_CHEST, c)
			var oo: WorldItems.Outcome = place(fresh, c)
			if lit(fresh, r):
				if oo.ok():
					lit_ok += 1
			elif oo.ok():
				mismatched += 1
			elif oo.why == Storage.WHY_LIGHT:
				dark_refused += 1
	check_eq(mismatched, 0, "no chest anywhere outside the light (21x21 targets around the altar)")
	check(lit_ok > 10 and dark_refused > 100, "lit spots take it (%d), dark ones say outside the light (%d)" % [lit_ok, dark_refused])
	# Half lit: a footprint with one corner out.
	var half: Vector2i = Vector2i(-1, -1)
	for x2: int in range(centre.x - 9, centre.x + 9):
		var r2: Rect2i = WorldItems.place_rect(WorldData.PLACEABLE_CHEST, Vector2i(x2, LIT.y + 1))
		var some: bool = false
		for t: int in 3:
			if lit(fresh, Rect2i(r2.position + Vector2i(t, 0), Vector2i.ONE)):
				some = true
		if some and not lit(fresh, r2):
			half = Vector2i(x2, LIT.y + 1)
			break
	if check(half.x >= 0, "a half-lit footprint exists"):
		check_eq(place(fresh, half).why, Storage.WHY_LIGHT, "half lit: outside the light")
	# The altar carried: no light at all.
	var carried: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	apply_edits(carried, AltarMove.pickup_edits(carried))
	check(not carried.altar_rect.has_area(), "the altar picked up")
	check_eq(place(carried, LIT).why, Storage.WHY_LIGHT, "the altar carried: no light, no chest")
	# The dungeon: no altar there.
	var dun: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var arrival: Vector2i = Aim.feet_cell(DungeonGen.arrival_below(DungeonGen.exit_rect(dun)))
	check_eq(place(dun, arrival + Vector2i(0, 2)).why, Storage.WHY_LIGHT, "the dungeon: outside the light")
	# loop 12-23: with a start village its free grass takes one too, and no refusal sends the chest away from where it may go: on a path or a
	# house it says the grass in the village, outside both it says where the chest goes (they used to say "out of the village" and "only in
	# the light" in turn).
	var home: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, Village.Kind.FRONT)
	var ground: Rect2i = Village.rect(home)
	var taken: int = 0
	var said: Dictionary[String, int] = {}
	for y3: int in range(ground.position.y - 3, ground.end.y + 3):
		for x3: int in range(ground.position.x - 4, ground.end.x + 4):
			var oo3: WorldItems.Outcome = place(home, Vector2i(x3, y3))
			taken += 1 if oo3.ok() and not lit(home, WorldItems.place_rect(WorldData.PLACEABLE_CHEST, Vector2i(x3, y3))) else 0
			said[oo3.why] = said.get(oo3.why, 0) + 1
	check(taken > 0 and said.has(Storage.WHY_HOME) and said.has(Storage.WHY_PAVED), "the village's grass takes a chest (%d), and says so: %s" % [taken, said])
	check(not said.has(WorldItems.WHY_VILLAGE) and not said.has(Storage.WHY_LIGHT), "nobody is sent out of the village, nor only to the light")
	for why3: String in [Storage.WHY_HOME, Storage.WHY_PAVED]:
		check(NamesKo.refusal(why3).contains("마을 안") and not NamesKo.refusal(why3).contains("마을 밖"), NamesKo.refusal(why3))
	# Spawn slots, crops, gatherables, the altar, someone, another chest.
	var refused: int = 0
	var placed: int = 0
	for o_slot: Vector2i in Config.SPAWN_SLOTS:
		var spot: Vector2 = fresh.altar_center_px() + Vector2(o_slot)
		for dx: int in range(-3, 4):
			var tc: Vector2i = Aim.feet_cell(spot) + Vector2i(dx, 0)
			var r3: Rect2i = WorldItems.place_rect(WorldData.PLACEABLE_CHEST, tc)
			if not Rect2(Vector2(r3.position * Config.TILE), Vector2(r3.size * Config.TILE)).intersects(Movement.feet_box(spot)):
				continue
			var oo2: WorldItems.Outcome = place(fresh, tc)
			if oo2.ok():
				placed += 1
			elif oo2.why == WorldItems.WHY_RESERVED or oo2.why == Storage.WHY_LIGHT:
				refused += 1
	check(placed == 0 and refused > 0, "never on a spawn slot (%d refused)" % refused)
	var crop: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	crop.set_value(WorldData.Layer.FLOOR, LIT, Terrain.SOIL)
	crop.set_value(WorldData.Layer.VEGETATION, LIT, Farming.Field.new(Farming.KIND_BUFF, 1).value())
	check_eq(place(crop, LIT).why, WorldItems.WHY_NOT_OPEN, "not on a crop")
	var wet: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	wet.set_value(WorldData.Layer.FLOOR, LIT, Terrain.SOIL)
	wet.set_value(WorldData.Layer.VEGETATION, LIT, Farming.Field.new(Farming.KIND_NONE, 0, true).value())
	check_eq(place(wet, LIT).why, WorldItems.WHY_NOT_OPEN, "not on wet soil")
	var on_altar: Vector2i = fresh.altar_rect.position + Vector2i(1, 2)
	check_eq(place(fresh, on_altar).why, WorldItems.WHY_NOT_OPEN, "not on the altar")
	check_eq(place(fresh, LIT, null, [Arena.spawn_feet(LIT)] as Array[Vector2]).why, WorldItems.WHY_BODY, "not on someone")
	var next_to: Vector2i = LIT + Vector2i(3, 0)
	check_eq(place(d, next_to).why, WorldItems.WHY_TOO_CLOSE, "not touching another chest")
	var station: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	station.put_placeable(Rect2i(LIT.x + 2, LIT.y, 2, 1), WorldData.PLACEABLE_ANVIL)
	check(place(station, LIT).ok(), "touching an anvil is fine (another kind)")
	check_eq(Crafting.station_near(d, Arena.spawn_feet(LIT + Vector2i(0, 1))), null, "a chest is no crafting station")


static func apply_edits(d: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		EditLog.apply_to_data(d, e)


func _check_transfer() -> void:
	var chest: WorldData.Chest = WorldData.Chest.new()
	check_eq(chest.slots.size(), Config.CHEST_SLOTS, "%d slots" % Config.CHEST_SLOTS)
	check(chest.is_empty(), "a new chest is empty")
	var inv: Inventory = Inventory.new()
	inv.add(&"stone_a", 99)
	inv.add(&"stone_a", 40)
	inv.add(&"wild_healing", 5, ItemDB.Grade.FINE)
	inv.add(&"wild_healing", 7)
	inv.add(&"sword_t1", 1)
	inv.stack_at(4).durability = 33
	var m: Storage.Moved = Storage.store(chest, inv, 0)
	check(m.ok() and m.count == 99 and m.left == 0 and inv.stack_at(0) == null, "a full stack goes in whole")
	check_eq(str(chest.slots[0]), "stone_a x99", "into the first slot")
	m = Storage.store(chest, inv, 1)
	check(m.ok() and m.count == 40 and inv.stack_at(1) == null, "40 more")
	check_eq(str(chest.slots[1]), "stone_a x40", "a full stack does not take more: a new slot")
	m = Storage.store(chest, inv, 2)
	m = Storage.store(chest, inv, 3)
	check(str(chest.slots[2]) == "wild_healing x5 (fine)" and str(chest.slots[3]) == "wild_healing x7 (common)",
		"grades kept apart")
	m = Storage.store(chest, inv, 4)
	check(m.ok() and chest.slots[4].id == &"sword_t1" and chest.slots[4].durability == 33, "a worn sword keeps its durability in")
	check_eq(Storage.store(chest, inv, 4).why, Storage.WHY_EMPTY, "an empty slot: nothing")
	# Merging: 30 stones top up the 40.
	inv.add(&"stone_a", 30)
	m = Storage.store(chest, inv, 0)
	check(m.ok() and m.count == 30 and str(chest.slots[1]) == "stone_a x70", "merged into the stack with room")
	# Take back: the sword with its durability, into the first empty slot.
	m = Storage.take(chest, inv, 4)
	var back: ItemStack = null
	for s: ItemStack in inv.slots:
		if s != null and s.id == &"sword_t1":
			back = s
	check(m.ok() and back != null and back.durability == 33 and chest.slots[4] == null, "taken back worn (33)")
	check_eq(Storage.take(chest, inv, 4).why, Storage.WHY_EMPTY, "an empty chest slot: nothing")
	check_eq(Storage.take(chest, inv, 99).why, Storage.WHY_EMPTY, "outside the chest: nothing")
	# format-29 (review): a marked piece goes in and comes out with all that is its own (Storage.moved: its rune, second element and tempered
	# uses beside its durability). Before, only a session's test said so.
	var marked_chest: WorldData.Chest = WorldData.Chest.new()
	var marked_inv: Inventory = Inventory.new()
	marked_inv.add(&"sword_t1", 1)
	var piece: ItemStack = marked_inv.stack_at(0)
	piece.durability = 21
	piece.rune = 9
	piece.element2 = 2
	piece.tempered = 3
	var words: String = str(piece)
	m = Storage.store(marked_chest, marked_inv, 0)
	var held: ItemStack = marked_chest.slots[0]
	check(m.ok() and marked_inv.stack_at(0) == null and held != null and held.marked(), "a marked sword goes in")
	check_eq([str(held), held.rune, held.element2, held.tempered, held.durability], [words, 9, 2, 3, 21],
		"in the chest it has its rune, second element, tempered uses and durability")
	m = Storage.take(marked_chest, marked_inv, 0)
	var out: ItemStack = marked_inv.stack_at(0)
	check(m.ok() and marked_chest.slots[0] == null and out != null, "and comes out")
	check_eq([str(out), out.rune, out.element2, out.tempered, out.durability], [words, 9, 2, 3, 21], "with them all, as it went in")
	check(words.contains("rune=9") and words.contains("element2=2") and words.contains("tempered=3"), "(its words name the three: %s)" % words)
	# A full chest refuses, nothing changes.
	var full: WorldData.Chest = WorldData.Chest.new()
	for i: int in full.slots.size():
		full.slots[i] = ItemStack.new(&"mushroom_a", 99, 0)
	var inv2: Inventory = Inventory.new()
	inv2.add(&"stone_b", 10)
	var before: String = inv2.describe()
	check_eq(Storage.store(full, inv2, 0).why, Storage.WHY_CHEST_FULL, "a full chest: refused")
	check_eq(inv2.describe(), before, "nothing changed")
	# Partial in: one slot with 69 stones, the rest full of mushrooms: a 99 stack moves 30, 69 stay.
	full.slots[5] = ItemStack.new(&"stone_b", 69, 0)
	inv2.add(&"stone_b", 89)
	m = Storage.store(full, inv2, 0)
	check(m.ok() and m.count == 30 and m.left == 69 and inv2.count_of(&"stone_b") == 69 and full.slots[5].count == 99,
		"partial: 30 in, 69 stay")
	# Partial out: an inventory with room for 20 takes 20 of a 99 stack.
	var tight: Inventory = Inventory.new()
	for k: int in tight.size():
		tight.add(&"herb_clump", 99)
	tight.slots[3] = ItemStack.new(&"mushroom_a", 79, 0)
	m = Storage.take(full, tight, 0)
	check(m.ok() and m.count == 20 and full.slots[0].count == 79 and tight.slots[3].count == 99, "partial out: 20 taken, 79 stay")
	check_eq(Storage.take(full, tight, 1).why, Storage.WHY_FULL, "a full inventory: refused")
	# Into a bag holding other things with room: every item and grade stays itself.
	var mixed: WorldData.Chest = WorldData.Chest.new()
	mixed.slots[0] = ItemStack.new(&"planks", 20, ItemDB.Grade.NONE)
	mixed.slots[1] = ItemStack.new(&"wild_healing", 4, ItemDB.Grade.FINE)
	var bag: Inventory = Inventory.new()
	bag.add(&"stone_a", 40)
	bag.add(&"wild_healing", 7)
	check(Storage.take(mixed, bag, 0).ok() and Storage.take(mixed, bag, 1).ok(), "planks and FINE herbs taken into a bag of stones and COMMON herbs")
	check_eq([bag.count_of(&"stone_a"), bag.count_of(&"planks"), bag.count_of(&"wild_healing", ItemDB.Grade.COMMON),
		bag.count_of(&"wild_healing", ItemDB.Grade.FINE)], [40, 20, 7, 4], "nothing became something else")
	# Gear into a chest with one free slot: one at a time.
	var one: WorldData.Chest = WorldData.Chest.new(2)
	one.slots[0] = ItemStack.new(&"stone_a", 1, 0)
	var g: Inventory = Inventory.new()
	g.add(&"bow_t1", 1)
	g.add(&"bow_t1", 1)
	check(Storage.store(one, g, 0).ok() and Storage.store(one, g, 1).why == Storage.WHY_CHEST_FULL, "two bows, one slot: one goes")
	check(Storage.store(null, g, 1).why == Storage.WHY_NO_CHEST, "no chest: refused")


## What a chest aimed at shows (Storage.most_of, Hud.peek_rect): the three it holds most of, beside the prompt and before the skill row.
func _check_peek() -> void:
	var c: WorldData.Chest = WorldData.Chest.new()
	check(Storage.most_of(c, 3).is_empty() and Storage.most_of(null, 3).is_empty(), "an empty chest, one never filled: nothing")
	c.slots[0] = ItemStack.new(&"planks", 5, 0)
	c.slots[2] = ItemStack.new(&"wild_healing", 4, ItemDB.Grade.COMMON)
	c.slots[3] = ItemStack.new(&"stone_a", 5, 0)
	c.slots[5] = ItemStack.new(&"wild_healing", 4, ItemDB.Grade.FINE)
	c.slots[9] = ItemStack.new(&"sword_t1", 1, 0)
	check_eq(Storage.most_of(c, 3).keys(), [&"wild_healing", &"planks", &"stone_a"], "the most first, both grades as one; as many: as they lie")
	check_eq(Storage.most_of(c, 3)[&"wild_healing"], 8, "and how many")
	var view: Vector2i = Vector2i(480, 270)
	var hot: int = Config.HOTBAR_SLOTS
	var at: Rect2i = Hud.prompt_rect(GameSettings.action_label(&"interact"), NamesKo.PROMPT_CHEST, hot, view)
	for n: int in Hud.PEEKS + 1:
		var r: Rect2i = Hud.peek_rect(at, n, hot, view)
		check(r.position.x > Hud.prompt_plate(GameSettings.action_label(&"interact"), NamesKo.PROMPT_CHEST, hot, view).end.x and r.end.x < Hud.skill_slot_origin(0, hot, view).x and r.end.y <= Hud.slot_origin(0, hot, view).y
			and r.position.y > Hud.refused_at(hot, view).y + UiText.LINE, "%d: clear of the prompt, the skill row, the hotbar and a refusal: %s" % [n, r])
		check(n == 0 or r.size.x == n * Hud.PEEK_STEP - 2, "%d icons fit" % n)
	check_eq(Hud.peek_rect(Rect2i(at.position, at.size + Vector2i(20, 0)), 3, hot, view).size.x, 2 * Hud.PEEK_STEP - 2, "a longer key's name: two")
	var hidden: int = 0
	for key: String in ["F", "Space", "Shift", "NumLock", "Backspace", "마우스 5", "Kp Subtract", "Page Down Page Down"]:
		var by: Rect2i = Hud.prompt_rect(key, NamesKo.PROMPT_CHEST, hot, view)
		for n: int in Hud.PEEKS + 1:
			var r: Rect2i = Hud.peek_rect(by, n, hot, view)
			hidden += 1 if n == 0 and not r.has_area() else 0
			check(r.size.x >= 0 and (not r.has_area() or r.end.x < Hud.skill_slot_origin(0, hot, view).x), "'%s', %d: before the skill row or not at all: %s" % [key, n, r])
	check(hidden > 0 and Hud.peek_rect(at, 0, hot, view).has_area(), "setup: the words left out for a key's long name, not for F")
	var most: int = 0
	for id: StringName in ItemDB.ids():
		most = maxi(most, ItemDB.get_def(id).stack_max * Config.CHEST_SLOTS)
	check(str(most).length() * 4 <= Hud.PEEK_STEP, "a chest full of one thing (%d): its number no wider than the step" % most)


## The bag's materials beside their like (Storage.stow): what goes, in what order, what stays, and nothing lost on the way.
func _check_stow() -> void:
	var inv: Inventory = Inventory.new()
	var bag: int = inv.hotbar_size
	var stays: Array[StringName] = [&"sword_t1", &"armor_t1", &"potion_healing", &"torch", &"holy_water", &"meat", Config.BOSS_RELIC, ItemDB.MONEY]
	for i: int in stays.size():
		inv.slots[bag + i] = ItemStack.new(stays[i], 1, maxi(ItemDB.normalize_grade(stays[i], -1), 0))
	inv.slots[0] = ItemStack.new(&"ingot_iron", 3, 0)
	inv.slots[bag + 8] = ItemStack.new(&"ingot_iron", 5, 0)
	inv.slots[bag + 9] = ItemStack.new(&"planks", 6, 0)
	inv.slots[bag + 10] = ItemStack.new(&"wild_healing", 2, ItemDB.Grade.FINE)
	var near: WorldData.Chest = WorldData.Chest.new()
	var next: WorldData.Chest = WorldData.Chest.new()
	for i: int in stays.size():
		near.slots[i] = ItemStack.new(stays[i], 1, maxi(ItemDB.normalize_grade(stays[i], -1), 0))
	var most: int = ItemDB.get_def(&"ingot_iron").stack_max
	near.slots[stays.size()] = ItemStack.new(&"ingot_iron", most - 2, 0)
	for i: int in range(stays.size() + 1, near.slots.size()):
		near.slots[i] = ItemStack.new(&"wild_healing", ItemDB.get_def(&"wild_healing").stack_max, ItemDB.Grade.COMMON)
	next.slots[0] = ItemStack.new(&"ingot_iron", 1, 0)
	var before: Dictionary[StringName, int] = _all_of([inv.slots, near.slots, next.slots])
	var m: Storage.Stowed = Storage.stow(inv, [near, next])
	check_eq(_all_of([inv.slots, near.slots, next.slots]), before, "nothing lost, nothing made")
	check(near.slots[stays.size()].count == most and next.slots[0].count == 4 and inv.stack_at(bag + 8) == null, "the first chest filled up, the next takes the rest")
	check_eq(inv.slots[0].count, 3, "the hotbar's stay")
	check(inv.count_of(&"planks") == 6 and inv.count_of(&"wild_healing") == 2, "none alike, or no room left: they stay")
	check(stays.all(func(id: StringName) -> bool: return inv.count_of(id) == 1), "what is carried to be used stays, alike or not")
	check(m.items == ({&"ingot_iron": 5} as Dictionary[StringName, int]) and m.full and m.beside, "what went, into the one beside too, and that some did not: %s" % m.items)
	m = Storage.stow(inv, [next])
	check(m.items.is_empty() and not m.full, "again: nothing")
	# One of each kind that goes; the first stack finds no room and the last does: still told that some stayed.
	var kinds: Inventory = Inventory.new()
	var goes: Array[StringName] = [&"wild_healing", &"ingot_iron", &"stone_a"]
	for id: StringName in ItemDB.ids():
		if ItemDB.get_def(id).kind == ItemDB.Kind.SEED or ItemDB.get_def(id).kind == ItemDB.Kind.BUILD:
			if not goes.any(func(o: StringName) -> bool: return ItemDB.get_def(o).kind == ItemDB.get_def(id).kind):
				goes.append(id)
	check_eq(goes.size(), 5, "setup: a herb, two materials, a seed and a building piece")
	var takes: WorldData.Chest = WorldData.Chest.new()
	for i: int in goes.size():
		kinds.slots[bag + i] = ItemStack.new(goes[i], 2, maxi(ItemDB.normalize_grade(goes[i], -1), 0))
		takes.slots[i] = ItemStack.new(goes[i], 1, maxi(ItemDB.normalize_grade(goes[i], -1), 0))
	takes.slots[0].count = ItemDB.get_def(goes[0]).stack_max
	for i: int in range(goes.size(), takes.slots.size()):
		takes.slots[i] = ItemStack.new(&"sword_t1", 1, 0)
	m = Storage.stow(kinds, [takes])
	check(kinds.count_of(goes[0]) == 2 and goes.slice(1).all(func(id: StringName) -> bool: return kinds.count_of(id) == 0 and m.items.get(id, 0) == 2),
		"materials, seeds and building pieces go: %s" % m.items)
	check(m.full and not m.beside, "the first stack had no room, though the last did; none beside")
	check_eq(NamesKo.stowed(m), "넣음: %s 2 · %s 2 외 2가지 · 일부 남음" % [NamesKo.item(goes[1]), NamesKo.item(goes[2])], "two by name, the rest counted")
	m.full = false
	m.beside = true
	m.items = {&"planks": 7}
	check_eq(NamesKo.stowed(m), "넣음: %s 7 (곁 창고에도)" % NamesKo.item(&"planks"), "into the one beside")
	# A finer one lies beside the common ones, in a slot of its own.
	near.slots[stays.size() + 1] = null
	before = _all_of([inv.slots, near.slots])
	m = Storage.stow(inv, [near])
	check(near.slots[stays.size() + 1] != null and near.slots[stays.size() + 1].grade == ItemDB.Grade.FINE and near.slots[stays.size() + 1].count == 2 and inv.stack_at(bag + 10) == null and not m.full,
		"a finer herb beside the common ones, as fine")
	check_eq(_all_of([inv.slots, near.slots]), before, "into an empty slot too: nothing lost, nothing made")
	var p: ChestPanel = ChestPanel.new()
	p.chest = near
	var w: int = p.panel_rect_for(Vector2i(480, 270)).size.x - 2 * ChestPanel.PAD - Hud.SLOT - 5
	p.free()
	for words: String in [ChestPanel.SHARED, NamesKo.hint("stow"), NamesKo.hint("pad_stow")]:
		check(UiText.width(ChestPanel.TITLE) + 6 + UiText.width(words) + 6 + UiText.width("16/16") <= w, "'%s' fits the header" % words)


## In a session (this machine a guest; the host's part played here, Storage.stow_at): the key sends one STOW that names the slots, the bag stays as it is
## till the answer, and the note says what truly went.
func _check_stow_asked(main: Main, slot: int) -> void:
	var p: Player = main.player
	var chest: WorldData.Chest = main.hud.chest.chest
	var was: Array[ItemStack] = Storage.copy_slots(chest)
	var had: String = p.inventory.describe()
	var stone: String = NamesKo.item(&"stone_a")
	var data: WorldData = main.world.data
	main.net.role = NetSession.Role.CLIENT
	main.net.local_ops.clear()
	main.hud._note_texts.clear()
	main.chest_stow()
	main.chest_stow()
	if not check(main.net.local_ops.size() == 1 and p.inventory.describe() == had, "one request however often the key is pressed, nothing moved yet"):
		return
	var f: NetProtocol.InputFrame = main.net.local_ops[0]
	check_eq([f.op, f.map, f.cell, f.count, f.slot], [NetProtocol.Op.STOW, main.current_map, main.hud.chest.rect.position, 0b11 << (slot - p.inventory.hotbar_size), 0],
		"the chest, and the two slots with something to put away: %s" % f.describe_op())
	main._await_stow()
	check(main.hud._note_texts.is_empty() and main._stow_asked != null, "no word before the answer")
	var done: Storage.Stowed = Storage.stow_at(data, p.sim_position, p.inventory, f.cell, f.count)
	check_eq([done.edits.size(), done.items.get(&"stone_a", 0)], [1, 9], "the host's part: %s" % done.items)
	main.net.local_ops.clear()  # answered (over a link: _check_stow_flow of test_net_build)
	main._await_stow()
	check(main.hud._note_texts.has("넣음: %s 9" % stone) and main._stow_asked == null, "the answer is here: the note at once (%s)" % main.hud._note_texts)
	# A friend was first: only 4 find room, or none; or the request never came there.
	for case: String in ["part", "none", "lost"]:
		p.inventory.slots[slot] = ItemStack.new(&"stone_a", 9, 0)
		for i: int in chest.slots.size():
			chest.slots[i] = was[i].copy() if was[i] != null else null
		main.hud._note_texts.clear()
		main.hud._refused = ""
		main.chest_stow()
		f = main.net.local_ops[0]
		if case != "lost":
			for i: int in chest.slots.size():
				chest.slots[i] = ItemStack.new(&"stone_a", ItemDB.get_def(&"stone_a").stack_max, 0)
			chest.slots[0].count -= 4 if case == "part" else 0
			Storage.stow_at(data, p.sim_position, p.inventory, f.cell, f.count)
		main.net.local_ops.clear()
		main._await_stow()
		var said: bool = main.hud.refused_now() == NamesKo.refusal(Storage.WHY_ALIKE_FULL) or main.hud._note_texts.has(NamesKo.refusal(Storage.WHY_ALIKE_FULL))
		check_eq([main.hud._note_texts.has("넣음: %s 4 · 일부 남음" % stone), said, main._stow_asked], [case == "part", case == "none", null], "%s: told as it went (%s)" % [case, main.hud._note_texts])
	# The host is lost before he answers: nothing to wait for, and no word of why nothing went.
	main.hud._note_texts.clear()
	main.hud._refused = ""
	p.inventory.slots[slot] = ItemStack.new(&"stone_a", 9, 0)
	main.chest_stow()
	check(main._stow_asked != null, "setup: asked")
	main.net.role = NetSession.Role.OFFLINE
	main._await_stow()
	check(main._stow_asked == null and main.hud._note_texts.is_empty() and main.hud._refused.is_empty(), "the host is lost: over, without a word (%s)" % main.hud._note_texts)
	main.net.role = NetSession.Role.CLIENT
	main.net.local_ops.clear()
	# What cannot go is said without asking the host.
	main.hud.chest.stays = [&"stone_a"]
	main.chest_stow()
	check(main.net.local_ops.is_empty() and main._stow_asked == null and (main.hud.refused_now() == NamesKo.refusal(Storage.WHY_LEFT) or main.hud._note_texts.has(NamesKo.refusal(Storage.WHY_LEFT))),
		"all of it to stay: said here, no request")
	main.hud.chest.stays = []
	main.hud._note_texts.clear()
	main.net.role = NetSession.Role.OFFLINE
	p.inventory.slots[slot] = ItemStack.new(&"stone_a", 9, 0)
	for i: int in chest.slots.size():
		chest.slots[i] = was[i]
	check_eq(p.inventory.describe(), had, "(the bag as it was)")


## In the open chest: the right click on a bag slot, the ribbon, the card's line and the key; and what is picked by hand goes all the same.
func _check_stay_click(main: Main, slot: int) -> void:
	var p: Player = main.player
	var panel: ChestPanel = main.hud.chest
	var was: Array[ItemStack] = Storage.copy_slots(panel.chest)
	var planks: ItemStack = p.inventory.slots[slot + 1]
	p.inventory.slots[slot] = ItemStack.new(&"stone_a", 6, 0)
	p.inventory.slots[slot + 1] = ItemStack.new(&"sword_t1", 1, 0)
	var at: Vector2 = Vector2(Hud.slot_origin(slot, p.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5)
	_right_click(main, at)
	check(panel.stays == ([&"stone_a"] as Array[StringName]) and panel.ribboned(p.inventory.slots[slot]) and panel.ribboned(p.inventory.slots[0]), "a right click: the stones are to stay, the ribbon on each stack of them")
	main.hud.hover_at(at)
	check(main.hud.card_now().says(NamesKo.hint("unstay")) and not main.hud.card_now().says(NamesKo.hint("stay")), "its card says how to undo it")
	main._chest_input(_action_event(&"drop"))
	check(p.inventory.slots[slot].count == 6 and main.hud.refused_now() == NamesKo.refusal(Storage.WHY_LEFT), "the key leaves them, and says why nothing went: %s" % main.hud.refused_now())
	main.chest_store(slot, true)
	check(p.inventory.slots[slot].count == 3, "half of them by hand goes")
	main.chest_store(slot)
	check(p.inventory.slots[slot] == null, "and all of them")
	main.chest_stay(slot)
	check(panel.stays == ([&"stone_a"] as Array[StringName]), "an empty slot: nothing said, nothing changed")
	main.chest_stay(slot + 1)
	check(panel.stays.size() == 1 and main.hud.refused_now() == NamesKo.refusal(Storage.WHY_STAYS_ANYWAY), "a sword never goes at once: said so")
	main.net.role = NetSession.Role.CLIENT
	main.chest_stay(0)
	check(panel.stays.is_empty() and main.net.local_ops.is_empty(), "in a session too, and the host hears nothing of it")
	main.chest_stay(0)
	check(panel.stays.size() == 1 and panel.ribboned(p.inventory.slots[0]), "on again")
	main.net.role = NetSession.Role.OFFLINE
	main.hud.hover_at(Vector2(-9, -9))
	await await_frames(2)  # the ribbon and the slots drawn once
	_right_click(main, Vector2(Hud.slot_origin(0, p.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5))
	check(panel.stays.is_empty(), "the hotbar's stack of them again: no longer to stay")
	for i: int in was.size():
		panel.chest.slots[i] = was[i]
	p.inventory.slots[slot] = null
	p.inventory.slots[slot + 1] = planks


## A right click at view point `at`, as the mouse sends it.
func _right_click(main: Main, at: Vector2) -> void:
	var slot: int = main.hud.chest.inventory_slot_at(at)
	check(slot >= 0, "setup: a slot under the pointer")
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	main.get_viewport().push_input(move, true)
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_RIGHT
		e.pressed = down
		e.position = at
		e.global_position = at
		main.get_viewport().push_input(e, true)


## What is to stay (ChestPanel.stays) does, every stack and grade of it, and only from being put away at once.
func _check_stays() -> void:
	var inv: Inventory = Inventory.new()
	var bag: int = inv.hotbar_size
	inv.slots[bag] = ItemStack.new(&"wild_healing", 3, ItemDB.Grade.COMMON)
	inv.slots[bag + 1] = ItemStack.new(&"stone_a", 4, 0)
	inv.slots[bag + 9] = ItemStack.new(&"wild_healing", 2, ItemDB.Grade.FINE)
	var chest: WorldData.Chest = WorldData.Chest.new()
	chest.slots[0] = ItemStack.new(&"stone_a", 1, 0)
	chest.slots[1] = ItemStack.new(&"wild_healing", 1, ItemDB.Grade.COMMON)
	var stays: Array[StringName] = [&"wild_healing", &"an_item_of_later"]
	var m: Storage.Stowed = Storage.stow(inv, [chest], stays)
	check(m.items == ({&"stone_a": 4} as Dictionary[StringName, int]) and m.left and not m.full, "the stones go, the herbs are left: %s" % m.items)
	check(inv.count_of(&"wild_healing") == 5 and chest.slots[1].count == 1, "both stacks of the herb, the fine one too")
	m = Storage.stow(inv, [chest], [&"planks"] as Array[StringName])
	check(m.items == ({&"wild_healing": 5} as Dictionary[StringName, int]) and not m.left, "no longer to stay: they go")
	inv.slots[bag] = ItemStack.new(&"planks", 1, 0)
	m = Storage.stow(inv, [chest], [&"planks"] as Array[StringName])
	check(m.items.is_empty() and not m.left, "to stay, and nothing like it in the chest: nothing was left behind")
	for id: StringName in ItemDB.ids():
		var s: ItemStack = ItemStack.new(id, 1, maxi(ItemDB.normalize_grade(id, -1), 0))
		check_eq(Storage.stowable(s), Storage.STOWED.has(ItemDB.get_def(id).kind) and Gear.max_durability(id) <= 0, "%s: may be to stay" % id)
		check(CharacterSave.gift_name(String(id)), "%s: a name the file's \"stays\" can hold" % id)
	check(not Storage.stowable(null), "an empty slot: nothing to stay")


## The line under a bag slot's card in the chest: every material's card still ends over the hotbar, with the mouse and with the controller.
func _check_stay_cards() -> void:
	var p: ChestPanel = ChestPanel.new()
	var inv: Inventory = Inventory.new()
	var tallest: int = 0
	var lines: int = 0
	for pad: bool in [false, true]:
		Pad.on = pad
		for id: StringName in ItemDB.ids():
			for grade: int in 3:
				var s: ItemStack = ItemStack.new(id, 99, grade)
				if not Storage.stowable(s):
					check_eq(p.stay_hint(s), "", "%s: always stays, no line" % id)
					continue
				var c: InfoCard.Content = InfoCard.of_gear(s, inv)
				c.line(NamesKo.hint("store"))
				p.stays = []
				var on: String = p.stay_hint(s)
				p.stays = [id]
				var off: String = p.stay_hint(s)
				check(on != off and on.begins_with(Pad.label(Pad.MARK) + ": " if pad else "우클릭: ") and off.begins_with(on.get_slice(":", 0)), "'%s' then '%s'" % [on, off])
				c.line(on if UiText.width(on) > UiText.width(off) else off)
				tallest = maxi(tallest, InfoCard.height_of(c, InfoCard.rows_of(c).size()))
				lines += 1
	Pad.on = false
	check(lines > 100 and tallest <= InfoCard.BAG_MAX_H, "the tallest of %d: %d of %d px" % [lines, tallest, InfoCard.BAG_MAX_H])
	p.free()


static func _all_of(places: Array) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for slots: Array[ItemStack] in places:
		for s: ItemStack in slots:
			if s != null:
				out[s.id] = out.get(s.id, 0) + s.count
	return out


func _check_world() -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var empty_hash: String = d.content_hash()
	check_eq(empty_hash, SurfaceGen.GOLDEN_HASH, "the generated world's hash is the golden one (no chest, unchanged)")
	check(d.chest_at(LIT) == null, "no chest there yet")
	apply(d, place(d, LIT))
	var placed_hash: String = d.content_hash()
	var c1: WorldData.Chest = d.chest_at(LIT)
	check(c1 != null and c1 == d.chest_at(LIT + Vector2i(-1, 0)) and c1 == d.chest_at(LIT + Vector2i(1, 0)),
		"every tile of its footprint names the one chest")
	check_eq(d.content_hash(), placed_hash, "an empty chest adds nothing to the hash")
	check(d.chests_bytes().is_empty(), "no bytes for an empty chest")
	var inv: Inventory = Inventory.new()
	inv.add(&"ore_iron", 5)
	Storage.store(c1, inv, 0)
	var held_hash: String = d.content_hash()
	check(held_hash != placed_hash, "what it holds is in the hash")
	var copy: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	apply(copy, place(copy, LIT))
	var inv2: Inventory = Inventory.new()
	inv2.add(&"ore_iron", 5)
	Storage.store(copy.chest_at(LIT), inv2, 0)
	check_eq(copy.content_hash(), held_hash, "the same contents: the same hash")
	inv2.add(&"ore_iron", 1)
	Storage.store(copy.chest_at(LIT), inv2, 0)
	check(copy.content_hash() != held_hash, "one more ore: another hash")
	var worn: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	apply(worn, place(worn, LIT))
	var s1: Inventory = Inventory.new()
	s1.add(&"sword_t1", 1)
	Storage.store(worn.chest_at(LIT), s1, 0)
	var full_sword: String = worn.content_hash()
	worn.chest_at(LIT).slots[0].durability = 50
	check(worn.content_hash() != full_sword, "durability is in the hash")
	# A second chest has its own contents.
	var other: Vector2i = Vector2i(63, 44)  # north of the altar, lit
	var o2: WorldItems.Outcome = place(d, other)
	if check(o2.ok(), "a second chest (%s)" % o2.why):
		apply(d, o2)
		check(d.chest_at(other) != c1 and d.chest_at(other).is_empty(), "with its own (empty) contents")


## The altar moves (M5b): the chest stays with its contents and still opens out of the light; the altar never lands on it
## and needs its spawn slots clear of it; the old spot takes no new chest, the new light does.
func _check_altar_moves() -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	apply(d, place(d, LIT))
	var inv: Inventory = Inventory.new()
	inv.add(&"planks", 12)
	Storage.store(d.chest_at(LIT), inv, 0)
	var home: Rect2i = d.altar_rect
	apply_edits(d, AltarMove.pickup_edits(d))
	var west: Rect2i = Rect2i(home.position + Vector2i(-13, -1), home.size)
	check_eq(AltarMove.place_refusal(d, west), "", "the altar goes down 13 tiles west")
	apply_edits(d, AltarMove.place_edits(west))
	check_eq(d.altar_rect, west, "moved")
	var rect: Rect2i = WorldItems.place_rect(WorldData.PLACEABLE_CHEST, LIT)
	check_eq(d.footprint_at(LIT), rect, "the chest stayed")
	check(not lit(d, rect), "now out of the light")
	check_eq(str(d.chest_at(LIT).slots[0]), "planks x12", "its contents with it")
	check_eq(Storage.chest_for(d, Arena.spawn_feet(LIT + Vector2i(0, 1)), LIT), rect, "F still opens it")
	check_eq(place(d, LIT + Vector2i(0, 3)).why, Storage.WHY_LIGHT, "a new chest at the old light: refused")
	var new_lit: Vector2i = Vector2i(west.position.x + 1, west.end.y + 3)
	check(place(d, new_lit).ok(), "the new light takes one")
	# Bring the altar back next to the chest: never on it; not where its spawn slots hit the chest.
	apply_edits(d, AltarMove.pickup_edits(d))
	var on_chest: Rect2i = Rect2i(rect.position + Vector2i(0, -2), Vector2i(3, 3))
	check_eq(AltarMove.place_refusal(d, on_chest), AltarMove.WHY_NOT_OPEN, "the altar on the chest: not open ground")
	var near: Rect2i = Rect2i(rect.position + Vector2i(0, -4), Vector2i(3, 3))
	var why: String = AltarMove.place_refusal(d, near)
	check(why == AltarMove.WHY_SLOTS or why == "", "just north: refused only when a spawn slot hits the chest (%s)" % why)
	var fallback: Rect2i = AltarMove.set_down_rect(d, Arena.spawn_feet(LIT + Vector2i(0, 1)))
	check(fallback.has_area() and not fallback.intersects(rect), "a carrier going down next to it sets the altar down clear of it")


## main.tscn offline: put a chest down with a click, F opens it (the inventory too, the player stands), clicks move
## stacks both ways (the panel's geometry), Tab and F close it, going down closes it.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	p.inventory.add(&"storage_chest", 1)
	p.inventory.add(&"stone_a", 50)
	p.inventory.add(&"sword_t1", 1)
	var cslot: int = 0
	var sword_slot: int = 0
	for i: int in p.inventory.size():
		var st: ItemStack = p.inventory.stack_at(i)
		if st != null and st.id == &"storage_chest":
			cslot = i
		if st != null and st.id == &"sword_t1":
			sword_slot = i
	p.inventory.stack_at(sword_slot).durability = 70
	p.inventory.select(cslot)
	p.teleport(Arena.spawn_feet(LIT + Vector2i(0, 1)))
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, Vector2(LIT * Config.TILE) + Vector2(8, 8), true, true, true, TICK)
	check_eq(main.world.data.footprints(WorldData.PLACEABLE_CHEST).size(), 1, "a click put the chest down")
	check(main.world.fixtures.nodes.has(LIT + Vector2i(-1, 0)), "and it is drawn")
	check_eq(main.world.fixtures.verify()["mismatches"], 0, "fixture view = data")
	p.aim_sector = Aim.Sector.NORTH
	# Aimed at: what it holds, unopened (and no contents made by looking); drawn again as that changes.
	main.world.data.chests.erase(LIT + Vector2i(-1, 0))
	main._show_prompt()
	var bare: String = main.hud._text_key()
	check(main.hud.peeking and main.hud.peek.is_empty() and not main.world.data.chests.has(LIT + Vector2i(-1, 0)), "aimed at: empty, and looking made none")
	main.world.data.chest_at(LIT + Vector2i(-1, 0)).slots[4] = ItemStack.new(&"planks", 7, 0)
	main._show_prompt()
	check(main.hud.peek == ({&"planks": 7} as Dictionary[StringName, int]) and main.hud._text_key() != bare, "the planks in it, drawn anew")
	main.world.data.chest_at(LIT + Vector2i(-1, 0)).slots[4] = null
	main.pick_up()
	main._show_prompt()
	check(not main.hud.peeking, "not while it is open")
	if not check(main.chest_open() and main.hud.open and p.ui_locked, "F at the chest: its panel and the inventory, the player stands"):
		return
	var panel: ChestPanel = main.hud.chest
	check_eq(main.world.fixtures.chest_open, Rect2i(LIT + Vector2i(-1, 0), Vector2i(3, 1)), "2-3: its lid is up while the window is open")
	# Click an inventory slot (the stones): stored.
	var stone_slot: int = -1
	for i2: int in p.inventory.size():
		if p.inventory.stack_at(i2) != null and p.inventory.stack_at(i2).id == &"stone_a":
			stone_slot = i2
	var view: Vector2i = main.hud.view_size()
	check(panel.click_at(Vector2(Hud.slot_origin(stone_slot, p.inventory.hotbar_size, view) + Vector2i(9, 9))), "a click on the stones")
	check_eq(p.inventory.count_of(&"stone_a"), 0, "the stones left the inventory")
	check_eq(str(panel.chest.slots[0]), "stone_a x50", "into the chest")
	check(panel.click_at(Vector2(Hud.slot_origin(sword_slot, p.inventory.hotbar_size, view) + Vector2i(9, 9))), "a click on the sword")
	check(panel.chest.slots[1] != null and panel.chest.slots[1].durability == 70, "the worn sword in, worn")
	check(panel.click_at(Vector2(panel.slot_origin(0) + Vector2i(9, 9))), "a click on the chest's first slot")
	check_eq(p.inventory.count_of(&"stone_a"), 50, "the stones back")
	check(not panel.click_at(Vector2(panel.panel_rect().position) - Vector2(5, 5)), "a click elsewhere: nothing")
	var top_inv: Vector2i = Hud.slot_origin(p.inventory.size() - 1, p.inventory.hotbar_size, view)
	check(panel.panel_rect().end.y <= top_inv.y, "the panel sits above the inventory grid")
	check(panel.panel_rect().position.y >= 0, "and inside the view")
	# While open the player stands.
	var before: Vector2 = p.sim_position
	for t: int in 10:
		p.begin_tick()
		p.tick_controls(Vector2i(1, 0), p.sim_position + Vector2(30, 0), true, true, true, TICK, true, true)
	check_eq(p.sim_position, before, "no walking while the chest is open")
	# M7-fix: a chest slot edit from elsewhere (in a session, the host's for another player's click) redraws the open panel
	# (Main._redraw_chest, which a session's _physics_process calls): the panel draws the world's chest.
	var key: Vector2i = panel.rect.position
	var seen_edits: int = main.world.chest_edits
	check(main.world.apply_edit(EditLog.WorldEdit.chest_slot(key, 5, ItemStack.new(&"ingot_iron", 3, ItemDB.Grade.NONE))),
		"a chest slot edit applied to the world")
	check_eq(main.world.chest_edits, seen_edits + 1, "counted as a chest edit")
	main._redraw_chest()
	check(main._chest_edits_seen == main.world.chest_edits and str(main.world.data.chest_at(key).slots[5]) == "ingot_iron x3"
		and panel.chest == main.world.data.chest_at(key), "the open panel redrawn for it: it draws the world's chest")
	main.world.apply_edit(EditLog.WorldEdit.chest_slot(key, 5, null))
	# The put-down key: the bag's stones beside those in the chest; the rest and the hotbar's stay. In a session nothing, and no word of it.
	p.inventory.clear()
	var alike: int = p.inventory.hotbar_size + 2
	p.inventory.slots[0] = ItemStack.new(&"stone_a", 4, 0)
	p.inventory.slots[alike] = ItemStack.new(&"stone_a", 9, 0)
	p.inventory.slots[alike + 1] = ItemStack.new(&"planks", 5, 0)
	var kept_in: Array[ItemStack] = Storage.copy_slots(panel.chest)
	panel.chest.slots.fill(null)
	main._chest_input(_action_event(&"drop"))
	check(p.inventory.count_of(&"stone_a") == 13 and panel.chest.is_empty(), "none alike in the chest: nothing moves")
	check_eq(main.hud.refused_now(), NamesKo.refusal(Storage.WHY_NOTHING_ALIKE), "and it says so")
	var held_was: int = p.inventory.selected
	p.inventory.selected = 1
	main.hud.hover_at(Vector2(-9, -9))
	main.chest_stow()
	check(main.hud.card_now() == null and main.hud._note_texts.has(NamesKo.refusal(Storage.WHY_NOTHING_ALIKE)), "with no card to say it in: a note")
	p.inventory.selected = held_was
	panel.chest.slots[3] = ItemStack.new(&"stone_a", 1, 0)
	check_eq(panel.told(), "%s: 같은 것 넣기" % GameSettings.action_label(&"drop"), "the header names the key")
	var keys: Array[InputEvent] = InputMap.action_get_events(&"drop")
	for code: Key in [KEY_SPACE, KEY_SHIFT, KEY_NUMLOCK, KEY_BACKSPACE] as Array[Key]:  # put on another key: its name may be long
		var other: InputEventKey = InputEventKey.new()
		other.physical_keycode = code
		InputMap.action_erase_events(&"drop")
		InputMap.action_add_event(&"drop", other)
		check(panel.told().begins_with(GameSettings.label(other) + ": ") and UiText.width(panel.told()) <= panel.told_room(), "'%s' clear of the count (%d of %d px)" % [panel.told(),
			UiText.width(panel.told()), panel.told_room()])
	InputMap.action_erase_events(&"drop")
	for ev: InputEvent in keys:
		InputMap.action_add_event(&"drop", ev)
	_check_stow_asked(main, alike)
	main._chest_input(_action_event(&"drop"))
	check(p.inventory.stack_at(alike) == null and p.inventory.slots[0].count == 4 and p.inventory.count_of(&"planks") == 5 and panel.chest.slots[3].count == 10,
		"the bag's stones in, the hotbar's and the planks stay")
	check(main.hud._note_texts.has("넣음: %s 9" % NamesKo.item(&"stone_a")), "a note says what went: %s" % main.hud._note_texts)
	main.hud._note_texts.clear()
	main._chest_input(_action_event(&"drop"))
	check(p.inventory.slots[0].count == 4 and (main.hud.refused_now() == NamesKo.refusal(Storage.WHY_ON_BAR) or main.hud._note_texts.has(NamesKo.refusal(Storage.WHY_ON_BAR))),
		"its like on the hotbar alone: that stays, and it says so (%s, %s)" % [main.hud.refused_now(), main.hud._note_texts])
	await _check_stay_click(main, alike)
	# The planks have their like in a second chest two tiles on: there they go, unopened. That one full: said of it, not of the open one.
	var second: Vector2i = panel.rect.position + Vector2i(Config.CHEST_FOOTPRINT.x + 1, 0)
	main.world.data.put_placeable(Rect2i(second, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	var there: WorldData.Chest = main.world.data.chest_at(second)
	there.slots[0] = ItemStack.new(&"planks", 1, 0)
	main.chest_stow()
	check(there.slots[0].count == 6 and p.inventory.count_of(&"planks") == 0 and main.hud._note_texts.has("넣음: %s 5 (곁 창고에도)" % NamesKo.item(&"planks")), "into the chest beside: %s" % main.hud._note_texts)
	there.slots.fill(ItemStack.new(&"planks", ItemDB.get_def(&"planks").stack_max, 0))
	p.inventory.slots[alike] = ItemStack.new(&"planks", 5, 0)
	main.chest_stow()
	check(p.inventory.count_of(&"planks") == 5 and (main.hud.refused_now() == NamesKo.refusal(Storage.WHY_ALIKE_FULL) or main.hud._note_texts.has(NamesKo.refusal(Storage.WHY_ALIKE_FULL))), "that one full: said so")
	main.world.data.chests.erase(second)
	main.world.data.put_placeable(Rect2i(second, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_NONE)
	var open_at: Rect2i = panel.rect
	main.close_chest()
	main.net.role = NetSession.Role.CLIENT
	main.open_chest(open_at)
	check_eq(panel.told(), "%s: 같은 것 넣기" % GameSettings.action_label(&"drop"), "in a session the header names the key too")
	main.close_chest()
	main.net.role = NetSession.Role.OFFLINE
	main.open_chest(open_at)
	for i: int in kept_in.size():
		panel.chest.slots[i] = kept_in[i]
	main._chest_input(_action_event(&"toggle_inventory"))
	check(not main.chest_open() and not main.hud.open and not p.ui_locked, "Tab closes it")
	check(not main.world.fixtures.chest_open.has_area(), "2-3: and its lid is down")
	p.aim_sector = Aim.Sector.NORTH  # the locked frames above still turned the aim east
	main.pick_up()
	check(main.chest_open(), "F opens it again")
	main._chest_input(_action_event(&"interact"))
	check(not main.chest_open(), "F closes it")
	# Quality 12-11: beside a downed friend F at the chest is the revive's hold (its window would lock the player and stop the hold).
	var downed: Player = main.add_ally("archer", true)
	downed.teleport(p.sim_position + Vector2(10, 0))
	var f: String = GameSettings.action_label(&"interact")
	check_eq(main.prompt_for(p), PackedStringArray([f + " 길게", "소생"]), "a downed friend beside: the prompt is the revive's")
	check(main.pick_up() and not main.chest_open() and not p.ui_locked, "and F there opens no window (the press is the revive's)")
	# Its session side (review of quality 12-11; the role switched, nothing is sent: no peer): Main.pick_up reads the downed friend from the
	# session's members (players_on); beside him the press queues no PICKUP (so attach_local_op never opens the chest panel here), without
	# him it queues the one PICKUP that opens it. The hold itself is the host's revive (test_net_build).
	var role: int = main.net.role
	var me: NetMember = NetMember.new()
	me.slot = 0
	me.player = p
	me.map_id = p.data.map_id
	var friend: NetMember = NetMember.new()
	friend.slot = 1
	friend.player = downed
	friend.map_id = p.data.map_id
	main.net.role = NetSession.Role.CLIENT
	main.net.members = {0: me, 1: friend}
	main.net.local = me
	main.net.local_ops.clear()
	var taken: bool = main.pick_up()
	var beside: Array[NetProtocol.InputFrame] = main.net.local_ops.duplicate()
	main.net.local_ops.clear()
	main.net.members.erase(1)
	main.pick_up()
	var alone: Array[NetProtocol.InputFrame] = main.net.local_ops.duplicate()
	main.net.local_ops.clear()
	main.net.members.clear()
	main.net.local = null
	main.net.role = role
	check(taken and beside.is_empty() and not main.chest_open(), "session: beside the downed friend F at the chest queues nothing (%d)" % beside.size())
	check(alone.size() == 1 and alone[0].op == NetProtocol.Op.PICKUP, "session: without him it queues the PICKUP that opens the chest")
	main.allies.erase(downed)
	downed.free()
	main.pick_up()
	p.take_hit(Config.PLAYER_HP_MAX)
	main._physics_process(TICK)
	check(not main.chest_open() and not p.ui_locked, "down: closed")
	# The contents belong to the world: another player (a fresh inventory) sees them.
	check(main.world.data.chest_at(LIT).slots[1].id == &"sword_t1", "the chest's contents are the map's")


static func _action_event(action: StringName) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


## The same chest moves twice: the same chest bytes and hash.
func _check_determinism() -> void:
	var out: Array[String] = []
	for run_i: int in 2:
		var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
		apply(d, place(d, LIT))
		var inv: Inventory = Inventory.new()
		inv.add(&"stone_a", 120)
		inv.add(&"ore_copper", 7)
		inv.add(&"armor_t1", 1)
		inv.stack_at(3).durability = 12
		var c: WorldData.Chest = d.chest_at(LIT)
		for slot: int in [0, 1, 2, 3, 0]:
			Storage.store(c, inv, slot)
		Storage.take(c, inv, 1)
		Storage.take(c, inv, 3)
		out.append("%s|%s|%s" % [d.content_hash(), c.describe(), inv.describe()])
	check_eq(out[0], out[1], "the same moves twice: the same chest and hash")
