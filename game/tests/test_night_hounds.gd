extends "res://tests/base_test.gd"
## The corrupted hounds of the surface's night (● gameplay-design §9 R116; Arena.hounds_by_night, Config.NIGHT_PACK_ONE_IN): from when to when they come,
## that a night has no more of them for it, that none is an elite, and that they are gone by day.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const NoSpawnTest := preload("res://tests/test_no_spawn.gd")

const TRIES: int = 2600

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_when()
	_check_share()
	_check_one_in()
	_check_room()
	_check_day()
	_check_walks_off()
	_check_shut_in()
	_check_too_many()
	_check_who_goes()
	_check_in_turn()
	_check_in_peace()
	_check_night_again()
	_check_past_the_light()
	_check_round_the_village()
	_check_by_a_fence()
	_check_search_dropped()
	_check_others_stay()
	_check_kept()
	for n: Node in _nodes:
		n.free()
	return failures


## The surface of a new world with its altar at `tier`, at `hour`; `ash`: the ash zones' spawn tiles too.
func _arena(tier: int, hour: String, ash: bool = true) -> Arena:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = tier
	var a: Arena = K.game_arena(d, K.pinned(hour))
	if not ash:
		a.spawn_cells.clear()
	return a


func _player(a: Arena) -> Array[Player]:
	var p: Player = Player.new()
	p.setup(a.data, "paladin", a.safe.center)
	_nodes.append(p)
	return [p]


## [tries, all that came, packs' hounds, elites among those, hounds alone] of `n` spawn tries with nobody left from the one before.
func _tries(a: Arena, n: int) -> PackedInt32Array:
	var ps: Array[Player] = _player(a)
	var out: PackedInt32Array = [n, 0, 0, 0, 0]
	for i: int in n:
		a.heretics.clear()
		a.elite_rest = 0
		a.try_spawn(ps)
		var hounds: int = 0
		for h: HereticSim in a.heretics:
			hounds += int(h.kind == HereticSim.HOUND)
			out[3] += int(h.kind == HereticSim.HOUND and h.elite)
		out[1] += a.heretics.size()
		out[2] += hounds
		out[4] += int(hounds == 1)
	return out


func _check_when() -> void:
	for row: Array in [[0, false, "night", false, "the second entrance sealed"], [1, false, "night", true, "open"], [2, false, "night", true, "the altar's second tier"],
			[1, true, "night", false, "the saint dead"], [1, false, "day", false, "by day"]]:
		var tier: int = row[0]
		var hour: String = row[2]
		var a: Arena = _arena(tier, hour)
		a.data.progress.boss2_defeated = row[1]
		var got: PackedInt32Array = _tries(a, 200)
		var they: bool = row[3]
		check(a.hounds_by_night() == they and (got[2] > 0) == they and got[1] > 100, "%s: hounds %s (%s)" % [row[4], they, got])
	var dungeon: Arena = K.game_arena(DungeonGen.generate(Config.DEFAULT_SEED), K.pinned("night"))
	dungeon.data.progress = WorldProgress.new()
	dungeon.data.progress.altar_tier = 1
	check(not dungeon.hounds_by_night(), "not in the dungeon")


## A pack is one spawn in NIGHT_PACK_ONE_IN, and as many tries pass after it as it had more than one: as many come in a night as without them.
func _check_share() -> void:
	for ash: bool in [true, false]:
		var with: PackedInt32Array = _tries(_arena(1, "night", ash), TRIES)
		var without: PackedInt32Array = _tries(_arena(0, "night", ash), TRIES)
		var what: String = "near the ash and away from it" if ash else "no ash left"
		check(absf(float(with[1]) / without[1] - 1.0) < 0.03, "%s: %d came in %d tries, without the packs %d" % [what, with[1], TRIES, without[1]])
		var share: float = float(with[2]) / with[1]
		check(share > 0.17 and share < 0.30, "%s: %.2f of them hounds (three in thirteen)" % [what, share])
		check(with[3] == 0 and with[4] <= with[2] / 30, "%s: none an elite, hardly one alone (%s)" % [what, with])


