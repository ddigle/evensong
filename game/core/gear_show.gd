class_name GearShow
extends Node
## --test-gear=<one of SHOWS> (offline, screenshots): the gear's own pictures, from --altar2's anvil in iron gear (Main.ready_kit). Each show is set up
## at the start; what lasts a moment waits for the last frames before the picture (`_moment`).
##   compare  the anvil's panel on the silver armour, its card beside the iron one worn
##   low      the sword in hand is about to break
##   broke    the sword in hand, fire on it, breaks; _spare a silver one does, his iron one in the bag
##   pin      the silver armour kept, the panel closed: what it is short of
##   pinned   the same with the panel open: its header and its row
##   hammer   the sword just mended, its metal at its brightest (Hammer)
##   hammered the second press, in time
##   wear     the bag open on a silver armour, its card (Shift+click puts it on)
##   light    the same with silver on and the rare armour in the bag (● R116); _on it just put on: the note, and 30 stamina enough for a dash
##   worn     the bag open, the worn gear beside it: a sword half gone, a silver armour of ice
##   hint     beside the anvil with a sword and an armour worn down: the prompt counts them
##   door     before the dungeon's entrance with the same two: its prompt counts them too; _bottle the potion he always takes along is not there
##   chest    the silver armour's row with most of its silver in a chest beside the anvil
##   stow     that chest open after the put-down key: the bag's silver went in beside its like, the hide and planks stayed
##   refill   that chest open with potions and torches in it, he back from the dungeon with one potion of his three: the header names the key; refilled  after it
##   stow_left  the same with the silver to stay: its ribbon and its card, the hide beside its like
##   peek     that chest aimed at, shut: what it holds most of stands beside the prompt
##   beside   the same with a second chest near, planks in it: the bag's planks went there
##   mend     a worn sword's repair, its iron in a chest beside the anvil and none in the bag: the chest's mark on the row
##   many     the silver ingot's row after a Shift+click: five made at once
##   batch    the silver ingot's row with Shift held: how many times, and what all of them take, some of it out of a chest
##   first    the first silver gear made at the anvil, its sparks (made at frame FIRST_AT at the latest: a later --frames is later in their flight);
##            _third the third dungeon's first weapon, of his silver one; _third_top its armour
##   shop     the merchant's goods in the first gear: the iron marked better, the iron sword's card
##   sell     an iron sword in the bag about to be sold, the first one in hand
##   slots    six parts in the panel beside the bag (WornPanel.Look), of which the rules know the hat and the top: those two; _empty none, _full all
##            (all but those two as bright outlines: no items yet), _pad the controller on the hat; _named the other look, _two that look with places for a hat and
##            a top alone; _pad_empty, _named_empty, _named_pad none worn, the controller on the cloak's empty slot
##   hat      an iron armour on and four hats in the bag: the empty place's card; _iron, _silver, _ice, _earth that hat's, _on the silver one on, its
##            place's card, _none no hat at all: the empty place says where one is made, _sell an iron one about to be sold
##   makes    the silver ingot's card: what it makes, a hat now and the rest not yet; _chest one in a chest, _sell at the merchant's, _pad the
##            controller on it; _many the planks', more than a row holds; _named with words before the icons; _log the
##            log's, one of them another class's, _log_own without that (InfoCard.test_label, test_own: the ways not taken)
##   cost     a worn sword's card with what mends it, one ingot of two in the bag; _worn the armour's, on
##   better   the first gear on and better in the bag (an element's, a worn one, one of another class): the merchant's arrow on them; _chest and in
##            an open chest, _pad the controller on one, _sell at the merchant's, over what a sale fetches;
##            _tool there with the pickaxe in hand: his iron sword beside the first one on the hotbar, not the silver one behind it
##   find     the silver armour kept on the screen, a chest with little silver under much stone aimed at: the silver first; _chest it open, _shop the
##            iron armour kept, at the merchant's: the ore of both its bars
##   vow      the relic bench on the leader's call with a vow; _many its card as in a session; _fight the fight with how it stands under his bar, _broken the moment it breaks,
##            _again it broke, he has fallen and the player stands by his door: F is for it again, _again_sure once pressed;
##            _kept he has fallen and the silver weapon goes by its new name, _names the card of its row in the worn gear's panel, with two to choose from;
##            _held taken, the same card says what it asks; _row taken, the bench again: its own row says so;
##            _saint the bench on the saint's call in iron alone, silver on him: the card says what breaks it; _tomb that bench on the tomb's vow; _told the same by his room, he asleep
const SHOWS: PackedStringArray = ["vow", "vow_many", "vow_fight", "vow_broken", "vow_again", "vow_again_sure", "vow_kept", "vow_names", "vow_held", "vow_row", "vow_saint", "vow_tomb", "vow_told", "marks", "marks_card", "marks_fight", "compare", "low", "broke", "broke_spare", "pin", "pinned", "hammer", "hammered", "talents", "talents_over", "talents_hat", "wear", "light", "light_on", "worn", "hint", "door", "door_bottle", "first", "first_third", "first_third_top", "chest", "many", "batch", "stow", "refill", "refilled", "stow_left", "beside", "mend", "peek", "shop", "sell",
	"slots", "slots_empty", "slots_full", "slots_pad", "slots_named", "slots_named_full", "slots_two", "slots_pad_empty", "slots_named_empty", "slots_named_pad",
	"hat", "hat_iron", "hat_silver", "hat_ice", "hat_earth", "hat_on", "hat_none", "hat_sell",
	"makes", "makes_chest", "makes_sell", "makes_pad", "makes_many", "makes_named", "makes_log", "makes_log_own", "cost", "cost_worn", "better", "better_chest", "better_pad", "better_sell", "better_tool", "find", "find_chest", "find_shop"]
