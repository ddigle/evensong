extends "res://tests/base_test.gd"
## Moments that had no sound but the note's (or a wrong one): each is heard once, where it is, by whoever is on its map.

const PilgrimTest := preload("res://tests/test_pilgrim.gd")

var _sfx: Sfx
var _camera: Camera2D


func run() -> Array[String]:
	_check_food()
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	_sfx = main.get_node(^"Sfx") as Sfx
	_sfx.clock_ms = 1000000
	_camera = main.camera
	_check_pilgrim()
	main.camera.follow()
	main.camera.force_update_scroll()
	_check_prayers(main)
	_check_told(main)
	await _check_vow(main)
	return failures


## How often `ev` was heard since the last look; everything is forgotten.
func _heard(ev: StringName) -> int:
	var n: int = _sfx.played.get(ev, 0)
	_sfx.played.clear()
	_sfx._last.clear()
	_sfx.clock_ms += 10000
	return n


func _where(ev: StringName) -> Vector2:
	for v: Sfx.Voice in _sfx._voices:
		if v.ev == ev:
			return v.world.global_position
	return Vector2.INF


## What is cooked at the workbench boils; what is built there is sawn, and food bought or taken out of a chest is neither.
func _check_food() -> void:
	var before: Dictionary[StringName, int] = {&"meat": 2, &"log": 3}
	for row: Array in Config.FOOD_RECIPES:
		var id: StringName = row[1]
		var after: Dictionary[StringName, int] = {&"meat": 1, &"log": 3, id: 1}
		check_eq(Sfx.bag_event(before, after, Crafting.WORKBENCH), &"craft_food", "%s" % id)
		check_eq(Sfx.bag_event(before, after, Sfx.AT_CHEST), &"chest_move", "%s out of a chest" % id)
		check_eq(Sfx.bag_event(before, after, &""), &"pickup", "%s picked up" % id)
	check_eq(Sfx.bag_event(before, {&"meat": 2, &"log": 2, &"planks": 4}, Crafting.WORKBENCH), &"craft_wood", "planks with meat in the bag")


## The heretics' prayer whole: in the chapel at its priest, the procession's where it stood, on the surface only.
func _check_prayers(main: Main) -> void:
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	check(main.current_map == Config.MAP_SURFACE and a.procession != null, "on the surface")
	a.procession.place = main.player.sim_position + Vector2(40.0, 0.0)
	for e: StringName in [&"prays", &"stopped", &"done"] as Array[StringName]:
		a.procession._events.append(e)
		main._note_procession()
		check_eq(_heard(&"dark_prayer"), 1 if e == &"done" else 0, "a procession: %s" % e)
	main.travel(Config.MAP_DUNGEON)
	main.camera.follow()
	main.camera.force_update_scroll()
	a.procession.place = main.player.sim_position
	a.procession._events.append(&"done")
	main._note_procession()
	check_eq(_heard(&"dark_prayer"), 0, "below it is only said")
	var below: Arena = main.arenas[Config.MAP_DUNGEON]
	check(below.chapel != null, "the dungeon has its chapel")
	var priest: Vector2i = Aim.feet_cell(main.player.sim_position) + Vector2i(2, 0)
	for role: NetSession.Role in [NetSession.Role.OFFLINE, NetSession.Role.CLIENT, NetSession.Role.HOST] as Array[NetSession.Role]:
		main.net.role = role  # in a session the host's word (NetSession.told) comes to the same place, with its map
		for note: int in [NetProtocol.Note.CHAPEL_SEEN, NetProtocol.Note.CHAPEL_BROKEN, NetProtocol.Note.CHAPEL_DONE] as Array[int]:
			main._on_told(note, priest, 0, Config.MAP_DUNGEON)
			check_eq(_heard(&"dark_prayer"), 1 if note == NetProtocol.Note.CHAPEL_DONE else 0, "the chapel, role %d: %d" % [role, note])
		check_eq(_where(&"dark_prayer"), WayMap.middle_of(priest), "at the priest")
		main._on_told(NetProtocol.Note.CHAPEL_DONE, priest, 0, Config.MAP_DUNGEON2)
		check_eq(_heard(&"dark_prayer"), 0, "another map's chapel")
		for note: int in [NetProtocol.Note.CALL_STANDS, NetProtocol.Note.CALL_PAID] as Array[int]:
			main._on_told(note, Walls.NO_CELL, 0, Config.MAP_DUNGEON2)
			check_eq(_heard(&"boss_called"), 1 if note == NetProtocol.Note.CALL_STANDS else 0, "a boss called, whatever map one is on, role %d: %d" % [role, note])
	main.net.role = NetSession.Role.OFFLINE


