extends SceneTree
## The light before a guest's hand (SessionClient._count_slip, docs/design/gear-late.md "가"), two machines with 80 ms between them: he dashes through a blow, the
## star stands before his hand (ready), a swing in the air leaves it (air), the one that meets the foe takes it (bite). For list.txt, two lines that start
## together: the host stands aside, puts the foe there and lets the blow pass through the guest. His words tell what each of the two holds.
## Pictures: OUT/guest_<ready | air | bite>.png.
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	if _main.net.is_host():
		await _host()
	else:
		await _guest()
	quit()


func _host() -> void:
	var m: NetMember = null
	for slot: int in _main.net.slots():
		if _main.net.members[slot] != _main.net.local:
			m = _main.net.members[slot]
	var a: Arena = _main.arena_here()
	a.heretics.clear()
	_main.player.teleport(m.player.sim_position + Vector2(-90, 0))
	var slot: int = Main.weapon_slot(m.player.inventory, m.player.class_id())
	m.player.inventory.slots[slot] = ItemStack.new(&"sword_t2", 1, 0)
	m.player.inventory.slots[slot].rune = Talents.FANGS
	m.inventory_dirty = true
	var h: HereticSim = null
	var dashes: int = 0
	var was: int = 0
	for i: int in 900:
		await physics_frame
		if not is_instance_valid(m.player):
			break  # he has left
		m.player.vitals.hp = Config.PLAYER_HP_MAX
		if m.player.vitals.dashing() and not m.player._near_missed:
			dashes += 1
			m.player.take_hit(1, true)
			a.near_miss(m.player)
			print("LIGHT host: it passed through him at %d" % _main.net.tick)
		if dashes > 0 and h == null and not m.player.vitals.dashing():
			h = a.spawn_heretic(m.player.sim_position + Vector2(20, 0), HereticSim.BLOATED)
			h.cooldown = 100000
		if h != null and h.by_talent and was > 0:
			print("LIGHT host: the blow bit at %d, with %d ticks left" % [_main.net.tick, was])
		was = m.player.talents.slipped if h == null or not h.by_talent else 0


func _guest() -> void:
	var p: Player = _main.player
	await _wait(60)
	p.test_aim = Vector2(-60, 0)
	await _press(&"dash", 2)
	var i: int = 0
	while p.talent_light.hand == 0 and i < 60:
		await physics_frame
		i += 1
	print("LIGHT guest: heard after %d ticks, %d left" % [i, p.talent_light.hand])
	await _wait(2)
	await _shot("ready", p)
	await _press(&"use_item", 3)
	while p.action_anim >= 0:
		await physics_frame
	await _shot("air", p)
	p.test_aim = Vector2(60, 0)
	await _press(&"use_item", 3)
	i = 0
	while p.talent_light.flying < 3 and i < 90:
		await physics_frame
		i += 1
	await _shot("bite", p)
	await _wait(60)
	print("LIGHT guest: %d blows took it, bad=%d" % [_main.talents.bitten, _main.net.bad_messages])


func _press(action: StringName, ticks: int) -> void:
	Input.action_press(action)
	await _wait(ticks)
	Input.action_release(action)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, p: Player) -> void:
	print("LIGHT guest %s: %d ticks left, flying %d" % [what, p.talent_light.hand, p.talent_light.flying])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/guest_%s.png" % [_out, what])