## The hats of the scenes, in the bag, and which one's card each shows.
const HATS: Dictionary[String, StringName] = {"hat_iron": &"hat_t1", "hat_silver": &"hat_t2", "hat_ice": &"hat_t1_ice", "hat_earth": &"hat_t2_earth"}
## Those with the controller on a part's slot: the hat's, or the last one's (the cloak's, empty).
const PADS: PackedStringArray = ["slots_pad", "slots_pad_empty", "slots_named_pad"]
## What he would drink, eat or pour in marks_fight, on the hotbar.
const BOTTLES: Array[StringName] = [&"potion_healing", &"mushroom_soup", &"holy_water"]
## IMPL: frames before the picture (--frames) the moment comes.
const BEFORE: int = 6
## IMPL (first).
const FIRST_AT: int = 140
## IMPL: and at least this many after the start: the HUD has seen the bag as it was.
const AFTER: int = 5

var main: Main
var what: String = ""
var frames: int = 0
var _since: int = 0
var _blade: ItemStack


static func start(p_main: Main, p_what: String, p_frames: int, p_picture: bool = false) -> void:
	var s: GearShow = GearShow.new()
	s.name = &"GearShow"
	s.main = p_main
	s.what = p_what
	s.frames = p_frames
	p_main.hud.crafting.set_process_input(not p_picture)  # the desk's mouse lies over some row or other
	p_main.add_child(s)
	s.set_up()


