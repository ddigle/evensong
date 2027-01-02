extends "res://tests/base_test.gd"
## What flies in a fight is in the picture (View3D, Stuck3D) of a session's host and guest as it is alone, on each map: the same arrow at the same place. The view of the
## fight is another one on each of the three (Main.combat_view_here); by the one of who plays alone none of a session's arrows was drawn on the saint's map, with an error a frame.
## One process: main.tscn alone, then made a guest and a host with nothing on the wire (as tests/test_session_notes.gd).

const ASIDE: Vector2 = Vector2(6.0, -9.0)
const HOWS: PackedStringArray = ["alone", "a guest", "the host", "a guest whose host is gone"]


func run() -> Array[String]:
	var was: Vector2i = tree.root.size
	tree.root.size = Config.WINDOW_SIZE
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--look=ma", "--test-no-spawns", "--test-no-creatures", "--third-dungeon"]))
	add_node(main)
	await await_frames(2)
	main.player.local_input = false
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	for map: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3] as Array[int]:
		if map != main.current_map:
			main.travel(map)
			await await_frames(3)
		if check(main.current_map == map and Stuck3D.draws(), "setup: on map %d, what flies is the picture's" % map):
			_check_shot(main, view, map)
	main.travel(Config.MAP_SURFACE)
	await await_frames(2)
	main.get_parent().remove_child(main)
	main.free()
	Combat.look_from(null)
	MapCam.asked = false
	Village.new_kind = Village.Kind.NONE
	tree.root.size = was
	return failures


func _check_shot(main: Main, view: View3D, map: int) -> void:
	var p: Player = main.player
	var role: NetSession.Role = main.net.role
	var alone: Array = []
	var his: CombatView = main.combat_views[map]
	var boss: BossFight = main.arenas[map].boss
	for how: int in HOWS.size():
		if how == 1:
			main.net.role = NetSession.Role.CLIENT
			main.combat_views.erase(map)  # a session's Main has none
			main.net.client = SessionClient.new(main.net)
			main.worlds[map].data.boss_site = boss.site() if boss != null else null  # as the snapshot says
			main.net.client._combat_on(map, main.worlds[map])
		elif how == 2:
			main.net.client.drop_combat()
			main.net.client = null
			main.net.role = NetSession.Role.HOST
			main.net.options = CliOptions.current()
			main.net.host = SessionHost.new(main.net)
			main.net.host.arenas[map] = main.arenas[map]
			main.net.host.views[map] = his
		elif how == 3:  # he plays on alone, and what was his half of the session is still there (NetSession.continue_offline)
			main.net.client = SessionClient.new(main.net)
			main.net.client._combat_on(map, main.worlds[map])
			main.net.client.drop_combat()
			main.net.host = null
			main.net.options = null
			main.net.role = NetSession.Role.OFFLINE
			main.combat_views[map] = his
		var what: String = "map %d, %s" % [map, HOWS[how]]
		var a: Arena = main.arena_here()
		var fight: CombatView = main.combat_view_here()
		if not check(a != null and fight != null and fight.arena == a, what + ": the view of the fight there"):
			continue
		check_eq(a.boss != null, map != Config.MAP_SURFACE, what + ": setup: the boss of the place")
		var s: Arena.Shot = Arena.Shot.new()
		s.id = 900 + how
		s.item = &"bow"
		s.origin = p.sim_position
		s.pos = p.sim_position + Vector2(10.0, 0.0)
		s.left = 60
		s.owner_id = p.get_instance_id()
		a.shots.append(s)
		fight.sync([p] as Array[Player])
		var node: Node2D = fight.shots.get(s.id, null)
		if check(node != null, what + ": setup: it has the arrow"):
			node.set_meta(&"from", ASIDE)  # as it leaves a tall one's bow
			view._process(1.0 / 60.0)
			var seen: Array = []
			var high: float = 0.0
			for one: Stuck3D.Arrow in view.stuck.flying:
				if one.at.distance_to(s.pos) < 40.0:
					seen.append([one.at.round(), roundi(one.high), int(one.picture)])
					high = one.high
			check_eq(seen.size(), 1, what + ": the arrow is in the picture")
			if how == 0:
				alone = seen
				check(high > Config.SHOT_DRAW_LIFT_PX, "setup: " + what + ": and comes from his bow")
			else:
				check_eq(seen, alone, what + ": where it is alone")
		a.shots.erase(s)
		fight.sync([p] as Array[Player])
	main.worlds[map].data.boss_site = null
	main.combat_views[map] = his
	main.net.client = null
	main.net.host = null
	main.net.options = null
	main.net.role = role
	view._process(1.0 / 60.0)
