extends SceneTree
## Films a set of gear changed whole at the chest: the window with a silver set on and nothing of the kind in the chest, with a worn iron set put away
## (the line that says so), after the key, the line for the plain vow, and the refusal while a foe is after somebody. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Then three coats in the chest: what is next is said before each press (docs/design/gear-late.md "차례로 갈아입기").
## And silver coats that differ in the talent cut into them alone: the line tells them by it.
## Pictures: OUT/suit_<none | before | after | plain | foes | turn_1 | turn_2 | turn_3 | cut_1 | cut_2 | cut_3 | cut_4>.png
var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	_main.hud.set_process_input(false)  # the desktop's own mouse is not his: it opened another slot's card
	_main.hud.chest.set_process_input(false)
	await _wait(60)
	var at: Vector2i = _set_out()
	if at == Vector2i.MAX:
		print("FILM no ground for a chest here")
		quit()
		return
	await _wait(60)  # the picture is dark at first where he is put
	var inv: Inventory = _main.player.inventory
	inv.clear()
	inv.slots[0] = ItemStack.new(&"sword_t2", 1, 0)
	inv.slots[1] = ItemStack.new(&"pickaxe_t1", 1, 0)
	inv.slots[8] = ItemStack.new(&"sword_t1_fire", 1, 0)
	inv.slots[8].durability = 25
	inv.slots[9] = ItemStack.new(&"armor_t1", 1, 0)
	inv.slots[10] = ItemStack.new(&"hat_t1", 1, 0)
	inv.slots[11] = ItemStack.new(&"stone_a", 40, 0)
	inv.put_on(Gear.PART_TOP, ItemStack.new(&"armor_t2", 1, 0))
	inv.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t2", 1, 0))
	inv.changed.emit()
	_main.open_chest(_main.world.data.footprint_at(at))
	_main.hud.hover_point = Hud.NOWHERE  # the bag looks where the mouse is as it opens
	await _wait(20)
	_main.chest_store(11)
	_main.hud._note_until.fill(1)
	await _shot("none")
	for slot: int in [8, 9, 10]:
		_main.chest_store(slot)
	_main.hud._note_until.fill(1)
	await _shot("before")
	_main.chest_suit()
	await _shot("after")
	_main.chest_suit()
	_main.hud._note_until.fill(1)
	_main.hud.chest.plain_wanted = true  # as after the saint fell
	await _shot("plain")
	_main.hud.chest.plain_wanted = false
	_main.player.meal.foes = true
	_main.player.meal._looks_in = 1000
	_main.chest_suit()
	await _shot("foes")
	_main.player.meal.foes = false
	inv.slots[8] = ItemStack.new(&"armor_rare", 1, 0)
	_main.chest_store(8)
	for i: int in 3:
		_main.hud._note_until.fill(1)
		await _shot("turn_%d" % (i + 1))
		_main.chest_suit()
	for rune: int in [Talents.WIDE, Talents.SCATTERED] as Array[int]:
		inv.slots[8] = ItemStack.new(&"armor_t2", 1, 0)
		inv.slots[8].rune = rune
		_main.chest_store(8)
	for i: int in 4:
		_main.hud._note_until.fill(1)
		await _shot("cut_%d" % (i + 1))
		_main.chest_suit()
	quit()


## The chest on the first ground round the player that takes it, and the player under it.
func _set_out() -> Vector2i:
	var by: Vector2i = Aim.feet_cell(_main.player.sim_position)
	for r: int in range(2, 12):
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var c: Vector2i = by + Vector2i(x, y)
				var stand: Vector2 = Arena.spawn_feet(c + Vector2i(0, 1))
				if maxi(absi(x), absi(y)) != r or not Movement.can_stand(_main.world.data, stand):
					continue
				var hand: Inventory = Inventory.new()
				hand.add(&"storage_chest", 1)
				var put: WorldItems.Outcome = WorldItems.place(_main.world.data, stand, hand, 0, c)
				if not put.ok():
					continue
				for e: EditLog.WorldEdit in put.edits:
					_main.world.apply_edit(e)
				_main.player.teleport(stand)
				return c
	return Vector2i.MAX


func _shot(name: String) -> void:
	await _wait(20)
	var panel: ChestPanel = _main.hud.chest
	print("FILM suit_%s: says=%s open=%s line=[%s | %s | %s] plain=%s rect=%s notes=%s refused=%s weapon=%s worn=%s" % [name, panel.suit_says(), panel.is_open(), panel.suit_told(), panel.suit_wear(),
		panel.suit_pieces().values(), panel.suit_plain(), panel.panel_rect(), " / ".join(_main.hud._note_texts), _main.hud.refused_now(),
		_main.player.inventory.slots[0], Gear.describe_worn(_main.player.inventory)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/suit_%s.png" % [_out, name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
