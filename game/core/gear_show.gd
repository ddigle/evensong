class_name GearShow
extends Node
## --test-gear=<one of SHOWS> (offline, screenshots): the gear's own pictures, from --altar2's anvil in iron gear (Main.ready_kit). Each show is set up
## at the start; what lasts a moment waits for the last frames before the picture (`_moment`).
##   compare  the anvil's panel on the silver armour, its card beside the iron one worn
##   low      the sword in hand is about to break
##   broke    the sword in hand, fire on it, breaks
##   pin      the silver armour kept, the panel closed: what it is short of
##   pinned   the same with the panel open: its header and its row
##   hammer   the sword just mended, its metal at its brightest (Hammer)
##   hammered the second press, in time
##   wear     the bag open on a silver armour, its card (Shift+click puts it on)
##   worn     the bag open, the worn gear beside it: a sword half gone, a silver armour of ice
##   hint     beside the anvil with a sword and an armour worn down: the prompt counts them
##   door     before the dungeon's entrance with the same two: its prompt counts them too
##   chest    the silver armour's row with most of its silver in a chest beside the anvil
##   stow     that chest open after the put-down key: the bag's silver went in beside its like, the hide and planks stayed
##   peek     that chest aimed at, shut: what it holds most of stands beside the prompt
##   beside   the same with a second chest near, planks in it: the bag's planks went there
##   mend     a worn sword's repair, its iron in a chest beside the anvil and none in the bag: the chest's mark on the row
##   many     the silver ingot's row after a Shift+click: five made at once
##   batch    the silver ingot's row with Shift held: how many times, and what all of them take, some of it out of a chest
##   first    the first silver gear made at the anvil, its sparks (made at frame FIRST_AT at the latest: a later --frames is later in their flight)
##   shop     the merchant's goods in the first gear: the iron marked better, the iron sword's card
##   sell     an iron sword in the bag about to be sold, the first one in hand
##   slots    six parts in the panel beside the bag (WornPanel.Look), of which the rules know the top alone: a hat and a top; _empty none, _full all
##            (borrowed icons), _pad the controller on the hat; _named the other look, _two that look with places for a hat and
##            a top alone; _pad_empty, _named_empty, _named_pad none worn, the controller on the cloak's empty slot

const SHOWS: PackedStringArray = ["compare", "low", "broke", "pin", "pinned", "hammer", "hammered", "wear", "worn", "hint", "door", "first", "chest", "many", "batch", "stow", "beside", "mend", "peek", "shop", "sell",
	"slots", "slots_empty", "slots_full", "slots_pad", "slots_named", "slots_named_full", "slots_two", "slots_pad_empty", "slots_named_empty", "slots_named_pad"]
## Those with the controller on a part's slot: the hat's, or the last one's (the cloak's, empty).
const PADS: PackedStringArray = ["slots_pad", "slots_pad_empty", "slots_named_pad"]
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


static func start(p_main: Main, p_what: String, p_frames: int) -> void:
	var s: GearShow = GearShow.new()
	s.name = &"GearShow"
	s.main = p_main
	s.what = p_what
	s.frames = p_frames
	p_main.add_child(s)
	s.set_up()