func set_up() -> void:
	var p: Player = main.player
	if what == "shop" or what == "sell" or what == "hat_sell" or what == "makes_sell" or what == "better_sell" or what == "better_tool" or what == "find_shop":
		_at_the_merchant.call_deferred()  # he stands only once the start is over
		return
	p.inventory.wear(ItemStack.new(&"armor_t1", 1, 0, 60))
	p.inventory.add(&"ingot_silver", 2)
	Main.ready_kit(p)
	p.teleport(p.sim_position + Vector2(Config.TILE, 0))  # from the bench to the anvil (Altar2Start.set_up)
	main.camera.follow()
	match what:
		"vow", "vow_many", "vow_fight", "vow_broken", "vow_again", "vow_again_sure", "vow_kept", "vow_held", "vow_row":
			_call_with_a_vow()
		"vow_saint", "vow_tomb", "vow_told", "marks_fight":
			_call_the_saint()
		"marks", "marks_card":
			_marked_bag()
		"vow_names":
			main.vow.names.assign(Config.VOWS.keys())
			p.inventory.slots[p.inventory.selected] = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
			main.hud.set_open(true)
		"compare":
			open_on(&"armor_t2")
		"pin", "pinned":
			open_on(&"armor_t2")
			main.hud.pin_row(main.hud.crafting.selected)
			if what == "pin":
				main.close_crafting()
		"talents", "talents_over":  # the hound's two open, at the anvil with a silver weapon (over: the other one is cut into it already)
			var blade: ItemStack = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
			blade.rune = Talents.FANGS if what == "talents_over" else Talents.NONE
			p.inventory.slots[p.inventory.selected] = blade
			p.inventory.add(&"crystal_fire", 2)
			main.talents.felled[HereticSim.HOUND] = Config.TALENT_ELITES
			main.talents.felled[HereticSim.BLOATED] = Config.TALENT_ELITES
			open_on(StringName("talent_%d_%s" % [Talents.LEADER, blade.id]))
		"talents_hat":  # all six open, and the silver hat's first chosen: far down the list
			p.inventory.slots[p.inventory.selected] = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
			for part: StringName in [&"armor_t2", &"hat_t2"] as Array[StringName]:
				p.inventory.wear(ItemStack.new(part, 1, 0))
			p.inventory.add(&"crystal_fire", 2)
			for kind: StringName in Talents.KINDS:
				main.talents.felled[kind] = Config.TALENT_ELITES
			open_on(&"talent_%d_hat_t2" % Talents.SPITS)
		"hammer", "hammered":
			p.inventory.stack_at(p.inventory.selected).durability = 40
			open_on(&"repair_sword_t1")
		"wear":
			p.inventory.add(&"armor_t2", 1)
			main.hud.set_open(true)
		"light", "light_on":
			p.inventory.wear(ItemStack.new(&"armor_t2", 1, 0))
			p.inventory.add(&"armor_rare", 1)
			main.hud.set_open(what == "light")
		"worn":
			p.inventory.stack_at(p.inventory.selected).durability = 58
			p.inventory.wear(ItemStack.new(&"armor_t2_ice", 1, 0, 100))
			main.hud.set_open(true)
		"hat", "hat_iron", "hat_silver", "hat_ice", "hat_earth", "hat_on", "hat_none":
			p.inventory.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t2", 1, 0, 100) if what == "hat_on" else null)
			for hat: StringName in (HATS.values() if what != "hat_none" else []) as Array[StringName]:
				p.inventory.add(hat, 1)
			main.hud.set_open(true)
		"find", "find_chest":
			var by_it: Array[Rect2i] = _chests_by_the_anvil()
			if by_it.is_empty():
				return
			_better_gear()
			_no_metal()
			var mixed: WorldData.Chest = main.world.data.chest_at(by_it[0].position)
			mixed.slots.fill(null)
			for s: ItemStack in [ItemStack.new(&"stone_a", 40, 0), ItemStack.new(&"planks", 30, 0), ItemStack.new(&"sword_t2", 1, 0), ItemStack.new(&"hide_fine", 20, 0),
					ItemStack.new(&"ore_silver", 3, 0),
					ItemStack.new(&"ingot_silver", 2, 0)] as Array[ItemStack]:
				Storage.put_in(mixed.slots, s, s.count)
			main.hud._pin(Crafting.recipe(&"armor_t2"))
			p.teleport(Arena.spawn_feet(Vector2i(by_it[0].get_center().x, by_it[0].end.y)))
			main.camera.follow()
			p.test_aim = Vector2(0, -16)
			if what == "find_chest":
				main.open_chest(by_it[0])
		"peek":
			var by: Array[Rect2i] = _chests_by_the_anvil()
			if by.is_empty():
				return
			var there: Rect2i = by[0]
			var kept: WorldData.Chest = main.current_world().data.chest_at(there.position)
			for id: StringName in [&"planks", &"stone_a", &"stone_a", &"hide_fine"] as Array[StringName]:
				Storage.put_in(kept.slots, ItemStack.new(id, 40, 0), 40)
			p.teleport(Arena.spawn_feet(Vector2i(there.get_center().x, there.end.y)))
			main.camera.follow()
			p.test_aim = Vector2(0, -16)
		"slots", "slots_empty", "slots_full", "slots_pad", "slots_named", "slots_named_full", "slots_two", "slots_pad_empty", "slots_named_empty", "slots_named_pad":
			_six_parts()
		"cost", "cost_worn":
			for worn_out: ItemStack in [p.inventory.stack_at(p.inventory.selected), p.inventory.armor] as Array[ItemStack]:
				worn_out.durability = worn_out.max_durability() / 2
				var by: Crafting.Ingredient = Crafting.recipe(StringName("repair_%s" % worn_out.id)).inputs[0]
				for slot: int in p.inventory.size():
					if p.inventory.stack_at(slot) != null and p.inventory.stack_at(slot).id == by.item:
						p.inventory.slots[slot] = null
				p.inventory.add(by.item, 1)
			main.hud.set_open(true)
		"makes", "makes_pad", "makes_many", "makes_named", "makes_log", "makes_log_own":
			_silver_for_a_hat()
			if what == "makes_named":
				InfoCard.test_label = "만드는 것"
			InfoCard.test_own = what == "makes_log_own"
			if what.begins_with("makes_log"):
				p.inventory.add(&"log", 2)
				p.inventory.add(&"hide_worn", 1)
			main.hud.set_open(true)
		"better", "better_pad":
			_better_gear()
			main.hud.set_open(true)
		"better_chest":
			var here: Array[Rect2i] = _chests_by_the_anvil()
			if here.is_empty():
				return
			_better_gear()
			var box: WorldData.Chest = main.world.data.chest_at(here[0].position)
			for item: StringName in [&"planks", &"sword_t2", &"bow_t2", &"armor_t2_fire", &"sword"] as Array[StringName]:
				Storage.put_in(box.slots, ItemStack.new(item, 1, 0), 1)
			p.teleport(_under(here[0]))
			main.camera.follow()
			main.open_chest(here[0])
		"makes_chest":
			var beside: Array[Rect2i] = _chests_by_the_anvil()
			if beside.is_empty():
				return
			_silver_for_a_hat()
			p.teleport(_under(beside[0]))
			main.camera.follow()
			main.open_chest(beside[0])
		"mend":
			var iron: StringName = Crafting.recipe(&"repair_sword_t1").inputs[0].item
			for slot: int in p.inventory.size():
				if p.inventory.stack_at(slot) != null and p.inventory.stack_at(slot).id == iron:
					p.inventory.slots[slot] = null
			p.inventory.stack_at(p.inventory.selected).durability = 40
			_chests_by_the_anvil(1, &"repair_sword_t1", true)
			open_on(&"repair_sword_t1")
		"stow", "stow_left", "beside", "refill", "refilled":
			var rects: Array[Rect2i] = _chests_by_the_anvil(2 if what == "beside" else 1)
			if rects.is_empty():
				return
			var rect: Rect2i = rects[0]
			if rects.size() > 1:
				var other: WorldData.Chest = main.current_world().data.chest_at(rects[1].position)
				other.slots.fill(null)
				other.slots[0] = ItemStack.new(&"planks", 1, 0)
			for slot: int in range(p.inventory.hotbar_size, p.inventory.size()):
				p.inventory.slots[slot] = null
			var slot_to: int = p.inventory.hotbar_size
			if what.begins_with("refill"):
				_used_up(main.current_world().data.chest_at(rect.position))
			for id: StringName in ([&"ingot_silver", &"hide_fine", &"planks"] if not what.begins_with("refill") else []) as Array[StringName]:
				p.inventory.slots[slot_to] = ItemStack.new(id, 7, 0)
				slot_to += 1
			p.teleport(Arena.spawn_feet(Vector2i(rect.get_center().x, rect.end.y)))
			main.camera.follow()
			main.open_chest(rect)
			if what == "stow_left" and main.chest_open():
				Storage.put_in(main.hud.chest.chest.slots, ItemStack.new(&"hide_fine", 1, 0), 1)
				main.chest_stay(p.inventory.hotbar_size)
		"many":
			for i: Crafting.Ingredient in Crafting.recipe(&"ingot_silver").inputs:
				p.inventory.add(i.item, i.count * (Config.CRAFT_MANY + 2))
			open_on(&"ingot_silver")
		"batch":
			for i: Crafting.Ingredient in Crafting.recipe(&"ingot_silver").inputs:
				for slot: int in p.inventory.size():
					if p.inventory.stack_at(slot) != null and p.inventory.stack_at(slot).id == i.item:
						p.inventory.slots[slot] = null
				p.inventory.add(i.item, i.count)
			var stores: Array[Rect2i] = _chests_by_the_anvil(1, &"ingot_silver", true)
			if stores.is_empty():
				return
			var ores: WorldData.Chest = main.current_world().data.chest_at(stores[0].position)
			for i: Crafting.Ingredient in Crafting.recipe(&"ingot_silver").inputs:
				Storage.put_in(ores.slots, ItemStack.new(i.item, i.count, maxi(i.grade, 0)), i.count)
			open_on(&"ingot_silver")
		"chest":
			_chests_by_the_anvil(1, &"armor_t2", true)
			open_on(&"armor_t2")
		"first":
			p.inventory.add(&"ingot_silver", 10)
			open_on(&"armor_t2")
		"first_third", "first_third_top":
			p.inventory.slots[p.inventory.selected] = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
			p.inventory.wear(ItemStack.new(&"armor_t2", 1, 0))
			p.inventory.add(&"ingot_third", 10)
			p.inventory.add(&"crystal_fire", 20)
			open_on(Vow.third(p.class_id()) if what == "first_third" else &"armor_t3")
		"hint", "door", "door_bottle":
			p.inventory.stack_at(p.inventory.selected).durability = 40
			p.inventory.armor.durability = 30
			if what == "hint":
				var anvil: Crafting.StationAt = Crafting.station_of_kind_near(main.current_world().data, p.sim_position, Crafting.ANVIL)
				if anvil != null:
					p.test_aim = Vector2(anvil.rect.get_center() * Config.TILE) - p.sim_position  # else the mouse's place on the screen says which bench
			if what == "door_bottle":
				var had: Inventory = Inventory.new()
				had.add(&"potion_healing", 3)
				main.hud.chest.loadout.went_down(had)
				for i: int in p.inventory.size():
					if p.inventory.slots[i] != null and Potions.is_potion(p.inventory.slots[i].id):
						p.inventory.slots[i] = null
			if what.begins_with("door"):
				var way: Rect2i = main.current_world().data.footprints(WorldData.PLACEABLE_ENTRANCE)[0]
				p.teleport(Arena.spawn_feet(Vector2i(way.get_center().x, way.end.y)))
				p.test_aim = Vector2(0, -Config.TILE)
				main.camera.follow()
		"low", "broke", "broke_spare":
			if what == "broke_spare":
				p.inventory.slots[p.inventory.slots.find(null, p.inventory.hotbar_size)] = p.inventory.stack_at(p.inventory.selected)
				p.inventory.slots[p.inventory.selected] = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
			_blade = p.inventory.stack_at(p.inventory.selected)
			_blade.durability = _blade.max_durability() / 4 + 1 if what == "low" else 1
			if what == "broke":
				_blade.id = Element.variant(_blade.id, Element.FIRE)