## How often, by itself: _check_share's window would take one in nine or in thirteen too.
func _check_one_in() -> void:
	var a: Arena = _arena(1, "night")
	var packs: int = 0
	for i: int in 20000:
		a.next_id += 1
		packs += int(a._night_pack())
	check(absf(packs / 20000.0 - 1.0 / 11.0) < 0.006, "a pack one time in %.1f" % (20000.0 / packs))


## Only with room for all three under the cap; the pack stands together.
func _check_room() -> void:
	var a: Arena = _arena(1, "night")
	var ps: Array[Player] = _player(a)
	while posmod(hash([a.kind_seed, a.next_id, 5]), Config.NIGHT_PACK_ONE_IN) != 0:
		a.next_id += 1
	var pack: int = a.next_id
	for left: int in [2, 3]:
		a.heretics.clear()
		a._pack_tries = 0
		a.next_id = 100000
		for i: int in a.cap() - left:
			a.spawn_heretic(Vector2(100, 100))
		a.next_id = pack
		a.elite_rest = 1000
		var first: HereticSim = a.try_spawn(ps)
		check(first != null and (first.kind == HereticSim.HOUND) == (left == 3) and a.alive_heretics() == (a.cap() if left == 3 else a.cap() - 1), "%d places left: %s, %d of %d" % [left, first.kind if first != null else &"", a.alive_heretics(), a.cap()])
		if left == 3 and first != null:
			var far: float = 0.0
			for h: HereticSim in a.heretics:
				if h.kind == HereticSim.HOUND:
					far = maxf(far, h.pos.distance_to(first.pos))
			check(far <= 3.0 * Config.TILE * sqrt(2.0) + 1.0, "together (%.0f px)" % far)
			check_eq(a.elite_rest, 1000, "the elites' rest is not theirs")
			a.heretics.clear()
			check(a.try_spawn(ps) == null and a.try_spawn(ps) == null and a.try_spawn(ps) != null, "the two tries after it stay out, the third does not")


## By day those out of sight leave, however few there are; one near a player or after him stays till then.
func _check_day() -> void:
	var a: Arena = _arena(1, "day")
	var ps: Array[Player] = _player(a)
	ps[0].sim_position = Vector2(300, 300)
	var near: HereticSim = a.spawn_heretic(Vector2(360, 300), HereticSim.HOUND)
	var far: HereticSim = a.spawn_heretic(Vector2(1300, 900), HereticSim.HOUND)
	var after: HereticSim = a.spawn_heretic(Vector2(1340, 900), HereticSim.HOUND)
	after.has_target = true
	var knife: HereticSim = a.spawn_heretic(Vector2(1300, 940))
	check_eq(a.leave_by_day(ps), 1, "by day one hound goes")
	check(a.heretics.has(near) and a.heretics.has(after) and a.heretics.has(knife) and not a.heretics.has(far), "the one nobody sees; under the cap no other")
	for i: int in a.cap():
		a.spawn_heretic(Vector2(1300 + 8 * i, 1000))
	a.spawn_heretic(Vector2(1300, 860), HereticSim.HOUND)
	a.leave_by_day(ps)
	check_eq(a.alive_heretics(), a.cap(), "with too many the others go down to the cap, no farther")