func set_up() -> void:
	var p: Player = main.player
	if what == "shop" or what == "sell":
		_at_the_merchant.call_deferred()  # he stands only once the start is over
		return
	p.inventory.wear(ItemStack.new(&"armor_t1", 1, 0, 60))
	p.inventory.add(&"ingot_silver", 2)
	Main.ready_kit(p)
	p.teleport(p.sim_position + Vector2(Config.TILE, 0))  # from the bench to the anvil (Altar2Start.set_up)
	main.camera.follow()
	match what:
		"compare":
			open_on(&"armor_t2")
		"pin", "pinned":
			open_on(&"armor_t2")
			main.hud.pin_row(main.hud.crafting.selected)
			if what == "pin":
				main.close_crafting()
		"hammer", "hammered":
			p.inventory.stack_at(p.inventory.selected).durability = 40
			open_on(&"repair_sword_t1")
		"wear":
			p.inventory.add(&"armor_t2", 1)
			main.hud.set_open(true)
		"worn":
			p.inventory.stack_at(p.inventory.selected).durability = 58
			p.inventory.wear(ItemStack.new(&"armor_t2_ice", 1, 0, 100))
			main.hud.set_open(true)
		"peek":
			var there: Rect2i = _chest_by_the_anvil()
			if not there.has_area():
				return
			var kept: WorldData.Chest = main.current_world().data.chest_at(there.position)
			for id: StringName in [&"planks", &"stone_a", &"stone_a", &"hide_fine"] as Array[StringName]:
				Storage.put_in(kept.slots, ItemStack.new(id, 40, 0), 40)
			p.teleport(Arena.spawn_feet(Vector2i(there.get_center().x, there.end.y)))
			main.camera.follow()
			p.test_aim = Vector2(0, -16)
		"slots", "slots_empty", "slots_full", "slots_pad", "slots_named", "slots_named_full", "slots_two", "slots_pad_empty", "slots_named_empty", "slots_named_pad":
			_six_parts()
		"mend":
			var iron: StringName = Crafting.recipe(&"repair_sword_t1").inputs[0].item
			for slot: int in p.inventory.size():
				if p.inventory.stack_at(slot) != null and p.inventory.stack_at(slot).id == iron:
					p.inventory.slots[slot] = null
			p.inventory.stack_at(p.inventory.selected).durability = 40
			_chest_by_the_anvil(&"repair_sword_t1")
			open_on(&"repair_sword_t1")
		"stow", "beside":
			var rect: Rect2i = _chest_by_the_anvil()
			if not rect.has_area():
				return
			if what == "beside":
				var other: WorldData.Chest = main.current_world().data.chest_at(_chest_by_the_anvil().position)
				if other != null:
					other.slots.fill(null)
					other.slots[0] = ItemStack.new(&"planks", 1, 0)
			for slot: int in range(p.inventory.hotbar_size, p.inventory.size()):
				p.inventory.slots[slot] = null
			var slot_to: int = p.inventory.hotbar_size
			for id: StringName in [&"ingot_silver", &"hide_fine", &"planks"] as Array[StringName]:
				p.inventory.slots[slot_to] = ItemStack.new(id, 7, 0)
				slot_to += 1
			p.teleport(Arena.spawn_feet(Vector2i(rect.get_center().x, rect.end.y)))
			main.camera.follow()
			main.open_chest(rect)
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
			var ores: WorldData.Chest = main.current_world().data.chest_at(_chest_by_the_anvil(&"ingot_silver").position)
			for i: Crafting.Ingredient in Crafting.recipe(&"ingot_silver").inputs:
				Storage.put_in(ores.slots, ItemStack.new(i.item, i.count, maxi(i.grade, 0)), i.count)
			open_on(&"ingot_silver")
		"chest":
			_chest_by_the_anvil()
			open_on(&"armor_t2")
		"first":
			p.inventory.add(&"ingot_silver", 10)
			open_on(&"armor_t2")
		"hint", "door":
			p.inventory.stack_at(p.inventory.selected).durability = 40
			p.inventory.armor.durability = 30
			if what == "hint":
				var anvil: Crafting.StationAt = Crafting.station_of_kind_near(main.current_world().data, p.sim_position, Crafting.ANVIL)
				if anvil != null:
					p.test_aim = Vector2(anvil.rect.get_center() * Config.TILE) - p.sim_position  # else the mouse's place on the screen says which bench
			if what == "door":
				var way: Rect2i = main.current_world().data.footprints(WorldData.PLACEABLE_ENTRANCE)[0]
				p.teleport(Arena.spawn_feet(Vector2i(way.get_center().x, way.end.y)))
				p.test_aim = Vector2(0, -Config.TILE)
				main.camera.follow()
		"low", "broke":
			_blade = p.inventory.stack_at(p.inventory.selected)
			_blade.durability = _blade.max_durability() / 4 + 1 if what == "low" else 1
			if what == "broke":
				_blade.id = Element.variant(_blade.id, Element.FIRE)


## A chest with recipe `of`'s inputs in it (the armour's silver), where the placing rules take one: as near the anvil as they do.
func _chest_by_the_anvil(of: StringName = &"armor_t2") -> Rect2i:
	var d: WorldData = main.current_world().data
	var at: Crafting.StationAt = Crafting.station_of_kind_near(d, main.player.sim_position, Crafting.ANVIL)
	if at == null:
		return Rect2i()
	var spots: Array[Vector2i] = []
	for y: int in range(at.rect.position.y - Config.CRAFT_CHEST_TILES, at.rect.end.y + Config.CRAFT_CHEST_TILES):
		for x: int in range(at.rect.position.x - Config.CRAFT_CHEST_TILES, at.rect.end.x + Config.CRAFT_CHEST_TILES):
			spots.append(Vector2i(x, y))
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - at.rect.position).length_squared() < (b - at.rect.position).length_squared())
	for c: Vector2i in spots:
		var hand: Inventory = Inventory.new()
		hand.add(&"storage_chest", 1)
		var feet: Vector2 = Arena.spawn_feet(c + Vector2i(0, 1))
		var rect: Rect2i = WorldItems.place_rect_from(WorldData.PLACEABLE_CHEST, c, feet)
		if not Movement.can_stand(d, Arena.spawn_feet(Vector2i(rect.get_center().x, rect.end.y))):
			continue  # the scenes stand him under its middle: not in a village's hedge (the river one's green is ragged)
		var edits: Array[EditLog.WorldEdit] = WorldItems.place(d, feet, hand, 0, c).edits
		if edits.is_empty():
			continue
		for e: EditLog.WorldEdit in edits:
			main.current_world().apply_edit(e)
		var chest: WorldData.Chest = d.chest_at(c)
		if chest == null:
			continue
		for i: Crafting.Ingredient in Crafting.recipe(of).inputs:
			Storage.put_in(chest.slots, ItemStack.new(i.item, i.count, maxi(i.grade, 0)), i.count)
		if Crafting.chests_near(d, at).has(chest):
			return d.footprint_at(c)
	print("EVENSONG_GEAR %s: no chest may stand by the anvil here" % what)  # a village whose ground takes none where the anvil went (the river one, before its green)
	return Rect2i()


