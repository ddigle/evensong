extends "res://tests/base_test.gd"
## The evening's pot (EveningPot): when it is hung, the crystal once a day (its mark over a save: tests/test_save_main.gd), a soup for each who comes up to it once an evening; and in the game
## alone: its picture, the two notes and the last line of the innkeeper's table. In a session: tests/test_net_day.gd (_check_pot).

const NewWorldsTest := preload("res://tests/test_new_worlds.gd")


func run() -> Array[String]:
	for kind: int in [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER] as Array[int]:
		_check_places(kind)
	_check_hung()
	_check_fed()
	await _check_main()
	return failures


func _world(tier: int, kind: int = Village.Kind.OAK) -> WorldData:
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	d.progress.day_tier = tier
	NewWorldsTest.put(d, Village.raise_edits(d, tier))
	return d


func _serve_all(d: WorldData) -> void:
	for id: StringName in VillagerTalk.IDS:
		if VillagerTalk.lives(d, id):
			d.progress.serve(id)


func _check_places(kind: int) -> void:
	var d: WorldData = _world(2, kind)
	var its: Array[Vector2i] = EveningPot.places(d)
	var light: SafeZone = SafeZone.for_world(d)
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, Aim.feet_cell(AltarMove.slot_feet(d.altar_rect, d)[0]))
	var fits: Callable = func(c: Vector2i) -> bool:
		return walk.has(c) and light.is_in_safe_zone(Villagers.feet(c)) and Villagers.feet(c).distance_to(d.altar_center_px()) < Feast.RADIUS
	check(its[0] != its[1] and its.all(fits), "%s: pot and crystal before the altar, inside the dancers' ring: %s" % [Village.Kind.keys()[kind], its])


func _check_hung() -> void:
	var small: WorldData = _world(0)
	_serve_all(small)
	check(small.progress.served.size() == 1 and not EveningPot.hangs(small, EveningPot.FROM), "the farmer alone hangs none")
	var d: WorldData = _world(1)
	var p: WorldProgress = d.progress
	p.serve(&"farmer")
	p.serve(&"smith")
	check(not EveningPot.hangs(d, EveningPot.FROM) and EveningPot.gift(d, EveningPot.FROM).is_empty(), "one still waits: none")
	p.serve(&"innkeeper")
	check(EveningPot.all_served(d) and not EveningPot.hangs(d, EveningPot.FROM - 1) and EveningPot.gift(d, EveningPot.FROM - 1).is_empty(), "all three served: not before the dusk")
	var its: Array[EditLog.WorldEdit] = EveningPot.gift(d, EveningPot.FROM)
	if check(its.size() == 1, "at dusk: one thing laid down"):
		check(Element.CRYSTALS.has(its[0].drop.item) and its[0].drop.count == 1 and its[0].drop.cell() == EveningPot.places(d)[1], "a crystal beside it")
	check(EveningPot.gift(d, EveningPot.FROM + 1).is_empty(), "once")
	p.altar_tier = 2
	NewWorldsTest.put(d, Village.raise_edits(d, 2))
	check(VillagerTalk.lives(d, &"miller") and not p.served.has(&"miller"), "setup: the miller moves in, his favour still open")
	p.marks = 0
	check(EveningPot.all_served(d) and EveningPot.hangs(d, EveningPot.FROM), "the pot promised by day still comes, on a guest's machine too (it has no mark of it)")
	p.marks = WorldProgress.MARK_POT
	check(EveningPot.hangs(d, DayClock.cycle() - 1), "and stays till dawn")
	var rose: WorldData = _world(0)
	rose.progress.serve(&"farmer")
	NewWorldsTest.put(rose, Village.raise_edits(rose, 1))
	rose.progress.serve(&"smith")
	check(not EveningPot.all_served(rose), "a day that began with the farmer alone: everybody who is there by now")
	rose.progress.serve(&"innkeeper")
	check(EveningPot.all_served(rose), "all three")
	p.pass_time(DayClock.cycle() - 1, 0)
	check(not EveningPot.hangs(d, EveningPot.FROM) and not p.marked(WorldProgress.MARK_POT), "the next day begins with nobody served")
	_serve_all(d)
	var altar: Rect2i = d.altar_rect
	d.altar_rect = Rect2i()
	check(EveningPot.gift(d, EveningPot.FROM).is_empty() and not p.marked(WorldProgress.MARK_POT), "the altar carried off: it waits")
	d.altar_rect = altar
	check_eq(EveningPot.gift(d, EveningPot.FROM + 600).size(), 1, "and is hung once that stands again")
	var kinds: Dictionary[StringName, bool] = {}
	for day: int in range(1, 60):
		kinds[EveningPot.crystal(5, day)] = true
	check_eq(kinds.size(), Element.CRYSTALS.size(), "every element in its turn")


