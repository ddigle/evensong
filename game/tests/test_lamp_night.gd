extends "res://tests/base_test.gd"
## The word for last night's lamps (world/lamp_night.gd, VillagerTalk.Visit.tells_of_night): which of the three it is, who says it, when and how often.

const E := LampNight.End


func run() -> Array[String]:
	_check_words()
	await _check_main()
	return failures


## One of them, once, on the day after alone, and after what he asks for; the other line of the two the next time.
func _check_words() -> void:
	var visit: VillagerTalk.Visit = VillagerTalk.Visit.new(1)
	var bag: Inventory = Inventory.new()
	var p: WorldProgress = WorldProgress.new()
	p.day = 6
	check_eq(visit.tells_of_night(p), "", "a night like any other: nothing")
	for end: LampNight.End in [E.RELIT, E.DARK, E.FELLED] as Array[LampNight.End]:
		var said: Array[String] = []
		for i: int in 2:
			p.day += 4
			visit.night_end = end
			visit.night_told_on = p.day
			check(not visit.talk(&"farmer", p, bag, DayClock.Phase.DAY).text in NamesKo.NIGHT_ENDED[end], "first what he asks for")
			said.append(visit.talk(&"farmer", p, bag, DayClock.Phase.DAY).text)
			check(said[i] in NamesKo.NIGHT_ENDED[end], "then this: %s" % said[i])
			check_eq(visit.tells_of_night(p), "", "once, whoever is asked")
		check(said[0] != said[1], "another line the second time")
		visit.night_end = end
		visit.night_told_on = p.day
		p.day += 1
		check_eq(visit.tells_of_night(p), "", "a day later nobody speaks of it")
	visit.night_his = false
	for i: int in 3:
		p.day += 1
		visit.night_end = E.RELIT
		visit.night_told_on = p.day
		check_eq(visit.tells_of_night(p), NamesKo.NIGHT_ENDED[E.RELIT][1], "a session, another lit them: he is not asked whether it was he")
	visit.night_felled = false
	for i: int in 3:
		p.day += 1
		visit.night_end = E.FELLED
		visit.night_told_on = p.day
		check_eq(visit.tells_of_night(p), NamesKo.NIGHT_ENDED[E.FELLED][1], "nor told that he struck him down who was not by")


## The whole game, played alone: a night with a lamp put out and what becomes of it, and the morning after.
func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.ensure_combat(Config.MAP_SURFACE)
	main.step_folk()
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	for row: Array in [["nothing", E.NONE], ["relit", E.RELIT], ["dark", E.DARK], ["felled", E.FELLED], ["felled, all lit", E.FELLED], ["nothing out", E.NONE], ["left", E.RELIT]]:
		var what: String = row[0]
		main.put_test_snuffer(6)
		main.day_clock.set_ticks(Config.DAY_TICKS + 3000)
		var him: HereticSim = a.snuffer.him
		if not check(him != null, "%s: setup" % what):
			break
		var c: Vector2i = a.snuffer.lamps[0]
		if what == "nothing":
			a.snuffer._over()
		_look(main)
		if what not in ["nothing", "nothing out"]:
			main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN_OUT))
			_look(main)
		if what in ["relit", "felled, all lit", "left"]:
			main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN))
			_look(main)
		if what.begins_with("felled") or what == "nothing out":
			him.state = HereticSim.State.DEAD
		if what == "left":
			a.snuffer._over()  # done with the last of them, he is one like any other
			_look(main)
		main.day_clock.set_ticks(DayClock.cycle() - 1)
		main.step_day()
		check_eq([main.visit.night_end, main.visit.night_told_on], [row[1], main.world_progress().day], "%s: how it ended" % what)
		check(PilgrimRoad.relit(main.world.data).is_empty(), "%s: the dawn lit what was dark" % what)
		a.heretics.erase(him)
	# In a session the host says how it ended; a guest's clock may have a moment of the night left.
	for row: Array in [[0, E.FELLED, true, 0], [Config.DAY_TICKS + 100, E.RELIT, false, 1]]:
		var at: int = row[0]
		main.day_clock.set_ticks(at)
		main.lamp_night.his = row[2]
		var n: int = row[1]
		main._on_told(NetProtocol.Note.LAMPS_NIGHT, Walls.NO_CELL, n, Config.MAP_SURFACE)
		check_eq([main.visit.night_end, main.visit.night_his, main.visit.night_told_on - main.world_progress().day, main.lamp_night.his], [row[1], row[2], row[3], false], "told of the night at %d" % at)
	main._on_told(NetProtocol.Note.LAMPS_NIGHT, Walls.NO_CELL, 77, Config.MAP_SURFACE)
	check_eq(main.visit.night_end, E.RELIT, "an end this build has not: passed over")
	main.visit.night_his = true
	var id: StringName = main.folk.views[0].id
	main.visit.night_end = E.RELIT
	main.visit.night_told_on = main.world_progress().day
	main.visit.today = main.world_progress().day
	main.day_clock.set_ticks(6000)
	main.step_folk()
	for served: bool in [false, true]:
		if served:
			main.world_progress().served.append(id)
		main.hello = VillagerHello.new()
		main.folk.views[0].bubble.hush()
		main.put_test_hello(id)
		main.step_folk()
		var said: String = " ".join(main.folk.views[0].bubble.lines)
		check(not said.is_empty() and (said in NamesKo.NIGHT_ENDED[E.RELIT]) == served, "%s: %s" % ["served, he calls out of the night" if served else "he wants something: his own hello", said])
	# what he does himself is remembered: a lamp post set up (a session's goes the same way), a tale's last favour
	check(main.visit.lamps_put.is_empty() and main.visit.ended.is_empty(), "nothing yet")
	main.player.inventory = Inventory.new()
	main.player.inventory.add(&"lantern", 1)
	var post: Vector2i = Vector2i(5, 5)
	main.net.role = NetSession.Role.HOST
	main._on_place_requested(0, post)
	main.net.role = NetSession.Role.OFFLINE
	check_eq(main.visit.lamps_put, [post] as Array[Vector2i], "where he set one up")
	main.world_progress().tales[&"smith"] = VillageTales.ENDS
	var r: VillagerTalk.Request = VillagerTalk.Request.new()
	r.item = &"log"
	r.count = 1
	main._thanked(&"smith", VillagerTalk.given(&"smith", r, main.world_progress()), "")
	check(main.visit.ended.has(&"smith"), "whose tale he ended")
	main.get_parent().remove_child(main)
	main.free()


func _look(main: Main) -> void:
	main._ticks_run = 0
	main.step_road()
