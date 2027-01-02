extends SceneTree
## What the gear's windows and cards say to one who never saw the game: eleven moments of the first two days, each with the bag one has then. What is read
## off each picture (what can be done, what is short, what comes next) is held against the FILM lines, which say what the game would answer. For list.txt.
## Pictures: OUT/<name>.png.
##   with --test-grindstone: g1 the smith's new grindstone, a worn sword in hand (days later than the others).
##   paladin: p1 the first workbench. p2 the first iron at the anvil. p3 the first silver there. p4 a fire for one of two silver swords, the other element goes.
##            p5 a talent for one of them, the other talent goes. p6 his sword is broken, iron short. p7 a row another class makes.
##   archer:  a1 the rare armour's row, its essence short. a2 the fine hide's card in the bag. a3 a bow about to break, its card there.
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only what the cards say is told
var _main: Main
var _at: Dictionary[StringName, Vector2] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(30 if _blind else 260)
	if OS.get_cmdline_user_args().has("--test-grindstone"):
		_iron()
		await _wait(700)  # the note of it is over
		var stone: Vector2i = VillageTales.tiles(_main.world.data, &"smith")[0]
		for off: Vector2i in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, 0), Vector2i(-1, 0)] as Array[Vector2i]:  # where the smith stands no nearer
			if not Movement.is_blocked(_main.world.data, stone + off) and not "".join(_main.hud.prompt).contains(NamesKo.item(&"sword_t1")):
				_main.player.teleport(Arena.spawn_feet(stone + off))
				_main.player.aim_sector = Aim.sector(Vector2(-off))
				await _wait(40)
		print("FILM g1 prompt: %s" % _main.hud.prompt)
		await _shot("g1")
		quit()
		return
	for kind: StringName in [Crafting.WORKBENCH, Crafting.ANVIL, Crafting.CIRCLE] as Array[StringName]:
		if not _place(kind):
			print("FILM no ground for a %s here" % kind)
			quit()
			return
	await _wait(30 if _blind else 120)
	if _main.player.class_id() == "archer":
		await _archer()
	else:
		await _paladin()
	quit()


func _paladin() -> void:
	_bag({&"axe": 1})
	await _bench(Crafting.WORKBENCH, {&"log": 5, &"stone_a": 7}, &"", "p1")
	_bag({&"axe": 1, &"planks": 6, &"stone_a": 4, &"potion_healing": 1, &"money": 12})
	await _bench(Crafting.ANVIL, {&"ore_iron": 3}, &"", "p2")
	_iron()
	await _bench(Crafting.ANVIL, {&"ore_silver": 4}, &"", "p3")
	_silver()
	_main.player.inventory.slots[0] = ItemStack.new(&"sword_t2_ice", 1, 0, 96)
	_main.player.inventory.slots[6] = ItemStack.new(&"sword_t2", 1, 0, 120)
	await _bench(Crafting.CIRCLE, {&"crystal_fire": 2}, &"sword_t2_fire", "p4")
	_silver()
	for i: int in 2:
		var sword: ItemStack = ItemStack.new(&"sword_t2_fire" if i == 0 else &"sword_t2", 1, 0, 110)
		sword.rune = 1 - i
		_main.player.inventory.slots[6 * i] = sword
	for kind: StringName in Talents.KINDS.slice(0, 1):
		_main.talents.felled[kind] = Config.TALENT_ELITES
	await _bench(Crafting.ANVIL, {&"ingot_silver": 1, &"crystal_earth": 2}, &"talent_2_sword_t2", "p5")
	_main.talents.felled.clear()
	_iron()
	_main.player.inventory.slots[0] = ItemStack.new(&"sword_t1", 1, 0, 0)
	await _bench(Crafting.ANVIL, {&"planks": 1}, &"", "p6")
	_iron()
	await _bench(Crafting.WORKBENCH, {&"hide_worn": 2}, &"snare", "p7")


func _archer() -> void:
	_iron(&"bow_t1")
	_main.player.inventory.add(&"snare", 2)
	_main.player.inventory.note_seen(&"rare_essence")
	await _bench(Crafting.ANVIL, {&"hide_fine": 3, &"rare_essence": 1}, &"armor_rare", "a1")
	_iron(&"bow_t1")
	_main.player.inventory.add(&"hide_fine", 4)
	_main.player.inventory.add(&"meat", 2)
	await _in_bag(&"hide_fine", "a2")
	_iron(&"bow_t1")
	_main.player.inventory.slots[0].durability = 9
	await _in_bag(&"bow_t1", "a3")


## The gear of the first day's end, a little used.
func _iron(weapon: StringName = &"sword_t1") -> void:
	_bag({&"pickaxe_t1": 1, &"axe": 1, &"potion_healing": 2, &"torch": 3, &"planks": 2, &"money": 34})
	var inv: Inventory = _main.player.inventory
	inv.slots[inv.slots.find(null)] = inv.slots[0]
	inv.slots[0] = ItemStack.new(weapon, 1, 0, 70)
	inv.put_on(Gear.PART_TOP, ItemStack.new(&"armor_t1", 1, 0, 64))
	_known([weapon, &"armor_t1", &"hat_t1", &"ore_iron", &"ingot_iron", &"ore_copper", &"ingot_copper", &"log", &"stone_a"])


