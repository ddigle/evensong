extends "res://tests/base_test.gd"
## The hare of the dungeons (world/lost_hare.gd): which of them it is in, which room it sits in, how it comes after him and when it does not, and that it lives in the village then.

const PACE: float = Config.WALK_SPEED / Config.NET_TICK_RATE
const SIZES: Dictionary[int, Array] = {Config.MAP_DUNGEON: [Config.DUNGEON_SIZE, Config.WIDE_DUNGEON_SIZE], Config.MAP_DUNGEON2: [Config.DUNGEON2_SIZE, Config.WIDE_DUNGEON2_SIZE]}

var _hare: LostHare
var _parent: Node2D
var _data: WorldData
var _feet: Vector2 = Vector2.INF
var _bad: int = 0


func run() -> Array[String]:
	_check_where()
	_check_rooms()
	for map: int in SIZES:
		for size: Vector2i in SIZES[map]:
			for world_seed: int in ([1, 2, 3, 4] if map == Config.MAP_DUNGEON else [1, 2]):
				_check_way_up(world_seed, size, map)
	_check_foes()
	_check_dens()
	_check_words()
	await _check_main()
	return failures


## In the first dungeon from the fifth day on; in the second, from the fourth, once the leader is beaten and the way down there is open; not before that is.
func _check_where() -> void:
	var p: WorldProgress = WorldProgress.new()
	for row: Array in [[4, false, 0, 0], [5, false, 0, Config.MAP_DUNGEON], [3, true, 1, 0], [4, true, 1, Config.MAP_DUNGEON2], [4, true, 0, 0], [5, true, 0, Config.MAP_DUNGEON],
			[9, true, 2, Config.MAP_DUNGEON2]]:
		p.day = row[0]
		p.boss_defeated = row[1]
		p.altar_tier = row[2]
		check_eq(LostHare.map_of(p) if LostHare.gone(p) else 0, row[3], "day %d, the leader beaten %s, the altar's tier %d" % [row[0], row[1], row[2]])
	LostHare.settle(p)
	check(not LostHare.gone(p), "it lives in the village: it is in neither")


## None of the rooms something else happens in, near the way to the boss, and out of his sight.
func _check_rooms() -> void:
	for map: int in SIZES:
		for size: Vector2i in SIZES[map]:
			var none: int = 0
			var shared: int = 0
			for world_seed: int in range(1, 25):
				var r: Rect2i = LostHare.room(world_seed, size, map)
				var picks: QuietRooms.Picks = QuietRooms.of(world_seed, size, map)
				none += 0 if r.has_area() else 1
				shared += 1 if r == picks.chapel or picks.ambushes.has(r) or r.has_point(picks.arrival) or not picks.tombs.is_empty() and r == picks.tombs[0] else 0
			check(none == 0 and shared == 0, "map %d %s: a room of its own in every world (%d without, %d shared)" % [map, size, none, shared])
	check(not LostHare.room(1, Vector2i(30, 30)).has_area(), "no first dungeon: no room")


func _dungeon(world_seed: int, size: Vector2i, map: int = Config.MAP_DUNGEON) -> void:
	_data = DungeonGen.build(world_seed, size, map)[0]
	_hare = LostHare.new()
	_parent = add_node(Node2D.new()) as Node2D
	_feet = Vector2.INF
	_bad = 0
	_step(30)


## Ticks of the hare below; `foes`: somebody is after him. How often it fell behind.
func _step(n: int, foes: bool = false) -> int:
	var lost: int = 0
	for i: int in n:
		var was: Vector2 = _hare._at
		var shown: float = _hare.me.shown if _hare.me != null else 0.0
		lost += 1 if _hare.below(_parent, _data, _feet, foes) else 0
		if was.is_finite() and shown == 1.0 and _hare.is_out():
			_bad += 1 if was.distance_to(_hare._at) > LostHare.SPEED / Config.NET_TICK_RATE + 0.01 or not LostHare._is_open(_data, Aim.feet_cell(_hare._at)) else 0
	return lost


## He goes by `way`, a stop after the other; `waits`: he stands still while it is more than so far behind (px; INF: never).
func _walk(way: Array[Vector2i], waits: float = INF, foes: bool = false) -> int:
	var lost: int = 0
	for c: Vector2i in way:
		var ticks: int = 0
		while _feet != Villagers.feet(c) and ticks < 2000:
			ticks += 1
			if _feet.distance_to(_hare._at) <= waits or _hare.does == LostHare.Does.WAITS:
				_feet = _feet.move_toward(Villagers.feet(c), PACE)
			lost += _step(1, foes)
	return lost


