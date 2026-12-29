extends SceneTree
## Films two at one chest, on both screens: each puts the bag's materials beside their like with one key (Main.chest_stow). For list.txt, two lines
## that start together:
##   script|film.gd|--host=24658 --net-start=1 --class=paladin --test-no-spawns --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24658 --class=miner --weather=clear --bot=wait:99999
## The host sets down two chests and fills the bags; silver is to stay in both. Pictures, OUT/<host | client>_stow_<what>.png: "open" both windows
## open, the ribbon on the silver; "host" the host has pressed; "client" the client has; "both" both in one moment with room for one's stones: one
## screen says stones and planks went in, the other planks alone and that some stayed; "none" the same with stones alone in the bags: the second
## is told that the chest is full. After each the two chests should look the same on both screens.
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _kept: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	await _wait(120)
	if _who == "host" and not _set_out():
		print("FILM %s: no ground for two chests here" % _who)
		quit()
		return
	var chests: Array[Rect2i] = []
	while chests.size() < 2 or _main.player.inventory.count_of(&"stone_a") != 40:
		await physics_frame
		chests = _main.current_world().data.footprints(WorldData.PLACEABLE_CHEST)
	await _wait(60)
	_main.open_chest(_first(chests))
	for i: int in _main.player.inventory.size():
		var s: ItemStack = _main.player.inventory.stack_at(i)
		if s != null and s.id == &"ingot_silver" and not _main.hud.chest.stays.has(s.id):
			_main.chest_stay(i)
			_main.hud.hover_at(Vector2(Hud.slot_origin(i, _main.player.inventory.hotbar_size, _main.hud.view_size())) + Vector2(5, 5))
	await _shot_at(240, "open")
	await _at(300)
	if _who == "host":
		_main.chest_stow()
	await _shot_at(360, "host")
	await _at(420)
	if _who == "client":
		_main.chest_stow()
	await _shot_at(480, "client")
	await _at(540)
	if _who == "host":
		_room_for_one(_first(chests), true)
	await _at(660)
	_main.chest_stow()
	await _shot_at(760, "both")
	await _at(900)  # the other window's clock may be behind: its picture first
	if _who == "host":
		_room_for_one(_first(chests), false)
	await _at(1040)
	_main.chest_stow()
	await _shot_at(1120, "none")
	print("FILM %s done" % _who)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	await _wait(120)
	quit()


## The host's ground: the two chests a tile apart, both players under the first.
func _set_out() -> bool:
	var d: WorldData = _main.current_world().data
	var by: Vector2i = Aim.feet_cell(_main.player.sim_position)
	for r: int in range(2, 9):
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var c: Vector2i = by + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != r or _down(c).is_empty() or _down(c + Vector2i(Config.CHEST_FOOTPRINT.x + 1, 0)).is_empty():
					continue
				var left: Vector2 = Arena.spawn_feet(c + Vector2i(-1, 1))
				var right: Vector2 = Arena.spawn_feet(c + Vector2i(1, 1))
				if not Movement.can_stand(d, left) or not Movement.can_stand(d, right):
					continue
				for at: Vector2i in [c, c + Vector2i(Config.CHEST_FOOTPRINT.x + 1, 0)] as Array[Vector2i]:
					for e: EditLog.WorldEdit in _down(at):
						_main.net.host.apply_world_edit(e)
				var first: Vector2i = _first(d.footprints(WorldData.PLACEABLE_CHEST)).position
				_main.net.host.apply_world_edit(EditLog.WorldEdit.chest_slot(first, 0, ItemStack.new(&"stone_a", 5, 0)))
				_main.net.host.apply_world_edit(EditLog.WorldEdit.chest_slot(first, 1, ItemStack.new(&"ingot_silver", 5, 0)))
				_main.net.host.apply_world_edit(EditLog.WorldEdit.chest_slot(first + Vector2i(Config.CHEST_FOOTPRINT.x + 1, 0), 0, ItemStack.new(&"planks", 3, 0)))
				for slot: int in _main.net.slots():
					var m: NetMember = _main.net.members[slot]
					m.player.teleport(left if m == _main.net.local else right)
					_bag(m)
				return true
	return false


func _down(c: Vector2i) -> Array[EditLog.WorldEdit]:
	var hand: Inventory = Inventory.new()
	hand.add(&"storage_chest", 1)
	return WorldItems.place(_main.current_world().data, Arena.spawn_feet(c + Vector2i(0, 1)), hand, 0, c).edits


## The chest further left.
static func _first(chests: Array[Rect2i]) -> Rect2i:
	return chests[0] if chests[0].position.x < chests[1].position.x else chests[1]


func _bag(m: NetMember, planks: bool = true) -> void:
	var inv: Inventory = m.player.inventory
	for i: int in range(inv.hotbar_size, inv.size()):
		inv.slots[i] = null
	inv.slots[inv.hotbar_size] = ItemStack.new(&"stone_a", 40, 0)
	if planks:
		inv.slots[inv.hotbar_size + 1] = ItemStack.new(&"planks", 12, 0)
	inv.slots[inv.hotbar_size + 2] = ItemStack.new(&"ingot_silver", 7, 0)
	m.inventory_dirty = true


## The first chest full but for 40 stones, both bags as at the start (without `planks`: none in them).
func _room_for_one(chest: Rect2i, planks: bool) -> void:
	for i: int in Config.CHEST_SLOTS:
		_main.net.host.apply_world_edit(EditLog.WorldEdit.chest_slot(chest.position, i, ItemStack.new(&"stone_a", 59 if i == 0 else 99, 0)))
	for slot: int in _main.net.slots():
		_bag(_main.net.members[slot], planks)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


var _from: int = -1


## Till `ticks` after the first call here: the two windows opened their chests within a few ticks of each other.
func _at(ticks: int) -> void:
	if _from < 0:
		_from = Engine.get_physics_frames()
	while Engine.get_physics_frames() - _from < ticks:
		await physics_frame


func _shot_at(ticks: int, what: String) -> void:
	await _at(ticks)
	var d: WorldData = _main.current_world().data
	var held: PackedStringArray = []
	for r: Rect2i in d.footprints(WorldData.PLACEABLE_CHEST):
		held.append("[%s]" % d.chest_at(r.position).describe())
	print("FILM %s_stow_%s: bag %s, chests %s, says %s %s" % [_who, what, _main.player.inventory.describe(), " ".join(held), _main.hud._note_texts, _main.hud.refused_now()])
	if not _blind:
		await RenderingServer.frame_post_draw
		_kept["%s_stow_%s" % [_who, what]] = root.get_texture().get_image()