## Daybreak with somebody at home, in the light all night: the pack that stood round it walks off, never through the light, and the day has its own
## foes again. One that is struck fights, and goes after that.
func _check_walks_off() -> void:
	for away: bool in [true, false]:
		var a: Arena = _arena(1, "night")
		var ps: Array[Player] = _player(a)
		ps[0].sim_position = a.safe.center + Vector2(0, 40)
		if away:
			_player_at(a, ps, a.safe.center + Vector2(200, 0))
		a.spawning = true
		a.elite_rest = 100000
		var packs: int = 0
		var lit: int = 0
		var late: int = 0
		var on_way: int = 0
		for i: int in 12:
			a.day.pin("night")
			a.heretics.clear()
			var first: HereticSim = a._try_spawn_free(ps)
			if first == null:
				continue
			var at: Vector2 = first.pos
			a.heretics.clear()
			packs += 1
			a.spawn_pack(a.spawn_heretic(at, HereticSim.HOUND), ps)
			a.day.pin("day")
			for t: int in 2 * a.spawn_interval():
				a.step(ps)
				for h: HereticSim in _hounds(a):
					lit += int(not Combat.box_outside_light(a.data, a.safe, h.pos))
					on_way += int(h.walking)
			late += _hounds(a).size()
		check(packs > 8 and on_way > 0 and late == 0 and lit == 0, "%d at home: %d packs, %d still there, %d in the light" % [ps.size(), packs, late, lit])
		while a.alive_heretics() < a.cap() and a.try_spawn(ps) != null:
			pass
		check_eq(a.alive_heretics(), a.cap(), "the day's own have all the places")
	# one with the light at its back and somebody before it goes round the light
	var r: Arena = _arena(1, "day")
	var by: Array[Player] = _player(r)
	var went: int = 0
	var stayed: int = 0
	for i: int in 48:
		var out: Vector2 = Vector2.RIGHT.rotated(i * TAU / 48)
		var c: Vector2i = Aim.feet_cell(r.safe.center + out * (r.safe.radius + 20.0))
		var none: Dictionary[Vector2i, bool] = {}
		if not Arena.terrain_can_stand(r.data, Arena.spawn_feet(c)) or not Building.reaches(r.data, c, none, {}, -1, {}, true):
			continue
		r.heretics.clear()
		var it: HereticSim = r.spawn_heretic(Arena.spawn_feet(c), HereticSim.HOUND)
		by[0].sim_position = it.pos + out * 230.0  # it does not see him from its way
		for t: int in 900:
			r.step(by)
			by[0].vitals.hp = Config.PLAYER_HP_MAX
			if not Arena._in_picture(it.pos, r._pictures(by)):
				break
		went += 1
		stayed += int(Arena._in_picture(it.pos, r._pictures(by)))
	check(went > 20 and stayed == 0, "round the light: %d of %d stayed" % [stayed, went])
	var b: Arena = _arena(1, "day")
	var one: Array[Player] = _player(b)
	one[0].sim_position = b.safe.center + Vector2(0, 40)
	var h: HereticSim = b.spawn_heretic(Arena.spawn_feet(_free_at(b, 200.0)), HereticSim.HOUND)
	for t: int in 200:
		b.step(one)
		if not h.march.is_empty():
			break
	b.step(one)
	check(h.walking and not h.march.is_empty(), "it is on its way")
	one[0].sim_position = h.pos + Vector2(0, 60)
	b.hit_heretic(h, 1, one[0].get_instance_id())
	for t: int in 60:
		one[0].vitals.hp = Config.PLAYER_HP_MAX
		b.step(one)
	check(h.has_target and h.march.is_empty() and not h.going_off, "struck, it is after him")
	one[0].sim_position = b.safe.center + Vector2(0, 40)
	for t: int in 1500:
		b.step(one)
	check(not b.heretics.has(h), "and once he is home it goes")


## Shut in there is no way off: it leaves once no player's picture may show it, the far corners of the slanted one in a wide window too.
func _check_shut_in() -> void:
	var d: WorldData = C.open_world(Vector2i(160, 140))
	d.map_id = Config.MAP_SURFACE
	var a: Arena = K.kind_arena(d)
	a.day = K.pinned("day")
	var ps: Array[Player] = _player(a)
	for y: int in range(68, 73):
		for x: int in range(78, 83):
			if x in [78, 82] or y in [68, 72]:
				d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(80, 70)), HereticSim.HOUND)
	for row: Array in [[Vector2(-630, 0), 0], [Vector2(-600, 530), 0], [Vector2(0, 530), 0], [Vector2(0, -360), 0], [Vector2(0, -380), 1], [Vector2(-650, 0), 1], [Vector2(0, 550), 1]]:
		var off: Vector2 = row[0]
		ps[0].sim_position = h.pos + off
		a.heretics = [h] as Array[HereticSim]
		h.has_target = false
		check_eq(a.leave_by_day(ps), row[1], "shut in, a player %s from it" % off)
	for kind: Village.Kind in [Village.Kind.OAK, Village.Kind.RIVER]:  # a new map's camera looks farther north
		var land: Arena = K.game_arena(SurfaceGen.generate(1, Config.MAP_SIZE, kind), K.pinned("day"))
		ps[0].sim_position = Vector2(1024, 900)
		check_eq(Arena._in_picture(ps[0].sim_position - Vector2(0, 600), land._pictures(ps)), kind == Village.Kind.RIVER, "600 px north, village %d" % kind)