func _way(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var steps: Dictionary[Vector2i, int] = LostHare._steps(_data, to)
	var out: Array[Vector2i] = [from]
	while out[-1] != to:
		var c: Vector2i = out[-1]
		for d: Vector2i in DungeonGen.STEPS:
			if steps.get(c + d, 9999) < steps[c] and out[-1] == c:
				out.append(c + d)
	return out


func _check_way_up(world_seed: int, size: Vector2i, map: int) -> void:
	var here: String = "seed %d map %d %s" % [world_seed, map, size]
	_dungeon(world_seed, size, map)
	if not check(_hare.seat.is_finite() and LostHare.room(world_seed, size, map).has_point(Aim.feet_cell(_hare.seat)) and _hare.me.view.visible, here + ": it sits in its room"):
		return
	var seat: Vector2i = Aim.feet_cell(_hare.seat)
	_feet = _hare.seat + Vector2(16, 0)
	_step(60)
	check(not _hare.is_out() and _hare._at == _hare.seat and not _hare.goes_up(_feet), here + ": nobody stroked it: it stays")
	check(_hare.near(_feet, Vector2.LEFT) and not _hare.near(_feet, Vector2.RIGHT), here + ": F on the side he looks to")
	var stairs: Vector2i = QuietRooms.arrival(world_seed, size, map)
	_hare.stroke(1)
	var way: Array[Vector2i] = _way(seat, stairs)
	check_eq(_walk(way, 4.0 * Config.TILE), 0, here + ": he minds it: it does not fall behind")
	_step(200)
	check(_hare.goes_up(_feet) and _hare._at.distance_to(_feet) <= LostHare.HEEL_PX + 1.0 and _bad == 0, here + ": and is with him at the stairs (%.0f px, %d wrong)" % [
		_hare._at.distance_to(_feet), _bad])
	# straight through the dungeon without a look back
	way.reverse()
	var lost: int = _walk(way)
	if way.size() > 30:
		check(lost == 1 and _hare.does == LostHare.Does.WAITS and not _hare.goes_up(_feet), here + ": he walks on and on: it waits where it lost him (%d)" % lost)
		way.reverse()
		_walk(way, 4.0 * Config.TILE)
		_step(300)
		check(_hare.goes_up(_feet) and _bad == 0, here + ": he came by again: it goes on with him (%d wrong)" % _bad)
	var by: Vector2 = _hare._at
	var fell: Vector2 = _feet
	_feet = Vector2.INF
	check(_step(60) == 0 and _hare.does == LostHare.Does.WAITS and _hare._at == by, here + ": he is down: it waits there")
	_hare.rest()
	_step(30)
	check(_hare.does == LostHare.Does.WAITS and _hare._at == by and not _hare.goes_up(_feet), here + ": and is there still when that map is shown again")
	_feet = fell
	_walk([Aim.feet_cell(by)] as Array[Vector2i])
	_step(LostHare.LOOK_TICKS)
	check_eq(_hare.does, LostHare.Does.COMES, here + ": he walks up to it: it comes")
	_hare.rest()


func _check_foes() -> void:
	_dungeon(1, Config.WIDE_DUNGEON_SIZE)
	_feet = _hare.seat + Vector2(16, 0)
	_hare.stroke(1)
	var way: Array[Vector2i] = _way(Aim.feet_cell(_hare.seat), QuietRooms.arrival(1, Config.WIDE_DUNGEON_SIZE, Config.MAP_DUNGEON))
	_walk(way.slice(0, 5))
	_step(1, true)
	var at: Vector2 = _hare._at
	_walk(way.slice(5, 9), INF, true)
	_step(100, true)
	check(_hare.does == LostHare.Does.COWERS and _hare._at == at, "a foe is after him: it cowers where it is")
	check(_hare.goes_up(_hare._at + Vector2(40, 0)) and not _hare.goes_up(_hare._at + Vector2(LostHare.SEES_PX + 8.0, 0)), "up the stairs with it only if it is by him")
	_step(LostHare.CALM_TICKS - 2)
	check(_hare._at == at, "a moment more")
	_step(200)
	check(_hare.does == LostHare.Does.COMES and _hare._at.distance_to(_feet) <= LostHare.HEEL_PX + 1.0, "then it comes")
	var before: Vector2 = _feet
	_feet += Vector2(0, 300)  # not a way one walks
	check_eq(_step(1), 1, "he is somewhere else at once: it lost him")
	_feet = before
	_step(20)
	check_eq(_hare.does, LostHare.Does.COMES, "and has him again")
	at = _hare._at
	var c: Vector2i = Aim.feet_cell(at)
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)] as Array[Vector2i]:
		_data.set_value(WorldData.Layer.WALL, c + d, Walls.KIND_STONE)
	check_eq(_bad, 0, "so far through nothing, and no faster than it is")
	_step(LostHare.LOOK_TICKS + 1)
	check(_hare.does == LostHare.Does.WAITS and _hare._at == at, "walled in: it waits")
	_hare.rest()
	check(_hare.me == null and not _hare.is_out(), "not on the map that is shown")
	_step(1)
	check(not _hare.is_out() and _hare._at == _hare.seat, "that place is shut by now: in its room again")
	_hare.stroke(1)
	_data = DungeonGen.build(2, Config.WIDE_DUNGEON_SIZE, Config.MAP_DUNGEON)[0]
	_step(1)
	check(not _hare.is_out() and _hare._at == _hare.seat, "another world's: in its room")
	_hare.rest()


