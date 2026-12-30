extends SceneTree
## Films the word over one's own head the first time a friend's skill comes down on him (FriendSkill): each ally of --test-ally uses his signature (R) and
## his choice skills (3) on the player, who stands still; the word is new each time. The lines are in list.txt.
## Pictures: OUT/<tag>_<class>_<skill>_<ticks since the word came>.png (--tag=<word>: where), and OUT/<tag>_<class>_<skill>_none.png where none came.

const SHOTS: PackedInt32Array = [6, 45, 120]
const WAIT: int = 150
const FAR: Vector2 = Vector2(-44, 0)

var _main: Main
var _tag: String = "day"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.get_slice("=", 1)
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).allies.is_empty() or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var me: Player = _main.player
	_main.first_dodge.knows = true
	for i: int in 30 if blind else 200:
		await physics_frame
	var stand: Vector2 = me.sim_position
	for friend: Player in _main.allies:
		var w: GameWorld = _main.current_world()
		if friend.get_parent() != w.entities:  # a room's test begins below, they were made above
			friend.reparent(w.entities)
		friend.set_world(w.data, stand + FAR)
		Main.ready_kit(friend)
		friend.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 20)
		friend.inventory.select(Main.weapon_slot(friend.inventory, friend.class_id()))
		_main._connect_skills(friend)  # as the player's own: an ally of --test-ally has nobody who lands them
		friend.action_impact.connect(func(item: StringName, _anim: int, _cell: Vector2i) -> void:
			if Skills.is_skill(item):
				_main.skill_impact(friend, item))
		await _use(friend, Skills.Slot.SIGNATURE, stand)
		for id: StringName in Skills.choices(friend.class_id()):
			friend.skills.choice = id
			if id != Skills.STAR_RAIN:  # it falls on foes alone, on no place
				await _use(friend, Skills.Slot.CHOICE, stand)
	print("FRIEND done")
	quit()


func _use(friend: Player, slot: int, stand: Vector2) -> void:
	var a: Arena = _main.arena_here()
	for i: int in 60:
		a.heretics.clear()
		await physics_frame
	_main.player.teleport(stand)
	friend.teleport(stand + FAR)
	friend.skills.resource = 100
	friend.skills.start_cooldown(slot, 0)
	_main.friend_skill = FriendSkill.new()
	var id: StringName = Skills.slot_skill(friend, slot)
	var name: String = "%s_%s_%s" % [_tag, friend.class_id(), id]
	var came: int = -1
	for t: int in WAIT + SHOTS[-1]:
		if t < 6:
			friend.tick_controls(Vector2i.ZERO, stand - Vector2(0, 8), true, false, false, 1.0 / 60.0, false, false, t < 3, slot)
		await physics_frame
		if came < 0 and _main.friend_skill.shown:
			came = t
			print("FRIEND %s: the word after %d ticks (%s)" % [name, t, _main.player.head_name.text])
		if came >= 0 and t - came in SHOTS:
			await _shot("%s_%d" % [name, t - came])
		if came < 0 and t > WAIT:
			break
	if came < 0:
		print("FRIEND %s: no word" % name)
		await _shot("%s_none" % name)


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