## R83: of the night's own too the day keeps no more than its cap, though all of them are in a picture: those too many walk out of it first, nobody
## vanishes in it and nobody else moves. With a pack among them no others go in its stead.
func _check_too_many() -> void:
	for pack: int in [0, 3]:
		var a: Arena = _arena(1, "day")
		var ps: Array[Player] = _player(a)
		ps[0].sim_position = a.safe.center + Vector2(0, 40)
		for i: int in a.cap() + 3:
			var c: Vector2i = _free_at(a, 200.0 + 12.0 * i)
			a.spawn_heretic(Arena.spawn_feet(c), HereticSim.HOUND if i < pack else HereticSim.KNIFE)
		var at: Dictionary[int, Vector2] = {}
		var home: Dictionary[int, Vector2] = {}
		for h: HereticSim in a.heretics:
			home[h.id] = h.pos
		check(a.heretics.all(func(h: HereticSim) -> bool: return Arena._in_picture(h.pos, a._pictures(ps))), "all in his picture")
		a.spawning = true
		var in_sight: int = 0
		var lit: int = 0
		for t: int in 60 * 60:
			at.clear()
			for h: HereticSim in a.heretics:
				at[h.id] = h.pos
				lit += int(not Combat.box_outside_light(a.data, a.safe, h.pos))
			a.step(ps)
			for id: int in at:
				if not a.heretics.any(func(h: HereticSim) -> bool: return h.id == id):
					in_sight += int(Arena._in_picture(at[id], a._pictures(ps)))
		check(a.alive_heretics() == a.cap() and in_sight == 0 and lit == 0, "%d hounds: %d left of a cap of %d, %d vanished in his sight, %d in the light" % [
			pack, a.alive_heretics(), a.cap(), in_sight, lit])
		check(_hounds(a).is_empty() and a.heretics.all(func(h: HereticSim) -> bool: return home.has(h.id) and h.pos.distance_to(home[h.id]) < 16.0 and not h.going_off),
			"%d hounds: the others stayed where they were" % pack)


func _sent(a: Arena) -> Array[HereticSim]:
	return a.heretics.filter(func(h: HereticSim) -> bool: return h.sent_off)


## Who of those in the picture goes: as many as are too many and not on their way already (the pack is), whoever has set out before the farthest;
## and one that is too many no more turns back.
func _check_who_goes() -> void:
	var a: Arena = _arena(1, "day")
	var ps: Array[Player] = _player(a)
	ps[0].sim_position = a.safe.center + Vector2(0, 40)
	for i: int in a.cap() + 1:
		a.spawn_heretic(Arena.spawn_feet(_free_at(a, 200.0 + 12.0 * i)), HereticSim.KNIFE)
	a.leave_by_day(ps)
	var first: Array[HereticSim] = _sent(a)
	check_eq(first.size(), 1, "one too many goes")
	var goes: HereticSim = first[0]
	var far: float = ps[0].sim_position.distance_to(goes.pos)
	check(a.heretics.all(func(h: HereticSim) -> bool: return ps[0].sim_position.distance_to(h.pos) <= far), "the farthest")
	goes.march.append(goes.pos + Vector2(40, 0))  # the night's
	for t: int in 200:
		if not goes.going_off or goes.march.is_empty():
			a.step(ps)
	check(goes.going_off and not goes.march.is_empty() and not Arena._in_picture(goes.march[-1], a._pictures(ps)), "it is on its way out, not on the night's")
	var near: HereticSim = null
	for h: HereticSim in a.heretics:
		if near == null or ps[0].sim_position.distance_to(h.pos) < ps[0].sim_position.distance_to(near.pos):
			near = h
	goes.sent_off = false
	near.sent_off = true
	a.leave_by_day(ps)
	check(near.sent_off and not goes.sent_off, "who has set out goes on, though another is farther")
	near.sent_off = false
	goes.sent_off = true
	goes.going_off = true
	goes.march.append(goes.pos)
	a.remove_heretics([near.id])
	a.leave_by_day(ps)
	check(not goes.sent_off and not goes.going_off and goes.march.is_empty(), "one that is too many no more turns back")
	var hound: HereticSim = a.spawn_heretic(Arena.spawn_feet(_free_at(a, 200.0)), HereticSim.HOUND)
	a.leave_by_day(ps)
	check(hound.alive() and _sent(a).is_empty(), "with a hound over the cap nobody goes in its stead")