func _surface(world_seed: int, village: Village.Kind) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, village)
	d.progress = WorldProgress.new()
	d.collection = Collection.new()
	return d


## In every village it has a place by the garden that one sees, and keeps to it; stroked for the first time of a day it runs once round him.
func _check_dens() -> void:
	for kind: Village.Kind in [Village.Kind.NONE, Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER, Village.Kind.FRONT] as Array[Village.Kind]:
		var here: String = "village %d" % kind
		var d: WorldData = _surface(2, kind)
		var c: Vector2i = LostHare.den(d)
		if not check(c.x >= 0 and LostHare._is_seat(d, c), here + ": it has a den"):
			continue
		if kind != Village.Kind.NONE:
			var near: float = INF
			for s: Vector2i in Village.layout(kind).soil:
				near = minf(near, Vector2(s + Village.origin_of(d) - c).length())
			check(near <= 3.0, here + ": by the garden (%.1f tiles)" % near)
		var hare: LostHare = LostHare.new()
		var parent: Node2D = add_node(Node2D.new()) as Node2D
		var farthest: float = 0.0
		var walked: int = 0
		for i: int in 60 * 60:
			hare.at_home(parent, d, Vector2.INF)
			farthest = maxf(farthest, hare._at.distance_to(Villagers.feet(c)) / Config.TILE)
			walked += 1 if hare.me.sim.walking else 0
		check(farthest <= LostHare.ROAMS * 1.5 and walked > 0, here + ": it hops about by it (%.1f tiles, %d ticks)" % [farthest, walked])
		while hare.me.sim.walking:
			hare.at_home(parent, d, Vector2.INF)
		var feet: Vector2 = Vector2.INF
		for way: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT] as Array[Vector2]:
			if not feet.is_finite() and not hare._lap(d, hare._at + way * 20.0).is_empty():
				feet = hare._at + way * 20.0
		if feet.is_finite():
			for n: int in 2:
				hare.stroke(7)
				var ran: int = 0
				for i: int in LostHare.MINDS_TICKS + 200:
					hare.at_home(parent, d, feet)
					ran += 1 if hare.me.sim.state == CreatureSim.State.FLEE else 0
				check((ran > 40) == (n == 0), here + ": the first time of the day it runs round him, then it only looks (%d)" % ran)
		hare.rest()


func _check_words() -> void:
	var d: WorldData = _surface(1, Village.Kind.RIVER)
	check(not VillageDeeds.seen(d).has(VillageDeeds.HARE_GONE), "the first days: no word of it")
	d.progress.day = LostHare.FROM_DAY
	check(VillageDeeds.seen(d).has(VillageDeeds.HARE_GONE) and not VillageDeeds.seen(d).has(VillageDeeds.HARE), "it ran off")
	d.progress.tales[&"farmer"] = 2
	LostHare.settle(d.progress)
	check(LostHare.lives(d.progress) and VillageDeeds.seen(d).has(VillageDeeds.HARE) and not VillageDeeds.seen(d).has(VillageDeeds.HARE_GONE), "it is back")
	check_eq(Collection._there(&"favour", [d] as Array[WorldData]), 2, "it is no favour done")
	for deed: StringName in [VillageDeeds.HARE, VillageDeeds.HARE_GONE] as Array[StringName]:
		check((NamesKo.VILLAGER_NOTICES[&"farmer"] as Array).any(func(row: Array) -> bool: return row[1] == deed), "the farmer has a word for %s" % deed)


## The 3D picture has a card for it down there, with its own sheet, where it is.
func _check_card(main: Main) -> void:
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(4)
	main.step_hare()
	view._process(1.0 / 60.0)
	var card: Cards3D.Card = view.cards._of.get(main.hare.me.view)
	check(card != null and card.mesh.visible and card.at.distance_to(main.hare._at) < 2.0, "a card of its own in the dungeon's picture (%s)" % (
		"none" if card == null else "%s at %s, it is at %s" % [card.mesh.visible, card.at, main.hare._at]))
	if card != null:
		check_eq(card.mesh.get_instance_shader_parameter(&"own"), Cards3D.own_light(true) * Cards3D.BEAST_BELOW, "it shows in its own colours down there")
	view.queue_free()
	await await_frames(2)