## He went down with three healing potions, five torches and two holy waters, and has one potion left; `chest` has of the first two.
func _used_up(chest: WorldData.Chest) -> void:
	var bag: Inventory = main.player.inventory
	for i: int in bag.size():
		if bag.slots[i] != null and Loadout.counts(bag.slots[i].id):
			bag.slots[i] = null
	var free: Array = range(bag.size()).filter(func(i: int) -> bool: return bag.is_empty_slot(i))
	var at: int = 0
	for row: Array in [[&"potion_healing", 3], [&"torch", 5], [&"holy_water", 2]] as Array[Array]:
		if at < free.size():
			var slot: int = free[at]
			var id: StringName = row[0]
			var n: int = row[1]
			bag.slots[slot] = ItemStack.new(id, n, ItemDB.normalize_grade(id, -1))
		at += 1
	main.hud.chest.loadout = Loadout.new()
	main.hud.chest.loadout.went_down(bag)
	for i: int in bag.size():
		if bag.slots[i] != null and Loadout.counts(bag.slots[i].id):
			if bag.slots[i].id == &"potion_healing":
				bag.slots[i].count = 1
			else:
				bag.slots[i] = null
	chest.slots[4] = ItemStack.new(&"potion_healing", 8, ItemDB.normalize_grade(&"potion_healing", -1))
	chest.slots[5] = ItemStack.new(&"torch", 20, 0)