## One of too many goes for nobody it sees on its way, but for who strikes it; once he is out of its reach it goes on. Gone, it leaves nothing and is no kill.
func _check_in_peace() -> void:
	for sent: bool in [true, false]:
		var a: Arena = _arena(1, "day")
		a.spawning = false  # nobody comes, and nobody is counted (leave_by_day)
		var ps: Array[Player] = _player(a)
		var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(_free_at(a, 260.0)), HereticSim.KNIFE)
		ps[0].sim_position = h.pos + Vector2(60, 0)
		for turn: int in 32:
			if Movement.can_stand(a.data, ps[0].sim_position) and Combat.line_clear(a.data, Combat.body_point(h.pos), Combat.body_point(ps[0].sim_position)):
				break
			ps[0].sim_position = h.pos + Vector2(60, 0).rotated(TAU * (turn + 1) / 32.0)
		h.sent_off = sent
		var chased: bool = false
		for t: int in 90:
			a.step(ps)
			chased = chased or h.has_target
		check_eq(chased, not sent, "sent off %s: it goes for whom it sees" % sent)
		if not sent:
			continue
		check(h.going_off, "it is leaving")
		ps[0].sim_position = h.pos + (ps[0].sim_position - h.pos).limit_length(60.0)
		a.hit_heretic(h, 1, ps[0].get_instance_id())
		for t: int in 60:
			a.step(ps)
			chased = chased or h.has_target
		check(chased, "struck, it is after him")
		ps[0].sim_position = Vector2(100, 100) if h.pos.x > 1000.0 else Vector2(1900, 1400)
		for t: int in Config.HERETIC_ALERT_TICKS + 60:
			a.step(ps)
		check(not h.has_target and h.sent_off, "and lets him go")
		var drops: int = a.data.drops.size()
		a.heretics.append_array(_crowd(a, a.cap()))
		check_eq(a.leave_by_day(ps), 1, "out of his picture it is gone")
		check(not a.heretics.has(h) and a.stat("killed") == 0 and a.data.drops.size() == drops and a.drops_due.is_empty(), "no kill, and nothing left behind")


## The night come again it is a foe like any, whether it had left or not.
func _check_night_again() -> void:
	var a: Arena = _arena(1, "night")
	a.spawning = false
	var ps: Array[Player] = _player(a)
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(_free_at(a, 260.0)), HereticSim.KNIFE)
	h.sent_off = true
	for turn: int in 32:
		ps[0].sim_position = h.pos + Vector2(60, 0).rotated(TAU * turn / 32.0)
		if Movement.can_stand(a.data, ps[0].sim_position) and Combat.line_clear(a.data, Combat.body_point(h.pos), Combat.body_point(ps[0].sim_position)):
			break
	for t: int in Config.HERETIC_RETARGET_TICKS + 2:
		a.step(ps)
	check(h.has_target, "by night one that was to leave goes for whom it sees")


