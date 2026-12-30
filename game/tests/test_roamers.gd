extends "res://tests/base_test.gd"
## The second dungeon's roaming pack (Roamers; docs/design/foes.md, 다음 발굴): the rooms it walks between, how it comes, walks, fights and ends, what it leaves alone,
## and how it is heard.

const K := preload("res://tests/test_kinds.gd")

## A wide second dungeon whose pack has two rooms, one of them the tomb's.
const TOMB_WORLD: int = 8

var _nodes: Array[Node] = []


func run() -> Array[String]:
	for wide: bool in [false, true]:
		_check_rooms(wide)
		for s: int in [1, 4, 13]:
			_check_walk(s, wide)
	check(QuietRooms.roams(86, _set_of(true).sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2).is_empty(), "a dungeon with no two rooms joined away from the arrival has no pack")
	_check_claims()
	_check_fight()
	_check_late()
	_check_end()
	_check_held()
	_check_tomb()
	_check_growl()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, "paladin", at)
	_nodes.append(p)
	return p


## World `s`'s second dungeon as it is played, the saint asleep in it, the ambushes off.
static func _arena(s: int, wide: bool = false) -> Arena:
	var d: WorldData = DungeonGen.build(s, _set_of(wide).sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	d.progress = WorldProgress.new()
	var a: Arena = Arena.new()
	a.setup(d, s)
	WorldRules.setup_arena(a, K.pinned("day"), null, CliOptions.parse(PackedStringArray()))
	a.ambush = null
	a.boss = BossFight.new()
	a.boss.setup_saint(a, s)
	return a


static func _set_of(wide: bool) -> DungeonSet:
	return DungeonSet.WIDE if wide else DungeonSet.OLD


## Steps `a` till its pack is there (at most `most` ticks). Returns the ticks.
static func _till_pack(a: Arena, players: Array[Player], most: int = 60 * 60) -> int:
	for t: int in most:
		if a.roamers.lead != null:
			return t
		a.step(players)
	return most


## The pack alone is left in it.
static func _alone(a: Arena) -> void:
	a.heretics.assign(a.heretics.filter(func(h: HereticSim) -> bool: return h == a.roamers.lead or a.roamers.others.has(h)))
	a.spawn_timer = 0


func _check_rooms(wide: bool) -> void:
	for s: int in range(1, 13):
		var size: Vector2i = _set_of(wide).sizes[Config.MAP_DUNGEON2]
		var built: Array = DungeonGen.build(s, size, Config.MAP_DUNGEON2)
		var d: WorldData = built[0]
		var gen: DungeonGen.Layout = built[1]
		var rooms: Array[Rect2i] = QuietRooms.roams(s, size, Config.MAP_DUNGEON2)
		var from: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
		check(rooms.size() >= 2 and rooms.any(func(r: Rect2i) -> bool: return from[r.get_center()] >= _set_of(wide).elite_from), "seed %d wide %s: at least two rooms, one deep: %s" % [s, wide, rooms])
		check(not rooms.any(func(r: Rect2i) -> bool: return r.intersects(gen.rooms[gen.boss_room]) or r.intersects(gen.rooms[gen.arrival_room])), "neither the saint's nor the arrival's")
	check(QuietRooms.roams(1, _set_of(wide).sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON).is_empty(), "the first dungeon has none")


## It comes far from him and unseen, and goes from room to room, the others at its heels, never near the arrival nor into the saint's room.
func _check_walk(s: int, wide: bool) -> void:
	var a: Arena = _arena(s, wide)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	var what: String = "seed %d wide %s" % [s, wide]
	if not check(_till_pack(a, ps) < Config.ROAM_FIRST_TICKS + 20 * Roamers.LOOK_TICKS, "%s: a pack comes" % what):
		return
	var r: Roamers = a.roamers
	check(r.lead.elite and r.lead.trick and r.lead.kind == HereticSim.HOUND and r.others.size() == Config.ROAM_PACK, "%s: a leader and %d more" % [what, r.others.size()])
	check(r.others.all(func(h: HereticSim) -> bool: return h.kind == HereticSim.HOUND and not h.elite), "hounds like any")
	check(a.elite_rest == Config.HERETIC_ELITE_REST_TICKS and a.alive_heretics() <= a.cap(), "it takes the elites' turn and the cap's places")
	check(a.deep_cells().has(Aim.feet_cell(r.lead.pos)), "deep in, as every elite")
	for h: HereticSim in a.heretics:
		if h == r.lead or r.others.has(h):
			check(h.pos.distance_to(p.sim_position) >= Config.ROAM_FAR_PX and not Combat.line_clear(a.data, Combat.body_point(p.sim_position), Combat.body_point(h.pos)), "%s: out of his sight" % what)
	var from: Dictionary[Vector2i, int] = Arena.arrival_distances(a.data)
	var been: Dictionary[int, bool] = {}
	var near: int = 9999
	var far: float = 0.0
	var inside: bool = false
	var fast: float = 0.0
	var walked: int = 0
	var on_top: int = 0
	var stood: float = INF
	for t: int in 100 * 60:
		var was: Vector2 = r.lead.pos
		_alone(a)
		a.step(ps)
		fast = maxf(fast, r.lead.pos.distance_to(was))
		for h: HereticSim in [r.lead] + r.others:
			near = mini(near, from[Aim.feet_cell(h.pos)])
			inside = inside or a.boss.room.holds(h.pos)
		var close: float = minf(r.others[0].pos.distance_to(r.others[1].pos), minf(r.lead.pos.distance_to(r.others[0].pos), r.lead.pos.distance_to(r.others[1].pos)))
		if r.lead.walking:
			walked += 1
			on_top += int(close < 1.5 * Config.TILE)
			for h: HereticSim in r.others:
				far = maxf(far, h.pos.distance_to(r.lead.pos))
		elif not ([r.lead] + r.others).any(func(h: HereticSim) -> bool: return h.walking or not h.march.is_empty()):
			stood = minf(stood, close)
		if r.lead.march.is_empty() and r.stops[r.at].has_point(Aim.feet_cell(r.lead.pos)):
			been[r.at] = true
	check(r.legs >= 2 and been.size() >= 2, "%s: it goes from room to room (%d ways, %d rooms)" % [what, r.legs, been.size()])
	check(near >= _set_of(wide).spawn_from and not inside, "%s: never near the arrival (%d) nor in the saint's room" % [what, near])
	check(far < 10.0 * Config.TILE, "%s: together (%.0f px)" % [what, far])
	check(on_top * 20 <= walked and stood >= Config.ROAM_APART_PX - 1.0, "%s: three look like three: on top of each other %d of %d ticks of the way, %.0f px apart where they stand" % [what, on_top, walked, stood])
	check(fast * 60.0 <= 80.0 * Config.ROAM_PACE * 1.05, "%s: at a walk (%.0f px/s)" % [what, fast * 60.0])


## No elite comes by itself while the pack is due, or its rest would keep the pack away; one does again when it cannot come.
func _check_claims() -> void:
	var a: Arena = _arena(1)
	var id: int = 0
	var deep: Vector2i = a.deep_cells().keys()[0]
	while not a.roll_elite(id, deep):
		id += 1
	check(a.roamers.claims(a) and not a.take_elite(id, deep) and a.elite_rest == 0, "due: the turn is its own")
	a.roamers.wait = Config.HERETIC_ELITE_REST_TICKS + 1
	check(a.take_elite(id, deep) and a.elite_rest > 0, "long before the next: elites come as ever")
	a.elite_rest = 0
	a.roamers.stops.clear()
	a.roamers.wait = 0
	check(a.take_elite(id, deep), "with nowhere to walk it claims nothing")
	var b: Arena = _arena(1)
	check(b.roamers.stops.size() >= 2, "what became of one arena's rooms is nothing to the next one of that world")
	var none: Array[Player] = [_player(b.data, DungeonGen.arrival_point(b.data))]
	b.heretics.clear()
	for i: int in b.cap():
		b.spawn_heretic(none[0].sim_position + Vector2(0.0, 1000.0), HereticSim.ROOT).home = Vector2.ZERO
	b.roamers.wait = 1
	for t: int in Roamers.TRIES_TICKS + 5:
		b.roamers.step(b, none)
	check(b.roamers.lead == null and not b.roamers.claims(b) and b.take_elite(id, deep), "the cap full it does not come, and gives its turn up for a while")


## Somebody in its way is fought by all three; out of their sight for good they go on their way.
func _check_fight() -> void:
	var a: Arena = _arena(4)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	_till_pack(a, ps)
	var r: Roamers = a.roamers
	while r.lead.march.size() < 6:
		_alone(a)
		a.step(ps)
	r.others[1].has_target = true  # struck from afar
	r.others[1].target_id = p.get_instance_id()
	r.step(a, ps)
	check(r.lead.alert_by == p.get_instance_id() and r.lead.alert_ticks > 0, "one of them struck: the others look that way")
	r.others[1].has_target = false
	p.teleport(r.lead.march[5])
	var all: bool = false
	for t: int in 360:
		_alone(a)
		a.step(ps)
		p.vitals.hp = Config.PLAYER_HP_MAX
		all = all or r.lead.has_target and r.others.all(func(h: HereticSim) -> bool: return h.has_target)
	check(all, "all of them are after him")
	p.teleport(DungeonGen.arrival_point(a.data))
	var legs: int = r.legs
	var walked: int = 0
	var on_top: int = 0
	for t: int in 90 * 60:
		_alone(a)
		a.step(ps)
		if r.legs == legs and r.lead.walking and not r.lead.has_target:
			walked += 1
			on_top += int(minf(r.others[0].pos.distance_to(r.others[1].pos), minf(r.lead.pos.distance_to(r.others[0].pos), r.lead.pos.distance_to(r.others[1].pos))) < 1.5 * Config.TILE)
	check(walked > 60 and on_top * 2 < walked, "one behind the other again (on top of each other %d of %d ticks)" % [on_top, walked])
	check(r.legs > legs and r.lead.state == HereticSim.State.IDLE, "he is gone: they walk on (%d ways)" % (r.legs - legs))
	check(r.others.all(func(h: HereticSim) -> bool: return h.pos.distance_to(r.lead.pos) < 10.0 * Config.TILE), "together again")


## Whoever comes upon them as they set out has all three on him, the one too that has yet to set out and sees nothing from where it stands (world 8).
func _check_late() -> void:
	var a: Arena = _arena(8, true)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	_till_pack(a, ps)
	var r: Roamers = a.roamers
	while r.lead.march.size() < 9:
		_alone(a)
		a.step(ps)
	check(r.others.any(func(h: HereticSim) -> bool: return h.march.is_empty()), "one still waits for its turn")
	p.teleport(r.lead.march[8])
	var struck: Dictionary[int, bool] = {}
	for t: int in 480:
		_alone(a)
		a.step(ps)
		p.vitals.hp = Config.PLAYER_HP_MAX
		for h: HereticSim in [r.lead] + r.others:
			if h.state == HereticSim.State.ATTACK:
				struck[h.id] = true
	check_eq(struck.size(), 3, "all three strike")


## The leader dead, the others are hounds like any and stay; the next pack comes when its rest is over.
func _check_end() -> void:
	var a: Arena = _arena(4)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	_till_pack(a, ps)
	var r: Roamers = a.roamers
	while r.lead.march.size() < 6:
		_alone(a)
		a.step(ps)
	var left: Array[HereticSim] = r.others.duplicate()
	r.others[0].hp = 0
	r.others[0].state = HereticSim.State.DEAD
	_alone(a)
	a.step(ps)
	check(r.lead != null and r.others.size() == 1, "one of the others dead: they go on")
	r.lead.hp = 0
	r.lead.state = HereticSim.State.DEAD
	a.step(ps)
	check(r.lead == null and r.others.is_empty() and r.wait == Config.ROAM_REST_TICKS, "the leader dead: the pack is over")
	check(left[1].alive() and left[1].pace == 1.0 and left[1].march.is_empty() and left[1].home == left[1].pos, "who is left stays where he is, as quick as any")
	a.heretics.clear()
	r.wait = 2
	a.elite_rest = 0
	check(_till_pack(a, ps) <= 20 * Roamers.LOOK_TICKS and r.packs == 2, "the next one")


## Nobody sets out during an ambush, or while the saint is awake; the stay goes on, not the fight.
func _check_held() -> void:
	var a: Arena = _arena(4)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	_till_pack(a, ps)
	a.ambush = Ambush.new()
	a.ambush.waiting.append(HereticSim.HOUND)
	for t: int in 2 * Config.ROAM_STANDS_TICKS:
		_alone(a)
		a.roamers.step(a, ps)
	check_eq(a.roamers.legs, 0, "an ambush under way: they stand")
	a.ambush = null
	a.boss.wake(ps)
	for t: int in 2 * Config.ROAM_STANDS_TICKS:
		a.roamers.step(a, ps)
	check_eq(a.roamers.legs, 0, "the saint awake: they stand")
	a.boss = null
	for t: int in 60:
		a.roamers.step(a, ps)
	check_eq(a.roamers.legs, 1, "and then go on")


## World `s`'s wide second dungeon with its sealed tomb.
static func _with_tomb(s: int) -> Arena:
	var a: Arena = _arena(s, true)
	var rooms: Array[Rect2i] = QuietRooms.tombs(s, a.data.size, a.map_id)
	var at: Rect2i = Tomb.spot(a.data, rooms, [])
	for e: EditLog.WorldEdit in Tomb.edits(at, WorldData.PLACEABLE_TOMB_SEALED):
		EditLog.apply_to_data(a.data, e)
	a.tomb = Tomb.new()
	a.tomb.setup(at, rooms)
	return a


## With the sealed tomb in one of two rooms it walks there and back round it, but does not come up there; in the only deep one: it does not come, and claims
## nothing.
func _check_tomb() -> void:
	var a: Arena = _with_tomb(TOMB_WORLD)
	var p: Player = _player(a.data, DungeonGen.arrival_point(a.data))
	var ps: Array[Player] = [p]
	var tombs: int = a.roamers.stops.filter(func(r: Rect2i) -> bool: return a.tomb.keeps(a.data, r.get_center())).size()
	_till_pack(a, ps)
	if not check(a.roamers.stops.size() == 2 and tombs == 1 and a.roamers.lead != null and not a.tomb.keeps(a.data, Aim.feet_cell(a.roamers.lead.pos)), "it comes up in the other of the two"):
		return
	var there: bool = false
	for t: int in 60 * 60:
		_alone(a)
		a.step(ps)
		there = there or a.roamers.lead.march.is_empty() and a.tomb.keeps(a.data, Aim.feet_cell(a.roamers.lead.pos))
	check(there and a.roamers.legs >= 2, "and walks there and back (%d ways)" % a.roamers.legs)
	var b: Arena = _with_tomb(4)
	check(not b.roamers.claims(b) and _till_pack(b, [_player(b.data, DungeonGen.arrival_point(b.data))]) == 60 * 60, "the tomb in its only deep room: no pack, and the elites come as ever")


## Every elite hound growls on its way when it is after nobody, and no other; a guest's copy has what it takes to know.
func _check_growl() -> void:
	var a: Arena = _arena(1)
	var h: HereticSim = a.spawn_heretic(Vector2(100.0, 100.0), HereticSim.HOUND, true)
	h.walking = true
	for state: int in HereticSim.State.values():
		h.state = state
		check_eq(Roamers.growls(h), state == HereticSim.State.IDLE or state == HereticSim.State.RETURN, "walking, %s" % HereticSim.State.keys()[state])
	h.state = HereticSim.State.IDLE
	var e: NetProtocol.EnemyState = NetProtocol.enemy_of(h, 5)
	check(e.walking and e.elite and e.kind == HereticSim.HOUND and e.state == HereticSim.State.IDLE, "sent as it is")
	h.walking = false
	check(not Roamers.growls(h), "standing: silent")
	var plain: HereticSim = a.spawn_heretic(Vector2(100.0, 100.0), HereticSim.HOUND)
	plain.walking = true
	var knife: HereticSim = a.spawn_heretic(Vector2(100.0, 100.0), HereticSim.KNIFE, true)
	knife.walking = true
	check(not Roamers.growls(plain) and not Roamers.growls(knife), "nor an ordinary hound, nor another elite")


## The solo game: the second dungeon alone has one, and its first growl within hearing is said once.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.player.local_input = false
	main.travel(Config.MAP_DUNGEON2)
	main.ensure_combat(Config.MAP_DUNGEON2)
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	check(a.roamers != null and a.roamers.stops.size() >= 2 and (main.arenas[Config.MAP_SURFACE] as Arena).roamers == null, "the second dungeon has a pack, the surface none")
	var h: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(Sfx.REACH_PX / Config.ROAM_CARRY + 16.0, 0.0), HereticSim.HOUND, true)
	h.walking = true
	main._guide_tick()
	check(not main.hud._note_texts.has(NamesKo.PACK_ROAMS), "too far to hear: nothing said")
	h.pos.x -= 32.0
	main._guide_tick()
	main._guide_tick()
	check_eq(main.hud._note_texts.count(NamesKo.PACK_ROAMS), 1, "within hearing: said")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main._guide_tick()
	check(not main.hud._note_texts.has(NamesKo.PACK_ROAMS), "once")
