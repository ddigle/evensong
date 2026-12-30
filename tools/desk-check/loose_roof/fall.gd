extends SceneTree
## Films the loose roof coming down (LooseRoof): the player and a foe stand under it as a blow shakes it, his own ("own") and a friend's ("friend", with
## --test-ally); what is seen of the warning, the landing and the rubble. With --test-boss a leader's pillar comes down instead ("pillar"), at the same shares of
## its warning, to lay beside it. The lines are in list.txt. Nobody walks out of it: pictures of what one sees, not of a fight.
## Pictures: OUT/<new | old>_<own | friend | pillar>_<before | w1 | w2 | w3 | land | dust | rubble>.png

## At which share of the warning.
const WARNED: Array[float] = [0.1, 0.4, 0.8]
const BESIDE: Vector2 = Vector2(20, 6)

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
var _main: Main
var _map: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.first_dodge.knows = true
	await _wait(120)
	var a: Arena = _main.arena_here()
	a.spawn_timer = -1000000  # nobody comes
	a.hauler = null
	a.mark = null
	a.heretics.clear()
	_map = "new" if DungeonSet.of(a.data.size) == DungeonSet.WIDE else "old"
	if _main.boss_fight() != null and _main.boss_fight().room.holds(_main.player.sim_position):
		await _pillar(_main.boss_fight())
	elif a.roof != null:
		var site: Vector2i = a.roof.places[0]
		if _main.allies.is_empty():
			await _own(a, site)
		else:
			await _friend(a, site)
	print("FALL %s done" % _map)
	quit()


func _own(a: Arena, site: Vector2i) -> void:
	_stand(a, site)
	await _shot("own_before", 60)
	a.shake(LooseRoof.middle(site), 20.0, _main.player.get_instance_id())
	await _fall(a, site, "own")


## The friend's rocks come down on the place, by his own key, and the roof after them.
func _friend(a: Arena, site: Vector2i) -> void:
	var friend: Player = _main.allies[0]
	var w: GameWorld = _main.current_world()
	if friend.get_parent() != w.entities:
		friend.reparent(w.entities)
	friend.set_world(w.data, _near(a, site, BESIDE * -2.4))
	Main.ready_kit(friend)
	friend.inventory.select(Main.weapon_slot(friend.inventory, friend.class_id()))
	_main._connect_skills(friend)
	friend.action_impact.connect(func(item: StringName, _anim: int, _cell: Vector2i) -> void:
		if Skills.is_skill(item):
			_main.skill_impact(friend, item))
	friend.skills.resource = 100
	_stand(a, site)
	await _wait(60)
	for t: int in 200:
		if t < 6:
			friend.tick_controls(Vector2i.ZERO, LooseRoof.middle(site), true, false, false, 1.0 / 60.0, false, false, t < 3, Skills.Slot.SIGNATURE)
		await _wait(1)
		if a.strikes.size() == 1 and a.strikes[0].age == a.strikes[0].delay / 2:
			await _shot("friend_before", 0)
		if a.roof.age(site) >= 0:
			break
	print("FALL shaken by the friend: %s" % (a.roof.age(site) >= 0))
	await _fall(a, site, "friend")


func _fall(a: Arena, site: Vector2i, who: String) -> void:
	for i: int in WARNED.size():
		while a.roof.age(site) >= 0 and a.roof.age(site) < int(WARNED[i] * Config.ROOF_WARN_TICKS):
			await _wait(1)
		await _shot("%s_w%d" % [who, i + 1], 0)
	while a.roof.left(site) > 0:
		await _wait(1)
	await _shot("%s_land" % who, 2)
	await _shot("%s_dust" % who, 12)
	await _shot("%s_rubble" % who, 90)
	print("FALL %s: hp of the foe %s" % [who, a.heretics.map(func(h: HereticSim) -> int: return h.hp)])


func _pillar(f: BossFight) -> void:
	var p: BossFight.Pillar = f.pillars[0]
	_main.player.teleport(p.centre() + BESIDE)
	print("FALL on ground one walks: he %s" % Movement.can_stand(f.data, _main.player.sim_position))
	await _shot("pillar_before", 60)
	var all: int = roundi(Config.BOSS_PILLARS["telegraph_ticks"])
	p.falling = all
	for i: int in WARNED.size():
		while p.falling > all - int(WARNED[i] * all) and not p.fallen:
			await _wait(1)
		await _shot("pillar_w%d" % (i + 1), 0)
	while not p.fallen:
		await _wait(1)
	await _shot("pillar_land", 2)
	await _shot("pillar_dust", 12)
	await _shot("pillar_rubble", 90)


## He beside its middle, a foe on the other side of it, who does nothing.
func _stand(a: Arena, site: Vector2i) -> void:
	_main.player.teleport(_near(a, site, BESIDE))
	var h: HereticSim = a.spawn_heretic(_near(a, site, BESIDE * -0.8))
	a.stun_heretic(h, 100000)
	print("FALL on ground one walks: he %s, the foe %s" % [Movement.can_stand(a.data, _main.player.sim_position), Movement.can_stand(a.data, h.pos)])


## `off` from its middle, or as far off where there is ground.
func _near(a: Arena, site: Vector2i, off: Vector2) -> Vector2:
	for k: int in 16:
		var to: Vector2 = LooseRoof.middle(site) + off.rotated(TAU / 16.0 * ((k + 1) / 2) * (1 if k % 2 == 0 else -1))
		if Movement.can_stand(a.data, to) and Combat.ground_clear(a.data, LooseRoof.middle(site), to):
			return to
	return LooseRoof.middle(site)


func _wait(ticks: int) -> void:
	for t: int in ticks:
		if t % 30 == 0:
			_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(name: String, after: int) -> void:
	await _wait(after)
	print("FALL %s_%s" % [_map, name])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _map, name])