## Somebody stands in the altar's light all morning, in plain sight of one that leaves: it does not stay by the light's edge to watch him; and one that was
## after him as he went in waits there no longer than ever, then leaves too.
func _check_past_the_light() -> void:
	for after: bool in [false, true]:
		var a: Arena = _arena(1, "day")
		a.spawning = false
		var ps: Array[Player] = _player(a)
		var h: HereticSim = null
		for i: int in 64:  # just outside the light, he just inside
			var way: Vector2 = Vector2.from_angle(TAU * i / 64.0)
			var out: Vector2 = a.safe.center + way * (a.safe.radius + 24.0)
			ps[0].sim_position = a.safe.center + way * (a.safe.radius - 12.0)
			if a.stands_ok(out, [] as Array[Player]) and Movement.can_stand(a.data, ps[0].sim_position) and a.in_light(ps[0].sim_position) \
					and Combat.line_clear(a.data, Combat.body_point(out), Combat.body_point(ps[0].sim_position)):
				h = a.spawn_heretic(out, HereticSim.KNIFE)
				break
		if h == null:
			fail("nowhere by the light")
			return
		h.sent_off = true
		if after:
			h.has_target = true
			h.target_id = ps[0].get_instance_id()
		var watched: int = 0
		var from: Vector2 = h.pos
		for t: int in 60 * 20:
			a.step(ps)
			h.sent_off = true  # the count is not looked at here
			watched += int(h.state == HereticSim.State.EDGE)
		check(watched <= (a.edge_wait_ticks() if after else 0) and (watched > 0) == after, "after him %s: %d ticks at the light's edge" % [after, watched])
		check(h.going_off and h.pos.distance_to(from) > 200.0, "after him %s: it has left (%.0f px)" % [after, h.pos.distance_to(from)])


## `n` more, by the map's corner.
func _crowd(a: Arena, n: int) -> Array[HereticSim]:
	var out: Array[HereticSim] = []
	for i: int in n:
		var h: HereticSim = HereticSim.new()
		h.id = 9000 + i
		h.pos = Vector2(110, 110)
		h.home = h.pos
		out.append(h)
	return out


## Over a morning nobody who leaves walks through the altar's light, nor through the village from without.
func _check_round_the_village() -> void:
	for kind: Village.Kind in [Village.Kind.OAK, Village.Kind.RIVER]:
		var d: WorldData = SurfaceGen.generate(2, Config.MAP_SIZE, kind)
		d.progress = WorldProgress.new()
		var a: Arena = K.game_arena(d, K.pinned("day"))
		var ps: Array[Player] = _player(a)
		ps[0].sim_position = a.safe.center + Vector2(0, 40)
		var homes: Rect2i = Village.rect(d)
		for i: int in a.cap() + 5:  # above it, so that many a shortest way off leads through
			for turn: int in 200:
				var c: Vector2i = Vector2i(homes.position.x + (i * 7 + turn * 3) % homes.size.x, homes.position.y - 2 - turn % 4)
				if a.stands_ok(Arena.spawn_feet(c), [] as Array[Player]) and not a.heretics.any(func(h: HereticSim) -> bool: return h.pos == Arena.spawn_feet(c)):
					a.spawn_heretic(Arena.spawn_feet(c), HereticSim.KNIFE)
					break
		a.spawning = true
		var within: int = 0
		var lit: int = 0
		var went: int = 0
		for t: int in 60 * 90:
			a.step(ps)
			for h: HereticSim in a.heretics:
				went = maxi(went, int(h.going_off))
				within += int(h.going_off and homes.has_point(Aim.feet_cell(h.pos)))
				lit += int(not Combat.box_outside_light(d, a.safe, h.pos))
		check(went == 1 and within == 0 and lit == 0 and a.alive_heretics() == a.cap(), "village %d: %d ticks in it, %d in the light, %d left of a cap of %d" % [
			kind, within, lit, a.alive_heretics(), a.cap()])


## One looks for its way off at a time; and one shut in, which looks in vain again and again, does not keep another from its turn.
func _check_in_turn() -> void:
	var d: WorldData = C.open_world(Vector2i(160, 140))
	d.map_id = Config.MAP_SURFACE
	var a: Arena = K.kind_arena(d)
	a.day = K.pinned("day")
	var ps: Array[Player] = _player(a)
	ps[0].sim_position = Arena.spawn_feet(Vector2i(80, 70))
	for i: int in 30:
		for c: Vector2i in [Vector2i(66 + i, 56), Vector2i(66 + i, 85), Vector2i(66, 56 + i), Vector2i(95, 56 + i)]:
			d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_STONE, 0))
	var shut: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(80, 70)), HereticSim.HOUND)
	var free: HereticSim = a.spawn_heretic(Arena.spawn_feet(Vector2i(100, 70)), HereticSim.HOUND)
	free.clock = shut.clock + shut.id - free.id  # both their turns are on the same tick
	var at_once: int = 0
	for t: int in 300:
		for h: HereticSim in [shut, free]:
			h.clock += 1
			if free.march.is_empty():
				a._walk_off(h, ps)
		at_once = maxi(at_once, int(shut.way_off != null) + int(free.way_off != null))
	check(shut.march.is_empty() and shut.shut_in, "shut in it finds none")
	check(not free.march.is_empty() and not free.shut_in, "the other has its turn and finds one")
	check_eq(at_once, 1, "one looks at a time")