## The tomb's stone at the tomb, the runner's horn from his side but never from too far, both on their own map only.
func _check_told(main: Main) -> void:
	var here: Vector2i = Aim.feet_cell(main.player.sim_position)
	main._on_told(NetProtocol.Note.TOMB_WARNED, here, 0, Config.MAP_DUNGEON)
	check_eq(_heard(&"tomb_open"), 0, "a warning opens nothing")
	main._on_told(NetProtocol.Note.TOMB_OPENED, here, 0, Config.MAP_DUNGEON2)
	check_eq(_heard(&"tomb_open"), 0, "another map's tomb")
	main._on_told(NetProtocol.Note.TOMB_OPENED, here, 0, Config.MAP_DUNGEON)
	check_eq(_heard(&"tomb_open"), 1, "the tomb opens")
	for far: int in [2, 12]:
		main._on_told(NetProtocol.Note.RUNNER_RUNS, here + Vector2i(far, 0), 0, Config.MAP_DUNGEON)
		check_eq(_heard(&"runner_call"), 1, "his horn %d tiles off" % far)
		var way: Vector2 = _where(&"runner_call") - main.player.sim_position
		check(way.x > 0.0 and absf(way.length() - minf(far * Config.TILE, Main.RUNNER_CALL_PX)) < Config.TILE, "from his side: %s" % way)
	main._on_told(NetProtocol.Note.RUNNER_RUNS, here + Vector2i(30, 0), 0, Config.MAP_DUNGEON)
	check_eq(_heard(&"runner_call"), 0, "not told of one so far off, nor heard")
	main._on_told(NetProtocol.Note.RUNNER_CAUGHT, here, 0, Config.MAP_DUNGEON)
	check_eq(_heard(&"runner_call"), 0, "he blows it once")


## The pilgrim's bell: as he comes to the altar and as he goes, not when he is first seen.
func _check_pilgrim() -> void:
	var helper: PilgrimTest = PilgrimTest.new()
	var ground: Node2D = add_node(Node2D.new()) as Node2D
	var p: Pilgrim
	var d: WorldData
	for kind: int in [Village.Kind.RIVER, Village.Kind.NEAR, Village.Kind.OAK]:
		for lamps: int in [PilgrimRoad.STRETCH, 20]:
			d = helper._world(1, 0, kind)
			helper._light(d, lamps)
			_camera.global_position = d.altar_center_px()
			_camera.force_update_scroll()
			p = Pilgrim.new()
			var rung: Array[int] = []
			for t: int in range(Pilgrim.SETS_OUT, Config.DAY_TICKS + Config.NIGHT_TICKS):
				p.step(ground, d, 3, t)
				if t == Pilgrim.SETS_OUT:
					check(p.view != null and p.view.walking, "village %d, %d lamps: he sets out" % [kind, lamps])
				if _sfx.played.has(&"pilgrim"):
					rung.append(t)
					_heard(&"pilgrim")
			check(rung.size() == 2 and rung[0] < Pilgrim.LEAVES and absi(rung[1] - Pilgrim.LEAVES) <= 1, "village %d, %d lamps: at the altar and as he leaves (%d): %s" % [
				kind, lamps, Pilgrim.LEAVES, rung])
			if kind != Village.Kind.OAK or lamps != 20:
				p.hide()
	p.hide()
	p.step(ground, d, 3, Pilgrim.LEAVES - 600)
	check_eq(_heard(&"pilgrim"), 0, "seen again standing there: nothing")
	p.hide()
	p.step(ground, d, 3, Pilgrim.LEAVES + 30)
	check(p.view.walking and _heard(&"pilgrim") == 0, "nor when first seen on his way")


func _check_vow(main: Main) -> void:
	main.vow.taken = &"few_wounds"
	main._vow_broken("reset", FightRecord.new())
	check_eq(_heard(&"vow_broken"), 1, "a vow broken")
	main._vow_won(FightRecord.new(), BossSim.LEADER)
	check(not _sfx.played.has(&"vow_kept") and not _sfx.played.has(&"vow_broken"), "no vow: nothing")
	main.vow.taken = &"few_wounds"
	main.vow.world = main.world_name
	var r: FightRecord = FightRecord.new()
	r.called = true
	main._vow_won(r, BossSim.LEADER)
	await _check_after(main, &"vow_kept", &"vow_broken")
	main.vow.taken = &"few_wounds"
	main.player.vitals.life = Vitals.Life.DOWN
	main._vow_won(r, BossSim.LEADER)
	await _check_after(main, &"vow_broken", &"vow_kept")


## A vow judged as its boss fell: `ev` once the boss's own sound is over, `other` never.
func _check_after(main: Main, ev: StringName, other: StringName) -> void:
	check(main.vow.taken.is_empty() and not _sfx.played.has(ev), "%s: judged, and the boss still to be heard" % ev)
	for i: int in 400:
		if not _sfx.played.has(ev):
			await await_frames()
	check(not _sfx.played.has(other) and _heard(ev) == 1, "and then %s" % ev)