func _at_the_merchant() -> void:
	var inv: Inventory = main.player.inventory
	var tile: Vector2i = Merchant.tile_of(main.world.data)
	main.player.teleport(Arena.spawn_feet(tile + Vector2i(0, 1)))
	main.camera.follow()
	var first: StringName = Combat.class_weapon(main.player.class_id())
	for i: int in inv.hotbar_size:
		if inv.stack_at(i) != null and inv.stack_at(i).id == first:
			inv.select(i)
	inv.add(ItemDB.MONEY, 40)
	var better: StringName = StringName(String(first) + "_t1")
	if what == "sell":
		inv.add(better, 1)
	main.open_shop(tile)
	main.hud.shop.selected = maxi(Shop.offers().find_custom(func(o: Shop.Offer) -> bool: return o.item == better), 0)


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
	main.hud.crafting.queue_redraw()


func _process(_delta: float) -> void:
	_since += 1
	if _since >= AFTER and Engine.get_process_frames() >= (mini(FIRST_AT, frames - BEFORE) if what == "first" else frames - BEFORE):
		set_process(false)
		_moment()


func _moment() -> void:
	if _blade != null:
		Gear.wear(_blade, 1)
	if what == "sell":  # now: the card leaves a slot when the offer picked changes
		_hover(StringName(String(Combat.class_weapon(main.player.class_id())) + "_t1"))
	elif what == "wear":
		_hover(&"armor_t2")
	elif what in PADS and not main.hud.worn.slots().is_empty():
		Pad.on = true
		main.hud.relabel()
		main.hud._pad_stand(main.hud.worn.slots()[0 if what == "slots_pad" else -1])
		main.hud.pad_enter()
	var panel: CraftingPanel = main.hud.crafting
	if (what == "stow" or what == "beside") and main.chest_open():
		main.chest_stow()
	if what == "batch":
		var shift: InputEventKey = InputEventKey.new()
		shift.keycode = KEY_SHIFT
		shift.physical_keycode = KEY_SHIFT
		shift.pressed = true
		Input.parse_input_event(shift)
	if what == "many" and panel.is_open():
		main.craft_many(panel.selected)
	if what == "first" and panel.is_open():
		main.craft_row(panel.selected)
	if what.begins_with("hammer") and panel.is_open():
		main.craft_row(panel.selected)
		while panel.hammer != null and panel.hammer.ticks < Config.HAMMER_FROM_TICKS:
			panel.hammer.step()
		if what == "hammered":
			main.craft_row(panel.selected)


## The parts' slots before there are any: the defence is what the design splits today's armour into, so the sum and the blows are the rules' own.
func _six_parts() -> void:
	var inv: Inventory = main.player.inventory
	var panel: WornPanel = main.hud.worn
	var full: bool = what in ["slots_full", "slots_pad", "slots_named_full"]
	inv.wear(ItemStack.new(&"armor_t2_ice" if full else &"armor_t1", 1, 0, 60))
	if what in ["slots_empty", "slots_pad_empty", "slots_named_empty", "slots_named_pad"]:
		inv.armor = null
	for part: StringName in ([&"hat", &"armor"] if what == "slots_two" else WornPanel.PARTS) as Array[StringName]:
		panel.test_worn[part] = null
	panel.test_worn[&"armor"] = inv.armor
	if inv.armor != null:
		panel.test_worn[&"hat"] = ItemStack.new(&"armor_t2" if full else &"armor_t1", 1, 0, 90)
		panel.test_defence = {&"hat": 2 if full else 1, &"armor": 3}
	for part: StringName in ([&"gloves", &"bottom", &"shoes", &"cloak"] if full else []) as Array[StringName]:
		panel.test_worn[part] = ItemStack.new(&"armor_rare", 1, 0)
	panel.look = WornPanel.Look.NAMED if what.begins_with("slots_named") or what == "slots_two" else WornPanel.Look.LINE
	main.hud.set_open(true)


func _exit_tree() -> void:
	if what in PADS:
		Pad.on = false


## The mouse on the bag's slot of `item`.
func _hover(item: StringName) -> void:
	var inv: Inventory = main.player.inventory
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == item:
			main.hud.hover_at(Vector2(Hud.slot_origin(i, inv.hotbar_size, main.hud.view_size())) + Vector2(5, 5))
