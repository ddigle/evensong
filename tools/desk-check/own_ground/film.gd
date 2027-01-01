extends SceneTree
## A guest's skills that stay on the ground (key R and both of key 3), on his own screen, his host so many ms away: each is there as his hand comes down and is the
## host's from its word on; then once more with a blow at the host just before his hand comes down there: he sees it begin, and go out as he hears of the blow.
## For the lists, two lines that start together, a guest's class a list.
## Pictures: OUT/<class>_<skill>_<lands | cut>.png, a sheet of CUTs, four in a row: AT ticks after his hand came down (his own; the game goes on meanwhile, so a tick
## or two more). The lines "FILM <class>_<skill>_...": the ticks of the pictures, when it was first and last seen, when the host's word of it was there, whether it had
## one name from first to last.
const CUT: Vector2i = Vector2i(760, 560)
const COLUMNS: int = 4
const AT: Array[int] = [1, 5, 9, 13, 18, 26, 36, 60]
const NOON: int = 6000
const AIM: Vector2 = Vector2(58, 30)  # down the picture to the right
const BEFORE: int = 2  # so many ticks before his hand comes down there the blow falls
var _main: Main
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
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


## The guest has all he needs at once again; three foes stand in his way; every second skill of his is cut.
func _host() -> void:
	_main.day_clock.set_ticks(NOON)
	_main.net.host._phase_sent = -1
	var m: NetMember
	for slot: int in _main.net.slots():
		if _main.net.members[slot] != _main.net.local:
			m = _main.net.members[slot]
	var feet: Vector2 = _main.world.data.altar_center_px() + Vector2(0, 88)
	_main.player.teleport(feet + Vector2(-40, 0))
	m.player.teleport(feet)
	m.player.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 40)
	m.inventory_dirty = true
	var a: Arena = _main.net.host.arenas[m.map_id]
	var used: int = 0
	var on: bool = false
	while _main.net.slots().size() > 1:
		var p: Player = m.player
		p.skills.resource = 100
		p.vitals.hp = 90
		if p.action_anim < 0:
			p.skills.cooldowns.fill(0)
		while a.heretics.size() < 3:
			a.spawn_heretic(feet)
		for i: int in a.heretics.size():
			var h: HereticSim = a.heretics[i]
			h.hp = h.max_hp()
			h.pos = (feet + AIM.normalized() * (34.0 + 22.0 * i)).round()
			h.state = HereticSim.State.CHASE
			h.state_ticks = 0
			a.casts.note(p.get_instance_id(), h)
		var now_: bool = p.action_skill_slot in [Skills.Slot.CHOICE, Skills.Slot.SIGNATURE] and p.action_anim >= 0
		used += int(now_ and not on)
		on = now_
		if on and used % 2 == 0 and p.action_tick == Skills.impact_tick(p.action_skill) - BEFORE:
			p.take_hit(1)
		await physics_frame


func _guest() -> void:
	var me: Player = _main.player
	var ids: Array[StringName] = Skills.choices(me.class_id()).duplicate()
	if Skills.kit_skill(me.class_id(), Skills.Slot.SIGNATURE) != Skills.GUARDIAN_OATH:  # that one stays on him, not on the ground
		ids.push_front(Skills.kit_skill(me.class_id(), Skills.Slot.SIGNATURE))
	me.test_aim = AIM
	await _wait(60)
	for id: StringName in ids:
		var slot: int = Skills.Slot.CHOICE if Skills.is_choice(id) else Skills.Slot.SIGNATURE
		for k: int in 300:
			if slot != Skills.Slot.CHOICE or me.skills.choice == id:
				break
			if k % 60 == 0:
				_main.ask_choice(Skills.num_i(id, "number"))
			await physics_frame
		for tail: String in ["lands", "cut"]:
			await _skill(me, id, slot, tail)
	print("FILM done, bad=%d, %d s of play" % [_main.net.bad_messages, Engine.get_physics_frames() / Config.NET_TICK_RATE])


func _skill(me: Player, id: StringName, slot: int, tail: String) -> void:
	var nc: NetCombat = _main.net.client.combat
	for k: int in 500:
		if me.action_anim < 0 and me.skills.cooldown(slot) == 0 and _names(nc).is_empty():
			break
		await physics_frame
	await _wait(40)
	var key: StringName = &"skill_3" if slot == Skills.Slot.CHOICE else &"skill_signature"
	Input.action_press(key)
	await _wait(3)
	Input.action_release(key)
	while me.action_skill == id and me.action_tick < Skills.impact_tick(id):
		await physics_frame
	var sheet: Image = Image.create_empty(CUT.x * COLUMNS, CUT.y * ceili(AT.size() / float(COLUMNS)), false, Image.FORMAT_RGB8)
	var from: float = Interpolation.RemoteClock.now_ticks()
	var names: Dictionary[int, bool] = {}
	var seen: Array[int] = [-1, -1, -1]  # first, last, told
	var when: Array[int] = []
	while when.size() < AT.size():
		var age: int = floori(Interpolation.RemoteClock.now_ticks() - from)
		for n: int in _names(nc):
			names[n] = true
			seen[1] = age
			seen[0] = age if seen[0] < 0 else seen[0]
		seen[2] = age if seen[2] < 0 and _told(nc) else seen[2]
		if age >= AT[when.size()]:
			if not _blind:
				await RenderingServer.frame_post_draw
				var mid: Vector2i = Vector2i(root.get_camera_3d().unproject_position(View3D.live.ground.at(me.sim_position + AIM * 0.5)) * Vector2(root.get_texture().get_size()) / root.get_visible_rect().size)
				var pic: Image = root.get_texture().get_image()
				pic.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(pic, Rect2i((mid - CUT / 2).clamp(Vector2i.ZERO, pic.get_size() - CUT), CUT), Vector2i(when.size() % COLUMNS, when.size() / COLUMNS) * CUT)
			when.append(age)
		await physics_frame
	print("FILM %s_%s_%s: pictures %s, seen %d to %d, told %d, %d name%s, %s" % [me.class_id(), id, tail, when, seen[0], seen[1], seen[2], names.size(),
		"" if names.size() == 1 else "s", "as it should" if (seen[2] >= 0) == (tail == "lands") and seen[0] in [0, 1] and names.size() == 1 else "BAD"])
	if not _blind:
		sheet.save_png("%s/%s_%s_%s.png" % [OS.get_environment("OUT"), me.class_id(), id, tail])


func _names(nc: NetCombat) -> Array[int]:
	var out: Array[int] = []
	for s: Arena.Strike in nc.arena.strikes:
		out.append(s.id)
	for z: Arena.Zone in nc.arena.zones:
		out.append(z.id)
	for c: ChoiceCasts.Cast in nc.arena.casts.list:
		out.append(c.id)
	return out


func _told(nc: NetCombat) -> bool:
	for all: Dictionary in [nc.strikes, nc.zones, nc.casts_on] as Array[Dictionary]:
		for o: NetCombat.OwnTrack in all.values():
			if o.told:
				return true
	return false


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