## A hound that stands across a fence from the middle of its tile takes its first step from its feet (it walked at the fence for good); the last gets
## straight to no tile's middle and takes the way everybody else does.
func _check_by_a_fence() -> void:
	for row: Vector3 in [Vector3(2, 1127, 1008), Vector3(3, 1095, 1012), Vector3(1, 1181, 624)] as Array[Vector3]:
		var d: WorldData = SurfaceGen.generate(int(row.x), Config.MAP_SIZE, Village.Kind.OAK)
		var a: Arena = K.game_arena(d, K.pinned("day"))
		var at: Vector2 = Vector2(row.y, row.z)
		var ps: Array[Player] = _player(a)
		ps[0].sim_position = a.safe.center + (at - a.safe.center).limit_length(a.safe.radius - 24.0)
		var h: HereticSim = a.spawn_heretic(at, HereticSim.HOUND)
		check(Arena._in_picture(at, a._pictures(ps)), "near enough to stay")
		for t: int in 600:
			a.step(ps)
		check(not a.heretics.has(h), "seed %d: it stood at %s and is still at %s" % [int(row.x), at, h.pos])


## The way it was looking for is no way from where a fight has taken it.
func _check_search_dropped() -> void:
	var a: Arena = _arena(1, "day")
	var ps: Array[Player] = _player(a)
	ps[0].sim_position = a.safe.center + Vector2(0, 40)
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(_free_at(a, 200.0)), HereticSim.HOUND)
	for t: int in 40:
		a.step(ps)
	check(h.going_off, "on its way off")
	ps[0].sim_position = h.pos + Vector2(20, 0)
	for t: int in 60:
		h.way_off = Movement.Search.new(h.pos, func(_feet: Vector2) -> bool: return false, 1 << 30)  # one that is not done yet
		a.step(ps)
		if h.has_target:
			break
	check(h.has_target and h.way_off == null and h.march.is_empty(), "after somebody it looks for none: after %s, looking %s, way %d" % [h.has_target, h.way_off != null, h.march.size()])


## Only hounds are sent off, and only by day.
func _check_others_stay() -> void:
	for row: Array in [[HereticSim.HOUND, "night", false], [HereticSim.KNIFE, "day", false], [HereticSim.HOUND, "day", true]]:
		var hour: String = row[1]
		var a: Arena = _arena(1, hour)
		var ps: Array[Player] = _player(a)
		ps[0].sim_position = a.safe.center + Vector2(0, 40)
		var kind: StringName = row[0]
		var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(_free_at(a, 200.0)), kind)
		for t: int in 40:
			a.step(ps)
		check_eq(h.going_off, row[2], "%s, %s: sent off" % [kind, hour])


func _hounds(a: Arena) -> Array[HereticSim]:
	return a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and h.kind == HereticSim.HOUND)


func _player_at(a: Arena, ps: Array[Player], at: Vector2) -> void:
	var p: Player = Player.new()
	p.setup(a.data, "paladin", at)
	_nodes.append(p)
	ps.append(p)


## A free tile about `px` from home that a walk leads away from.
func _free_at(a: Arena, px: float) -> Vector2i:
	var none: Dictionary[Vector2i, bool] = {}
	for i: int in 32:
		var c: Vector2i = Aim.feet_cell(a.safe.center + Vector2(px, 0).rotated(i * TAU / 32))
		if Arena.terrain_can_stand(a.data, Arena.spawn_feet(c)) and Building.reaches(a.data, c, none, {}, -1, {}, true):
			return c
	return Walls.NO_CELL