## `n` chests with recipe `of`'s inputs in them (the armour's silver), where the placing rules take them, as near the anvil as they do and in reach
## of it and of each other; `stays`: clear of him, who is not moved before the first (the others are opened or looked at). None when there is no such place.
func _chests_by_the_anvil(n: int = 1, of: StringName = &"armor_t2", stays: bool = false) -> Array[Rect2i]:
	var d: WorldData = main.current_world().data
	var at: Crafting.StationAt = Crafting.station_of_kind_near(d, main.player.sim_position, Crafting.ANVIL)
	if at == null:
		return []
	var spots: Array[Vector2i] = []
	for y: int in range(at.rect.position.y - Config.CRAFT_CHEST_TILES, at.rect.end.y + Config.CRAFT_CHEST_TILES):
		for x: int in range(at.rect.position.x - Config.CRAFT_CHEST_TILES, at.rect.end.x + Config.CRAFT_CHEST_TILES):
			var c: Vector2i = Vector2i(x, y)
			var rect: Rect2i = _chest_rect(c)
			if stays and Rect2(rect.position * Config.TILE, rect.size * Config.TILE).intersects(Movement.feet_box(main.player.sim_position)):
				continue
			if _linked(d, at.rect, rect) and Movement.can_stand(d, _under(rect)) and not _placed(c).is_empty():  # not in a village's hedge (the river one's green is ragged)
				spots.append(c)
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - at.rect.position).length_squared() < (b - at.rect.position).length_squared())
	for first: Vector2i in spots:
		var a: Rect2i = _chest_rect(first)
		var both: Array[Vector2i] = [first]
		for c: Vector2i in spots if n > 1 else [] as Array[Vector2i]:
			var b: Rect2i = _chest_rect(c)
			if not b.intersects(a) and not b.has_point(Aim.feet_cell(_under(a))) and _linked(d, a, b):
				both.append(c)
				break
		if both.size() < n:
			continue
		var out: Array[Rect2i] = []
		for c: Vector2i in both:
			for e: EditLog.WorldEdit in _placed(c):
				main.current_world().apply_edit(e)
			var chest: WorldData.Chest = d.chest_at(c)
			if chest == null:
				break
			for i: Crafting.Ingredient in Crafting.recipe(of).inputs:
				Storage.put_in(chest.slots, ItemStack.new(i.item, i.count, maxi(i.grade, 0)), i.count)
			out.append(d.footprint_at(c))
		if out.size() == n:
			return out
		break
	print("EVENSONG_GEAR %s: no %d chests may stand by the anvil here" % [what, n])  # a village whose ground takes none where the anvil went
	return []


## The footprint of a chest put at `c`, the feet of who stands under its middle, and what putting it there changes (none: refused).
static func _chest_rect(c: Vector2i) -> Rect2i:
	return WorldItems.place_rect_from(WorldData.PLACEABLE_CHEST, c, Arena.spawn_feet(c + Vector2i(0, 1)))


static func _under(rect: Rect2i) -> Vector2:
	return Arena.spawn_feet(Vector2i(rect.get_center().x, rect.end.y))


func _placed(c: Vector2i) -> Array[EditLog.WorldEdit]:
	var hand: Inventory = Inventory.new()
	hand.add(&"storage_chest", 1)
	return WorldItems.place(main.current_world().data, Arena.spawn_feet(c + Vector2i(0, 1)), hand, 0, c).edits


## Whether crafting at footprint `a` reaches a chest at `b` (Crafting.chests_about, before it is there).
static func _linked(d: WorldData, a: Rect2i, b: Rect2i) -> bool:
	return Crafting._gap(b, a) <= Config.CRAFT_CHEST_TILES and not Crafting._walled_off(d, a, b) and not Crafting._walled_off(d, b, a)


func _at_the_merchant() -> void:
	var inv: Inventory = main.player.inventory
	var tile: Vector2i = Merchant.tile_of(main.world.data)
	main.player.teleport(Arena.spawn_feet(_before(tile)))
	main.camera.follow()
	var first: StringName = Combat.class_weapon(main.player.class_id())
	for i: int in inv.hotbar_size:
		if inv.stack_at(i) != null and inv.stack_at(i).id == first:
			inv.select(i)
	inv.add(ItemDB.MONEY, 40)
	var better: StringName = StringName(String(first) + "_t1")
	if what == "sell":
		inv.add(better, 1)
	elif what == "hat_sell":
		inv.wear(ItemStack.new(&"armor_t1", 1, 0, 60))
		inv.add(&"hat_t1", 1)
	elif what == "makes_sell":
		_silver_for_a_hat()
	elif what == "better_sell" or what == "better_tool":
		_better_gear()
		if what == "better_tool":
			var tool: int = inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"pickaxe")
			if tool < 0 or tool >= inv.hotbar_size:
				tool = inv.slots.find(null)
				inv.slots[tool] = ItemStack.new(&"pickaxe", 1, 0)
			inv.select(tool)
	elif what == "find_shop":
		_better_gear()
		_no_metal()
		for ore: StringName in [&"ore_iron", &"ore_copper"] as Array[StringName]:
			main.player.inventory.note_seen(ore)  # who has had the bars has melted it
		main.hud._pin(Crafting.recipe(&"armor_t1"))
	main.open_shop(tile)
	main.hud.shop.selected = maxi(Shop.offers().find_custom(func(o: Shop.Offer) -> bool: return o.item == better), 0)


