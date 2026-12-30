extends SceneTree
## Films the bar over the skill slots with the line from the signature's cost to its slot (Hud.skill_cost_way): empty, a point short of the cost, at it,
## full; then with the gamepad's names, with R and the third slot on keys whose names stand over the bar (the third, locked, shows none), and with the
## third slot opened. A line of list.txt for each class. Pictures: OUT/<class>_{0,1,2,3}.png, <class>_pad.png, <class>_key.png, <class>_open.png, <class>_flash.png
## (R just come ready), thief_husk.png (his husk's frame round the bar).
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	await _wait(400)
	var p: Player = _main.player
	var id: String = p.class_id()
	var cost: int = Skills.signature_cost(id)
	var cap: int = Skills.resource_cap(id)
	var at: int = 0
	while p.inventory.stack_at(at) != null:
		at += 1
	var i: int = 0
	for has: int in [0, cost - 1, cost, cap if cap > 0 else 9]:
		await _give(p, at, has)
		await _shot("%s_%d" % [id, i])
		i += 1
	await _give(p, at, cost - 1)
	await _give(p, at, cost, 8)
	await _shot("%s_flash" % id)
	if id == Thief.ID:
		p.skills.husk = 200
		await _give(p, at, cost, 8)
		await _shot("%s_husk" % id)
		p.skills.husk = 0
	Pad.on = true
	await _give(p, at, cost)
	await _shot("%s_pad" % id)
	Pad.on = false
	_bind(Skills.Slot.SIGNATURE, KEY_SPACE)
	_bind(Skills.Slot.CHOICE, KEY_ENTER)
	await _give(p, at, cost - 1)
	await _shot("%s_key" % id)
	p.skills.choice = Skills.choices(id)[0]
	await _give(p, at, cost - 1)
	await _shot("%s_open" % id)
	quit()


func _bind(slot: int, key: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_erase_events(Hud.SKILL_ACTIONS[slot])
	InputMap.action_add_event(Hud.SKILL_ACTIONS[slot], event)


## The meter grows and fades by its own rules: set again before each frame is drawn, the last one's too.
func _give(p: Player, at: int, has: int, frames: int = 90) -> void:
	if Skills.resource_cap(p.class_id()) == 0:
		p.inventory.slots[at] = ItemStack.new(Config.HERBALIST_MATERIAL_ITEM, has, 0) if has > 0 else null
		p.inventory.changed.emit()
	for i: int in frames:
		await process_frame
		p.skills.resource = has if Skills.resource_cap(p.class_id()) > 0 else 0


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
	print("FILM %s resource %d ready %s" % [name, Skills.resource_of(_main.player), Skills.can_spend_signature(_main.player)])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