func _silver() -> void:
	_iron()
	var inv: Inventory = _main.player.inventory
	inv.slots[0] = null
	inv.put_on(Gear.PART_TOP, ItemStack.new(&"armor_t2", 1, 0, 90))
	_known([&"ore_silver", &"ingot_silver", &"sword_t2", &"armor_t2", &"crystal_fire", &"crystal_ice", &"crystal_earth"])


func _bag(has: Dictionary[StringName, int]) -> void:
	var inv: Inventory = _main.player.inventory
	inv.clear()
	for part: int in [Gear.PART_TOP, Gear.PART_HAT]:
		inv.put_on(part, null)
	inv.seen.clear()
	inv.select(0)
	for id: StringName in has:
		inv.add(id, has[id])
	_known(has.keys())


func _known(ids: Array) -> void:
	for id: StringName in ids:
		_main.player.inventory.note_seen(id)


## He looked at the window before (nothing in it is new to him), then got `brings`, and opens it: on the row the game opens it on, or on that of `row`.
func _bench(kind: StringName, brings: Dictionary[StringName, int], row: StringName, name: String) -> void:
	_main.player.teleport(_at[kind])
	await _wait(8)
	await _open(kind)
	_main.close_crafting()
	await _wait(4)
	for id: StringName in brings:
		_main.player.inventory.add(id, brings[id])
	await _wait(8)
	await _open(kind)
	var panel: CraftingPanel = _main.hud.crafting
	if not row.is_empty():
		var at: int = panel.recipes.find_custom(func(r: Crafting.Recipe) -> bool: return r.id == row)
		if at < 0:
			print("FILM %s: no row %s" % [name, row])
		panel.selected = maxi(at, 0)
		panel.move_selection(0)
		await _wait(4)
	var rows: PackedStringArray = []
	for i: int in panel.recipes.size():
		if panel.in_view(i):
			var why: String = Crafting.refusal(panel.recipes[i], _main.player.class_id(), _main.player.inventory, _main.world_progress(), _main.world.data, [])
			rows.append("%s%s%s" % [">" if i == panel.selected else "", NamesKo.recipe_label(panel.recipes[i]), "" if why.is_empty() else " (x)"])
	print("FILM %s rows: %s %s" % [name, ", ".join(rows), panel.more_words()])
	_say(name, panel.card(_main.player))
	await _shot(name)
	_main.close_crafting()
	await _wait(4)


func _in_bag(id: StringName, name: String) -> void:
	_main.hud.set_open(true)
	_main.player.ui_locked = true
	var inv: Inventory = _main.player.inventory
	for n: int in 12:
		for i: int in inv.size():
			if inv.stack_at(i) != null and inv.stack_at(i).id == id:
				_main.hud.hover_at(Vector2(Hud.slot_origin(i, inv.hotbar_size, _main.hud.view_size())) + Vector2(5, 5))
		await process_frame
	_say(name, _main.hud.card_now())
	await _shot(name)
	_main.hud.hover_at(Hud.NOWHERE)
	_main.hud.set_open(false)
	_main.player.ui_locked = false
	await _wait(4)


func _say(name: String, c: InfoCard.Content) -> void:
	var said: PackedStringArray = []
	for block: Array in c.blocks if c != null else []:
		said.append("  ".join(block.map(func(l: Array) -> String: return str(l[0]))))
	print("FILM %s card: [%s] %s" % [name, c.title if c != null else "none", " / ".join(said)])


func _open(kind: StringName) -> void:
	_main.open_crafting(Crafting.station_of_kind_near(_main.current_world().data, _main.player.sim_position, kind))
	await _wait(4)


## A station of that kind and where he stands before it, away from the altar and from the others.
func _place(kind: StringName) -> bool:
	var by: Vector2i = Aim.feet_cell(_main.player.sim_position)
	var hand: Inventory = Inventory.new()
	hand.add(&"magic_circle" if kind == Crafting.CIRCLE else kind, 1)
	for r: int in range(7, 34):
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var c: Vector2i = by + Vector2i(x, y)
				var stand: Vector2 = Arena.spawn_feet(c + Vector2i(0, 1))
				if maxi(absi(x), absi(y)) != r or not Movement.can_stand(_main.world.data, stand) or _at.values().any(func(v: Vector2) -> bool: return v.distance_to(stand) < 90.0):
					continue
				var puts: Array[EditLog.WorldEdit] = WorldItems.place(_main.world.data, stand, hand, 0, c).edits
				if puts.is_empty():
					continue
				for e: EditLog.WorldEdit in puts:
					_main.world.apply_edit(e)
				_at[kind] = stand
				return true
	return false


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(name: String) -> void:
	if _blind:
		return
	for i: int in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