## The tile before the merchant at `tile` where one can stand, the one under him first (a village has a stall there).
func _before(tile: Vector2i) -> Vector2i:
	var d: WorldData = main.world.data
	for down: int in range(1, Config.STATION_REACH_TILES + 1):
		for aside: int in [0, -1, 1]:
			var c: Vector2i = tile + Vector2i(aside, down)
			if Movement.can_stand(d, Arena.spawn_feet(c)) and Merchant.near(d, Arena.spawn_feet(c)) == tile:
				return c
	return tile + Vector2i(0, 1)


## The anvil's panel, on the row of recipe `id`.
func open_on(id: StringName) -> void:
	var r: Crafting.Recipe = Crafting.recipe(id)
	for i: Crafting.Ingredient in r.inputs:
		for item: StringName in i.items():
			main.player.inventory.seen[item] = true
	var at: Crafting.StationAt = Crafting.station_of_kind_near(main.current_world().data, main.player.sim_position, Crafting.ANVIL)
	if at == null:
		return
	main.open_crafting(at)
	main.hud.crafting.selected = maxi(main.hud.crafting.recipes.find(r), 0)
	main.hud.crafting.move_selection(0)  # and rolls the list to it


## The leader dead once, called back at the relic bench; for the fight, beside him.
func _call_with_a_vow() -> void:
	var p: Player = main.player
	main.world_progress().defeat_boss()
	if not main.ensure_combat(Config.MAP_DUNGEON):
		return
	var f: BossFight = main.arenas[Config.MAP_DUNGEON].boss
	f.sim.state = BossSim.State.DEAD
	p.inventory.add(ItemDB.MONEY, 200)
	var at: Crafting.StationAt = Crafting.station_of_kind_near(main.current_world().data, p.sim_position, Crafting.RELIC)
	if at == null:
		return
	main.open_crafting(at)
	main.hud.crafting.selected = maxi(main.hud.crafting.recipes.find(Crafting.recipe(&"few_wounds")), 0)
	main.hud.crafting.shared = what == "vow_many"  # the card as a session's player reads it
	main.hud.crafting.queue_redraw()
	if what in ["vow", "vow_many"]:
		return
	main.craft_row(main.hud.crafting.selected)
	if what == "vow_row":
		return
	main.close_crafting()
	if what == "vow_held":
		main.vow.names.assign([&"first_ambush", &"first_leader"])
		p.inventory.slots[p.inventory.selected] = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
		main.hud.set_open(true)
		return
	f.frozen = true  # he does what the picture says, not what he would
	p.inventory.slots[p.inventory.selected] = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
	main.travel(Config.MAP_DUNGEON)
	p.teleport(f.sim.home + Vector2(0, 40))
	main.camera.follow()


## The vow of iron alone held, silver on him and in his bag beside what it lets him have, some of it to stay in the bag (its ribbon): at an open chest with
## nothing in hand, so that no card says it; or (marks_card) the bag alone, on the silver armour's card.
func _marked_bag() -> void:
	var p: Player = main.player
	var inv: Inventory = p.inventory
	main.vow.take(&"remembers_iron", main._vow_world())
	inv.slots.fill(null)
	var things: Array[StringName] = [&"sword_t1", &"pickaxe_t2", &"potion_healing", &"torch", &"", &"hide_fine", &"sword_t2", &"hat_t1", &"ingot_silver", &"armor_t2", &"pickaxe_t1", &"planks", &"armor_rare"]
	for i: int in things.size():
		if not things[i].is_empty():
			inv.slots[i] = ItemStack.new(things[i], 1 if ItemStack.new(things[i], 1, 0).max_durability() > 0 else 6, 0)
	inv.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t2", 1, 0))
	inv.select(things.find(&""))
	if what == "marks_card":
		inv.select(0)
		main.hud.set_open(true)
		return
	var here: Array[Rect2i] = _chests_by_the_anvil()
	if here.is_empty():
		return
	p.teleport(_under(here[0]))
	main.camera.follow()
	main.open_chest(here[0])
	for item: StringName in [&"hide_fine", &"planks"] as Array[StringName]:
		main.hud.chest.toggle_stay(item)