## The rest of a pack, which on the surface takes any free ground, stays out of the altar's light, a shelter and the lit stretch of the pilgrims' road,
## though its first one stands right beside.
func _check_kept() -> void:
	var d: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, Village.Kind.OAK)  # the road is a village's
	d.progress = WorldProgress.new()
	d.progress.altar_tier = 1
	var a: Arena = K.game_arena(d, K.pinned("night"))
	a.road_on = true
	NoSpawnTest.light(d, PilgrimRoad.STRETCH)
	var lamp: Vector2i = PilgrimRoad.posts(d)[0].lamp
	var by_light: Array[Vector2i] = []
	var by_road: Array[Vector2i] = []
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			var feet: Vector2 = Arena.spawn_feet(c)
			if not a.spawn_ok(feet, [] as Array[Player]) or not Arena.terrain_can_stand(d, feet):
				continue
			if feet.distance_to(a.safe.center) < a.safe.radius + 2.0 * Config.TILE:
				by_light.append(c)
			if Vector2(c - lamp).length() < 9.0:
				by_road.append(c)
	_packs(a, by_light, "by the altar's light", func(feet: Vector2) -> bool: return not Combat.box_outside_light(d, a.safe, feet))
	_packs(a, by_road, "by the lit road", func(feet: Vector2) -> bool: return PilgrimRoad.guards(d, feet))
	# nor within a spawn's distance of a player, though its first one stands just beyond that
	var ps: Array[Player] = _player(a)
	var came: int = 0
	var beside: int = 0
	for c: Vector2i in by_road:
		a.heretics.clear()
		var first: HereticSim = a.spawn_heretic(Arena.spawn_feet(c), HereticSim.HOUND)
		ps[0].sim_position = first.pos + Vector2(Config.HERETIC_SPAWN_MIN_PLAYER_PX + 2.0, 0)
		came += a.spawn_pack(first, ps)
		beside += int(a.spawn_ok(first.pos + Vector2(Config.TILE, 0), [] as Array[Player]))
		for h: HereticSim in a.heretics:
			check(h.pos.distance_to(ps[0].sim_position) >= Config.HERETIC_SPAWN_MIN_PLAYER_PX, "one at %s, a player at %s" % [h.pos, ps[0].sim_position])
	check(came > by_road.size() and beside > 0, "%d came beside %d first ones, %d places too near" % [came, by_road.size(), beside])
	# beside a first one inside a room others come while its door is open; shut, nobody does: they would be shut in, or in a shelter
	for row: Array in [[Walls.KIND_DOOR_OPEN, false, 2], [Walls.KIND_DOOR, false, 0], [Walls.KIND_DOOR, true, 0]]:
		var door: int = row[0]
		var lit: bool = row[1]
		var room: WorldData = C.open_world(Vector2i(60, 40))
		room.map_id = Config.MAP_SURFACE
		var b: Arena = K.kind_arena(room)
		for y: int in range(10, 15):
			for x: int in range(9, 16):
				if not Rect2i(10, 11, 5, 3).has_point(Vector2i(x, y)):
					room.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
		room.set_value(WorldData.Layer.WALL, Vector2i(12, 14), Walls.pack(door, 0))
		if lit:
			room.set_value(WorldData.Layer.PLACEABLE, Vector2i(11, 13), WorldData.PLACEABLE_LANTERN)
		var first: HereticSim = b.spawn_heretic(Arena.spawn_feet(Vector2i(13, 13)), HereticSim.HOUND)
		check_eq(b.spawn_pack(first, [] as Array[Player]), row[2], "in a room, its door open: %s, lit: %s" % [door == Walls.KIND_DOOR_OPEN, lit])


func _packs(a: Arena, from: Array[Vector2i], what: String, kept: Callable) -> void:
	var came: int = 0
	var beside: int = 0
	var wrong: int = 0
	for c: Vector2i in from:
		a.heretics.clear()
		came += a.spawn_pack(a.spawn_heretic(Arena.spawn_feet(c), HereticSim.HOUND), [] as Array[Player])
		for r: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var near: bool = kept.call(Arena.spawn_feet(c + r))
			beside += int(near)
		for h: HereticSim in a.heretics:
			var inside: bool = kept.call(h.pos)
			wrong += int(inside)
	a.heretics.clear()
	check(beside > 0 and came > from.size() and wrong == 0, "%s: %d packs, %d came, %d places beside kept, %d in it" % [what, from.size(), came, beside, wrong])