## The whole game: down on the fifth day, F, and up with it.
func _check_main() -> void:
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var p: WorldProgress = main.world_progress()
	p.day = LostHare.FROM_DAY - 1
	main.travel(Config.MAP_DUNGEON)
	main.step_hare()
	check(main.hare.me == null, "the day before: nothing there")
	p.day = LostHare.FROM_DAY
	for i: int in 30:
		main.step_hare()
	if check(main.hare.me != null and main.hare.me.shown == 1.0, "on the day it is there"):
		main.travel(Config.MAP_SURFACE)
		check(not LostHare.lives(p) and not main.hud._note_texts.has(NamesKo.HARE_LEFT), "up without having met it: nothing said")
		main.travel(Config.MAP_DUNGEON)
		main.step_hare()
		var seat: Vector2 = main.hare.seat
		main.player.teleport(seat + Vector2(16, 0))
		main.player.aim_sector = Aim.sector(Vector2.LEFT)
		for i: int in 30:
			main.step_hare()
		var cell: Vector2i = Aim.target_cell(main.player.sim_position, main.player.aim_sector)
		check_eq(main._pressed(main.player, cell), FKey.Does.BEAST, "F is the hare's")
		check(main._f_name() == main.hare.me.tag, "its name is shown")
		check(main.pick_up() and main.hare.is_out() and main.hud._note_texts.has(NamesKo.HARE_COMES), "it comes, and he is told")
		await _check_card(main)
		main.player.vitals.life = Vitals.Life.DEAD
		main.step_hare()
		var there: Vector2 = main.hare._at
		main._on_respawn_due(main.player)
		main.step_hare()
		check(main.current_map == Config.MAP_SURFACE and not LostHare.lives(p) and main.hare.me == null, "he fell and woke by the altar: it did not come up with him")
		main.travel(Config.MAP_DUNGEON)
		main.step_hare()
		check(main.hare.does == LostHare.Does.WAITS and main.hare._at == there, "it waits where he fell")
		main.travel(Config.MAP_SURFACE)
		check(not LostHare.lives(p) and main.hud._note_texts.has(NamesKo.HARE_LEFT), "up without it: he is told")
		p.boss_defeated = true
		p.altar_tier = Config.ENTRANCE2_TIER
		main.travel(Config.MAP_DUNGEON2)
		main.step_hare()
		check(main.hare.me == null, "the leader is beaten since: it is not in the second as well")
		main.travel(Config.MAP_SURFACE)
		main.travel(Config.MAP_DUNGEON)
		main.player.teleport(there + Vector2(16, 0))
		for i: int in 10:
			main.step_hare()
		check_eq(main.hare.does, LostHare.Does.COMES, "it has him again")
		main.travel(Config.MAP_SURFACE)
		check(LostHare.lives(p) and main.hud._note_texts.has(NamesKo.HARE_CAME), "up the stairs with it: it lives in the village")
		var from: Vector2 = main.hare._at
		check(from.distance_to(main.player.sim_position) < 2.0 * Config.TILE, "it comes up beside him")
		for i: int in 60 * 20:
			main.step_hare()
		check(from != main.hare._at and main.hare._at.distance_to(main.hare.seat) <= LostHare.ROAMS * 1.5 * Config.TILE, "and is home soon")
		main.travel(Config.MAP_DUNGEON)
		main.step_hare()
		check(main.hare.me == null, "none below any more")
		await _check_second(main)
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


## The world of who won by the fourth day: none in the first dungeon, one in the second, and up with it from there.
func _check_second(main: Main) -> void:
	var p: WorldProgress = main.world_progress()
	p.tales.erase(LostHare.KEY)
	p.day = LostHare.FROM_DAY_WON
	main.step_hare()
	check(main.hare.me == null, "he won: none in the first")
	main.travel(Config.MAP_SURFACE)
	main.travel(Config.MAP_DUNGEON2)
	main.step_hare()
	if not check(main.hare.me != null and main.hare.seat.is_finite(), "but in the second"):
		return
	main.player.teleport(main.hare.seat + Vector2(16, 0))
	main.player.aim_sector = Aim.sector(Vector2.LEFT)
	for i: int in 30:
		main.step_hare()
	var cell: Vector2i = Aim.target_cell(main.player.sim_position, main.player.aim_sector)
	check(Purify.channel_refusal(main.player.data, main.player.class_id(), main.player.sim_position).is_empty(), "setup: a paladin on corrupted ground")
	check(main.pick_up() and main.hare.is_out(), "F: it comes")
	check_eq(main._pressed(main.player, cell), FKey.Does.CHANNEL, "then F is his channel's again")
	main.travel(Config.MAP_SURFACE)
	check(LostHare.lives(p) and main.hare._at.distance_to(main.player.sim_position) < 2.0 * Config.TILE, "up the second's stairs with it: it lives in the village")