## The saint dead once, at the relic bench in silver with the vow of iron alone; _told: taken, on the way to his room.
func _call_the_saint() -> void:
	var p: Player = main.player
	main.world_progress().defeat_boss2()
	if not main.ensure_combat(Config.MAP_DUNGEON2):
		return
	main.arenas[Config.MAP_DUNGEON2].boss.sim.state = BossSim.State.DEAD
	p.inventory.wear(ItemStack.new(&"armor_t2", 1, 0))
	if what == "marks_fight":  # where he sees them in it
		for i: int in 3:
			p.inventory.slots[i + 1] = ItemStack.new(BOTTLES[i], 3, 0)
	else:
		p.inventory.add(&"sword_t2", 1)
		p.inventory.add(&"pickaxe_t2", 1)
	p.inventory.add(ItemDB.MONEY, 200)
	var at: Crafting.StationAt = Crafting.station_of_kind_near(main.current_world().data, p.sim_position, Crafting.RELIC)
	if at == null:
		return
	main.open_crafting(at)
	var id: StringName = &"dry_flask" if what == "marks_fight" else &"unburied" if what == "vow_tomb" else &"remembers_iron"
	main.hud.crafting.selected = maxi(main.hud.crafting.recipes.find(Crafting.recipe(id)), 0)
	main.hud.crafting.queue_redraw()
	if what == "marks_fight":
		main.craft_row(main.hud.crafting.selected)
		main.close_crafting()
		main.arenas[Config.MAP_DUNGEON2].boss.frozen = true
		main.travel(Config.MAP_DUNGEON2)
		p.teleport(main.arenas[Config.MAP_DUNGEON2].boss.sim.home + Vector2(0, 40))
		main.camera.follow()
	if what == "vow_told":
		main.craft_row(main.hud.crafting.selected)
		main.close_crafting()
		main.travel(Config.MAP_DUNGEON2)


func _in_the_fight() -> void:
	var p: Player = main.player
	var f: BossFight = main.boss_fight()
	if f == null or not f.called:
		return
	if not f.sim.awake():
		f.wake([p] as Array[Player])
	f.sim.hp = f.sim.hp_max * 3 / 5
	f.record.add(p.get_instance_id(), FightRecord.Did.BLOWS, Vow.number(&"few_wounds", "blows", p.class_id()) + (1 if what == "vow_broken" or what.begins_with("vow_again") else 0))
	if what.begins_with("vow_again"):
		_by_his_door(f)
	if what == "vow_kept":
		f.hit(f.sim.hp, p.get_instance_id())
		main._log_boss(main.arenas[Config.MAP_DUNGEON])
		p.inventory.select(p.inventory.selected + 1)
		_back_in_hand.call_deferred(p)


## The vow on `f` broken, he dead, what he left picked up and the player by the door of his room.
func _by_his_door(f: BossFight) -> void:
	var p: Player = main.player
	main._watch_vow(f)
	f.hit(f.sim.hp, p.get_instance_id())
	main._log_boss(main.arenas[Config.MAP_DUNGEON])
	p.data.drops.clear()
	p.teleport(Arena.spawn_feet(Main.outside_door(f.room, p.data)))
	main.camera.follow()
	for i: int in Config.VOW_AGAIN_TICKS:
		main.vow.rest(f, main._vow_world())
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	if what == "vow_again_sure":
		main.pick_up()


## The weapon put away and drawn again: the HUD says its name.
func _back_in_hand(p: Player) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	p.inventory.select(p.inventory.selected - 1)


func _process(_delta: float) -> void:
	_since += 1
	if _since >= AFTER and Engine.get_process_frames() >= (mini(FIRST_AT, frames - BEFORE) if what.begins_with("first") else frames - BEFORE):
		set_process(false)
		_moment()