func _check_fed() -> void:
	var d: WorldData = _world(1)
	_serve_all(d)
	var near: Player = _player(d, Villagers.feet(EveningPot.places(d)[0]))
	var far: Player = _player(d, near.sim_position + Vector2(0, 2 * Config.TILE))
	var all: Array[Player] = [near, far]
	check(EveningPot.feed(d, EveningPot.FROM - 1, all).is_empty() and near.meal.soup == 0, "nothing before the dusk")
	near.meal.soup = Config.SOUP_AGAIN_TICKS + 1
	check(EveningPot.feed(d, EveningPot.FROM, all).is_empty(), "well fed yet: his waits")
	near.meal.soup = Config.SOUP_AGAIN_TICKS
	check_eq(EveningPot.feed(d, EveningPot.FROM, all), [near] as Array[Player], "then who comes up to it has his, not who stands two tiles away")
	check(near.meal.soup == Config.SOUP_TICKS and far.meal.soup == 0, "a whole soup")
	near.meal.soup = 0
	check(EveningPot.feed(d, EveningPot.FROM + 9, all).is_empty(), "one an evening")
	far.teleport(near.sim_position)
	check_eq(EveningPot.feed(d, DayClock.cycle() - 1, all), [far] as Array[Player], "who comes late in the night has his too")
	d.progress.pass_time(DayClock.cycle() - 1, 0)
	_serve_all(d)
	check_eq(EveningPot.feed(d, EveningPot.FROM, all), [near] as Array[Player], "the next evening again (%d left of the other's)" % far.meal.soup)
	near.free()
	far.free()


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.data = d
	p.teleport(at)
	return p


## The last line of the innkeeper's table.
func _last(main: Main) -> String:
	return str(InfoCard.of_table(main.visit, main.world_progress(), main.player.inventory).blocks[-1][0][0])


func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	var p: WorldProgress = main.world_progress()
	main.day_clock.pinned = false
	main.day_clock.set_ticks(9000)
	p.altar_tier = 1
	p.day_tier = 1
	main.raise_village(true)
	main._look_for_pot()
	var before: int = d.drops.size()
	for id: StringName in [&"farmer", &"innkeeper"] as Array[StringName]:
		p.serve(id)
		main._look_for_pot()
	check(not main.hud._note_texts.has(NamesKo.POT_TONIGHT), "one still waits: no word of it")
	check(_last(main) == NamesKo.BOARD_HOW, "nor on the innkeeper's table")
	p.serve(&"smith")
	main._look_for_pot()
	main.hud.note(NamesKo.paid(9))
	main.hud.say_kept_back()
	check(not main.hud.noting(NamesKo.POT_TONIGHT) and main.hud.notes_or_will(NamesKo.POT_TONIGHT), "after what was paid for it has been read")
	main.hud.unsay(NamesKo.paid(9))
	main.hud.say_kept_back()
	check(main.hud._note_texts[0] == NamesKo.POT_TONIGHT and _last(main) == NamesKo.BOARD_POT, "the last one served: told of, on the table too")
	check(main.evening_pot.view == null, "by day it does not hang yet")
	var foot: Vector2 = Villagers.feet(EveningPot.places(d)[0])
	var says: String = NamesKo.pot_hangs(EveningPot.crystal(d.world_seed, p.day))
	main.player.teleport(foot + Vector2(0.0, 6.0 * Config.TILE))
	main.day_clock.set_ticks(EveningPot.FROM - 1)
	main.step_day()
	main.hud.note(NamesKo.DUSK)
	main._look_for_pot()
	main.hud.say_kept_back()
	check(is_instance_valid(main.evening_pot.view) and main.evening_pot.view.get_parent() == main.world.entities and not main.hud._note_texts.has(says), "dusk: it hangs there, and the dusk's own words come first")
	var hush: Callable = func() -> void:
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
	hush.call()
	main._look_for_pot()
	main.hud.say_kept_back()
	check_eq(main.hud._note_texts, PackedStringArray([says]), "then a note says so")
	# No need of it any more, whichever of these came while it waited, though he is far off again as it may be said.
	for why: String in ["stands by it", "had his soup", "dawn", "nothing of these"]:
		hush.call()
		main._pot_hung = 0
		main.hud.note(NamesKo.DUSK)
		main._look_for_pot()
		match why:
			"stands by it":
				main.player.teleport(foot)
			"had his soup":
				main.player.meal.potted = p.day
			"dawn":
				p.day += 1
		main.hud.say_kept_back()
		main.player.teleport(foot + Vector2(0.0, 6.0 * Config.TILE))
		main.player.meal.potted = 0
		p.day -= int(why == "dawn")
		hush.call()
		main.hud.say_kept_back()
		check_eq(main.hud._note_texts.has(says), why == "nothing of these", "%s: told of it, or not" % why)
	main.player.teleport(foot + Vector2(0.0, 1.0 * Config.TILE))
	main.step_day()
	var pot: Sprite2D = main.evening_pot.view.get_child(0)
	check(Cards3D.bodies().has(pot.texture), "a solid in the 3D picture")
	check(d.drops.size() == before + 1 and main.player.meal.soup > 0, "the crystal by it, a soup for the player")
	main.world.visible = false
	main._look_for_pot()
	check(main.evening_pot.view == null, "down in a dungeon: no picture")
	main.world.visible = true
	main._look_for_pot()
	check(is_instance_valid(main.evening_pot.view), "back up: there again")
	var notes: int = main.hud._note_texts.size()
	main.step_day()
	main._look_for_pot()
	check(main.hud._note_texts.size() == notes and d.drops.size() == before + 1, "all of it once")
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main.step_day()
	main._look_for_pot()
	check(main.evening_pot.view == null, "gone at dawn")
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE
