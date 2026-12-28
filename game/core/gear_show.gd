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

const SHOWS: PackedStringArray = ["compare", "low", "broke", "pin", "pinned", "hammer", "hammered"]
## IMPL: frames before the picture (--frames) the moment comes.
const BEFORE: int = 6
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
		"low", "broke":
			_blade = p.inventory.stack_at(p.inventory.selected)
			_blade.durability = _blade.max_durability() / 4 + 1 if what == "low" else 1
			if what == "broke":
				_blade.id = Element.variant(_blade.id, Element.FIRE)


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
	if _since >= AFTER and Engine.get_process_frames() >= frames - BEFORE:
		set_process(false)
		_moment()


func _moment() -> void:
	if _blade != null:
		Gear.wear(_blade, 1)
	var panel: CraftingPanel = main.hud.crafting
	if what.begins_with("hammer") and panel.is_open():
		main.craft_row(panel.selected)
		while panel.hammer != null and panel.hammer.ticks < Config.HAMMER_FROM_TICKS:
			panel.hammer.step()
		if what == "hammered":
			main.craft_row(panel.selected)