func _moment() -> void:
	if _blade != null:
		Gear.wear(_blade, 1)
	if what == "vow_names" or what == "vow_held":
		main.hud.hover_at(Vector2(main.hud.worn.named().get_center()))
	elif what == "vow_told":
		main.player.teleport(Arena.spawn_feet(Main.outside_door(main.boss_fight().room, main.current_world().data)))
		main.camera.follow()
	elif what == "marks_card":
		_hover(&"armor_t2")
	elif what == "marks_fight" or what.begins_with("vow_") and what not in ["vow_saint", "vow_tomb", "vow_row"]:
		_in_the_fight()
	elif what == "sell":  # now: the card leaves a slot when the offer picked changes
		_hover(StringName(String(Combat.class_weapon(main.player.class_id())) + "_t1"))
	elif what == "hat_sell":
		_hover(&"hat_t1")
	elif HATS.has(what):
		_hover(HATS[what])
	elif what == "hat" or what == "hat_on" or what == "hat_none":
		main.hud.hover_at(Vector2(main.hud.worn.slots()[0].position) + Vector2(5, 5))
	elif what == "wear":
		_hover(&"armor_t2")
	elif what == "light":
		_hover(&"armor_rare")
	elif what == "light_on":
		main.player.inventory.wear(ItemStack.new(&"armor_rare", 1, 0))
		main.player.vitals.stamina = 30
	elif what == "cost":
		_hover(main.player.inventory.stack_at(main.player.inventory.selected).id)
	elif what == "cost_worn":
		main.hud.hover_at(Vector2(Hud.armor_slot_origin(main.player.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5))
	elif what.begins_with("makes"):
		if what == "makes_pad":
			Pad.on = true
			main.hud.relabel()
		_hover(&"planks" if what == "makes_many" else &"log" if what.begins_with("makes_log") else &"ingot_silver")
		if what == "makes_pad":
			main.hud._pad_stand(Hud._target_at(main.hud.pad_targets(), main.hud.hover_point))
			main.hud.pad_enter()
		if what == "makes_chest" and main.chest_open():
			main.hud.hover_at(Vector2(main.hud.chest.slot_origin(0)) + Vector2(5, 5))
	elif what == "better_pad":
		Pad.on = true
		main.hud.relabel()
		_hover(&"sword_t2_fire")
		main.hud._pad_stand(Hud._target_at(main.hud.pad_targets(), main.hud.hover_point))
		main.hud.pad_enter()
	elif what in PADS and not main.hud.worn.slots().is_empty():
		Pad.on = true
		main.hud.relabel()
		main.hud._pad_stand(main.hud.worn.slots()[0 if what == "slots_pad" else -1])
		main.hud.pad_enter()
	var panel: CraftingPanel = main.hud.crafting
	if what in ["stow", "stow_left", "beside", "refilled"] and main.chest_open():
		main.chest_stow()
		if what == "stow_left":
			_hover(&"ingot_silver")
	if what == "batch":
		var shift: InputEventKey = InputEventKey.new()
		shift.keycode = KEY_SHIFT
		shift.physical_keycode = KEY_SHIFT
		shift.pressed = true
		Input.parse_input_event(shift)
	if what == "many" and panel.is_open():
		main.craft_many(panel.selected)
	if what.begins_with("first") and panel.is_open():
		main.craft_row(panel.selected)
	if what.begins_with("hammer") and panel.is_open():
		main.craft_row(panel.selected)
		while panel.hammer != null and panel.hammer.ticks < Config.HAMMER_FROM_TICKS:
			panel.hammer.step()
		if what == "hammered":
			main.craft_row(panel.selected)


## Silver for a hat and for nothing more, and planks: a card with both kinds on it (InfoCard.icons).
func _silver_for_a_hat() -> void:
	var inv: Inventory = main.player.inventory
	for slot: int in inv.size():
		if inv.stack_at(slot) != null and inv.stack_at(slot).id in [&"ingot_silver", &"planks"]:
			inv.slots[slot] = null
	inv.add(&"ingot_silver", Crafting.recipe(&"hat_t2").inputs[0].count)
	inv.add(&"planks", 1)


## No bar and no ore in the bag.
func _no_metal() -> void:
	var inv: Inventory = main.player.inventory
	for slot: int in inv.size():
		if inv.stack_at(slot) != null and (str(inv.stack_at(slot).id).begins_with("ingot_") or str(inv.stack_at(slot).id).begins_with("ore_")):
			inv.slots[slot] = null


## The first sword in hand and the first armour's iron on, better gear in the bag.
func _better_gear() -> void:
	var inv: Inventory = main.player.inventory
	for slot: int in inv.size():
		if inv.stack_at(slot) != null and inv.stack_at(slot).max_durability() > 0:
			inv.slots[slot] = null
	var first: int = inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"sword")
	if first < 0:
		inv.slots[0] = ItemStack.new(&"sword", 1, 0)
		first = 0
	inv.select(first)
	inv.wear(ItemStack.new(&"armor_t1", 1, 0, 60))
	for s: ItemStack in [ItemStack.new(&"sword_t1", 1, 0, 30), ItemStack.new(&"sword_t2_fire", 1, 0), ItemStack.new(&"bow_t2", 1, 0),
			ItemStack.new(&"armor_t2", 1, 0, 70), ItemStack.new(&"armor_t1", 1, 0)] as Array[ItemStack]:
		inv.slots[inv.slots.rfind(null)] = s


## The parts' slots before there are pieces for all: the hat and the top are the rules' own, an armour's stack stands for each of the other four.
func _six_parts() -> void:
	var inv: Inventory = main.player.inventory
	var panel: WornPanel = main.hud.worn
	var full: bool = what in ["slots_full", "slots_pad", "slots_named_full"]
	inv.wear(ItemStack.new(&"armor_t2_ice" if full else &"armor_t1", 1, 0, 60))
	inv.wear(ItemStack.new(&"hat_t2" if full else &"hat_t1", 1, 0, 90))
	if what in ["slots_empty", "slots_pad_empty", "slots_named_empty", "slots_named_pad"]:
		inv.armor = null
		inv.put_on(Gear.PART_HAT, null)
	for part: StringName in ([&"hat", &"armor"] if what == "slots_two" else WornPanel.PARTS) as Array[StringName]:
		panel.test_worn[part] = null
	panel.test_worn[&"armor"] = inv.armor
	panel.test_worn[&"hat"] = inv.piece(Gear.PART_HAT)
	panel.test_defence = {&"hat": Gear.defence_of(inv.piece(Gear.PART_HAT)), &"armor": Gear.defence_of(inv.armor)}
	for part: StringName in ([&"gloves", &"bottom", &"shoes", &"cloak"] if full else []) as Array[StringName]:
		panel.test_worn[part] = ItemStack.new(&"armor_rare", 1, 0)
	panel.look = WornPanel.Look.NAMED if what.begins_with("slots_named") or what == "slots_two" else WornPanel.Look.LINE
	main.hud.set_open(true)


func _exit_tree() -> void:
	InfoCard.test_label = ""
	InfoCard.test_own = false
	if what in PADS or what == "makes_pad" or what == "better_pad":
		Pad.on = false


## The mouse on the bag's slot of `item`.
func _hover(item: StringName) -> void:
	var inv: Inventory = main.player.inventory
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == item:
			main.hud.hover_at(Vector2(Hud.slot_origin(i, inv.hotbar_size, main.hud.view_size())) + Vector2(5, 5))
