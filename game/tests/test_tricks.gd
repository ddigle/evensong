extends "res://tests/base_test.gd"
## Named elites (docs/design/foes.md, 발굴 1; Config.HERETIC_TRICKS): each kind's other trick, that it is warned of where it comes down, who has it.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_who()
	_check_knife()
	_check_against_wall()
	_check_crossbow()
	_check_firebomb()
	_check_flagellant()
	_check_priest()
	_check_hound()
	_check_bloated()
	_check_bloated_by_wall()
	_check_root()
	_check_saved()
	_check_flag()
	await _check_name()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _player(d: WorldData, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, "paladin", at)
	_nodes.append(p)
	return p


static func _elite(a: Arena, at: Vector2i, kind: StringName, trick: bool = true) -> HereticSim:
	var h: HereticSim = a.spawn_heretic(C.feet(at), kind, true)
	h.trick = trick
	return h


## Circles the picture warns with of `h`'s trick now.
static func _warned(a: Arena, h: HereticSim) -> int:
	var n: int = 0
	for s: DeepSign in DeepWarn.signs(a):
		for m: Vector3 in a.trick_marks(h):
			if s.shape == DeepSign.Shape.CIRCLE and s.at.is_equal_approx(Vector2(m.x, m.y)):
				n += 1
	return n


func _check_who() -> void:
	var d: WorldData = C.open_world(Vector2i(20, 20))
	var a: Arena = K.kind_arena(d)
	for k: StringName in Config.HERETIC_KINDS:
		if HereticArt.LOOKS_AS.has(k):
			a.tricks_on = true
			check(NamesKo.TRICKS[k].size() == 1 and not a.spawn_heretic(C.feet(Vector2i(5, 5)), k, true).trick, "%s: the third dungeon's have one each" % k)
			a.tricks_on = false
			var only: String = NamesKo.TRICKS[k][0]
			check(NamesKo.cut_to(only, HeadName.MAX_W) == only, "%s fits over a head" % only)
			continue
		check(Config.HERETIC_TRICKS.has(k) and NamesKo.TRICKS[k].size() == 2, "%s has another trick and both names" % k)
		for name_of: String in NamesKo.TRICKS[k]:
			check(NamesKo.cut_to(name_of, HeadName.MAX_W) == name_of, "%s fits over a head" % name_of)
		check(not a.spawn_heretic(C.feet(Vector2i(5, 5)), k, true).trick, "none without tricks_on (a session's)")
	a.tricks_on = true
	var other: int = 0
	for i: int in 200:
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(5, 5)), HereticSim.KNIFE, true)
		other += 1 if h.trick else 0
		check(h.trick == a.has_trick(h), "the same from its id again (a loaded world)")
	check(other > 70 and other < 130, "about half of the elites (%d of 200)" % other)
	check(not a.spawn_heretic(C.feet(Vector2i(5, 5)), HereticSim.KNIFE).trick, "an ordinary one has none")


func _check_knife() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = _elite(a, Vector2i(12, 10), HereticSim.KNIFE)
	var p: Player = _player(d, h.pos + Vector2(14, 0))
	var ps: Array[Player] = [p]
	var from: Vector2 = h.pos
	K.ticks(a, ps, h.telegraph() + 1)
	var hurt: int = p.vitals.hp
	check(hurt < Config.PLAYER_HP_MAX, "it slashes")
	K.ticks(a, ps, 14)
	var slow: Arena = K.kind_arena(d)
	var dragged: HereticSim = _elite(slow, Vector2i(12, 10), HereticSim.KNIFE)
	var by: Array[Player] = [_player(d, dragged.pos + Vector2(14, 0))]
	K.ticks(slow, by, dragged.telegraph() + 1)
	slow.slow_heretic(dragged, 50, 600)
	K.ticks(slow, by, 14)
	check(from.x - h.pos.x > 24.0 and from.x - dragged.pos.x < 20.0, "slowed it leaps half as far (%.0f px)" % (from.x - dragged.pos.x))
	check(from.x - h.pos.x > 24.0 and p.vitals.hp == hurt, "then leaps back, without a second slash (%.0f px)" % (from.x - h.pos.x))
	K.ticks(a, ps, 90)
	check(p.vitals.hp < hurt, "and comes in again")


## A skill's push (Arena.shove, Config.WALL_HIT_*) throws one with the other trick against a wall as it does any elite; its own leap back into one
## is no throw.
func _check_against_wall() -> void:
	for k: StringName in Config.HERETIC_KINDS:
		var d: WorldData = C.open_world(Vector2i(30, 20))
		for y: int in range(7, 14):
			C.wall(d, Vector2i(9, y))
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = _elite(a, Vector2i(10, 10), k)
		var had: int = h.hp
		a.shove(h, Vector2.LEFT, 24.0, 10, 0)
		var thrown: bool = not h.rooted()
		check(a.stat("walled") == int(thrown) and (h.hp < had and h.stun_ticks > 0) == thrown, "%s: against the wall, but one that grew there (%d of %d)" % [k, h.hp, had])
	var w: WorldData = C.open_world(Vector2i(30, 20))
	for y: int in range(7, 14):
		C.wall(w, Vector2i(9, y))
	var b: Arena = K.kind_arena(w)
	var p: Player = _player(w, C.feet(Vector2i(11, 10)))
	var knife: HereticSim = _elite(b, Vector2i(10, 10), HereticSim.KNIFE)
	var leapt: bool = false
	for i: int in 200:
		p.vitals.hp = 100
		b.step([p] as Array[Player])
		leapt = leapt or knife.state == HereticSim.State.ATTACK and knife.state_ticks > knife.telegraph() + 2
	check(leapt and knife.hp == knife.max_hp() and b.stat("walled") == 0 and knife.stun_ticks == 0, "a leap back into the wall costs it nothing")


func _check_crossbow() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = _elite(a, Vector2i(10, 10), HereticSim.CROSSBOW)
	var ps: Array[Player] = [_player(d, h.pos + Vector2(96, 0))]
	K.ticks(a, ps, h.telegraph())
	var lines: int = 0
	for s: DeepSign in DeepWarn.signs(a):
		lines += 1 if s.shape == DeepSign.Shape.LINE else 0
	check_eq(lines, 3, "three lines on the ground while it aims")
	K.ticks(a, ps, 2)
	check_eq(a.bolts.size(), 3, "three bolts at once")
	K.ticks(a, ps, 25)
	check_eq(K.stat(a, "bolts"), 3, "and no more after them")


func _check_firebomb() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = _elite(a, Vector2i(12, 10), HereticSim.FIREBOMB)
	var ps: Array[Player] = [_player(d, h.pos + Vector2(44, 0))]
	var spots: int = roundi(h.trick_num("spots"))
	K.ticks(a, ps, 10)
	check(h.ring and h.telegraphing() and _warned(a, h) == spots, "someone near: its circles round it first (%d)" % _warned(a, h))
	K.ticks(a, ps, h.telegraph())
	check(a.fires.size() == spots and a.bombs.is_empty(), "then it burns there (%d)" % a.fires.size())
	for f: Arena.Fire in a.fires:
		check(absf(f.pos.distance_to(h.pos) - h.trick_num("ring_px")) < 20.0, "round itself")
	K.ticks(a, ps, 60)
	check(ps[0].vitals.hp < Config.PLAYER_HP_MAX, "who stands where it lights its ring burns")
	var out_for: int = 0
	var most: int = 0
	for i: int in 600:
		ps[0].vitals.hp = Config.PLAYER_HP_MAX
		ps[0].sim_position = h.pos + Vector2(40, 0)  # he keeps at it
		K.ticks(a, ps, 1)
		out_for = out_for + 1 if a.fires.is_empty() else 0
		most = maxi(most, out_for)
	check(most >= 60 and K.stat(a, "fire_rings") >= 3, "between its rings the fires are out for a second (%d ticks, %d rings)" % [most, K.stat(a, "fire_rings")])
	for angle: int in 24:
		var b: Arena = K.kind_arena(d)
		var by: HereticSim = _elite(b, Vector2i(12, 10), HereticSim.FIREBOMB)
		var ps1: Array[Player] = [_player(d, by.pos + Vector2(by.trick_num("near_px") - 0.5, 0).rotated(TAU * angle / 24.0))]
		K.ticks(b, ps1, by.telegraph() + 40)
		check(K.stat(b, "fire_rings") == 1 and ps1[0].vitals.hp < Config.PLAYER_HP_MAX, "all of near_px burns, at %d degrees" % (angle * 15))
	var far: Arena = K.kind_arena(d)
	var h2: HereticSim = _elite(far, Vector2i(12, 10), HereticSim.FIREBOMB)
	var ps2: Array[Player] = [_player(d, h2.pos + Vector2(90, 0))]
	K.ticks(far, ps2, h2.telegraph() + 40)
	check_eq(K.stat(far, "bombs"), 1, "someone farther off: one flask")


func _check_flagellant() -> void:
	for low: bool in [false, true]:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = _elite(a, Vector2i(12, 10), HereticSim.FLAGELLANT)
		if low:
			h.hp = h.max_hp() / 2
		var p: Player = _player(d, h.pos + Vector2(80, 0))
		var ps: Array[Player] = [p]
		K.ticks(a, ps, 1)
		check_eq(h.telegraph(), roundi(h.trick_num("telegraph")) if low else 36, "its crouch (at half its HP: %s)" % low)
		for y: int in range(5, 15):
			C.wall(d, Vector2i(15, y))
		p.sim_position = h.pos + Vector2(200, 0)
		K.ticks(a, ps, h.telegraph() + 30)
		check(h.stun_ticks > 100 if low else h.stun_ticks > 0 and h.stun_ticks <= 100, "into a wall: stunned, twice as long at half (%d)" % h.stun_ticks)


func _check_priest() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = _elite(a, Vector2i(12, 10), HereticSim.PRIEST)
	var fallen: HereticSim = a.spawn_heretic(C.feet(Vector2i(14, 10)))
	var elite: HereticSim = _elite(a, Vector2i(13, 11), HereticSim.KNIFE)
	var ps: Array[Player] = [_player(d, h.pos + Vector2(90, 40))]
	h.cooldown = 200  # it has just cast
	a.hit_heretic(fallen, 999)
	a.hit_heretic(elite, 999)
	K.ticks(a, ps, 10)
	check(h.telegraphing() and h.cast_kind == HereticSim.Cast.RAISE and _warned(a, h) == 1, "it prays over the fallen one, a circle under it")
	K.ticks(a, ps, h.telegraph())
	check(fallen.alive() and fallen.hp == fallen.max_hp() / 2 and h.spent, "who stands again with half its HP")
	check(not elite.alive(), "never an elite (its drops)")
	a.hit_heretic(fallen, 999)
	K.ticks(a, ps, 100)
	check(not fallen.alive() and K.stat(a, "raised") == 1, "once only")
	var n: Heretic = Heretic.new()
	_nodes.append(n)
	h.state = HereticSim.State.IDLE
	n.show_sim(h)
	check(not n.glow.visible and n.spent, "and its glow is out")


func _check_hound() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var lead: HereticSim = _elite(a, Vector2i(12, 10), HereticSim.HOUND)
	var near: HereticSim = a.spawn_heretic(C.feet(Vector2i(14, 10)), HereticSim.HOUND)
	var far: HereticSim = a.spawn_heretic(C.feet(Vector2i(32, 10)), HereticSim.HOUND)
	for y: int in range(4, 9):
		C.wall(d, Vector2i(12, y))
		C.wall(d, Vector2i(13, y))
	for x: int in range(6, 20):
		C.wall(d, Vector2i(x, 8))
	var hidden: HereticSim = a.spawn_heretic(C.feet(Vector2i(14, 6)), HereticSim.HOUND)
	a.hit_heretic(lead, 999)
	check_eq(hidden.stun_ticks, 0, "one behind a wall does not see it")
	check(near.stun_ticks == 180 and far.stun_ticks == 0, "the leader killed, those near cower for three seconds")


func _check_bloated() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = _elite(a, Vector2i(12, 10), HereticSim.BLOATED)
	var ps: Array[Player] = [_player(d, h.pos + Vector2(120, 0))]
	a.hit_heretic(h, 999)
	K.ticks(a, ps, 10)
	check_eq(_warned(a, h), 3, "three circles while it swells")
	K.ticks(a, ps, 30)
	check(a.pools.size() == 3 and a.pools[0].radius == h.trick_num("pool_px"), "three small pools (%d)" % a.pools.size())


## By a wall: only where one can stand, warned of as they lie.
func _check_bloated_by_wall() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for y: int in range(5, 15):
		C.wall(d, Vector2i(13, y))
		C.wall(d, Vector2i(14, y))
	for i: int in 5:
		var a: Arena = K.kind_arena(d)
		a.next_id = i + 1
		var h: HereticSim = _elite(a, Vector2i(12, 10), HereticSim.BLOATED)
		var ps: Array[Player] = [_player(d, h.pos + Vector2(-120, 0))]
		a.hit_heretic(h, 999)
		K.ticks(a, ps, 10)
		var warned: int = _warned(a, h)
		K.ticks(a, ps, 30)
		check(a.pools.size() == warned and not a.pools.is_empty() and a.pools.all(func(p: Arena.Fire) -> bool: return Movement.can_stand(d, p.pos)), "by a wall: %d pools, all on ground" % a.pools.size())


## Written and read again (the world file's own bytes): each elite has the trick it had.
func _check_saved() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var a: Arena = K.game_arena(d, K.pinned("day"))
	a.tricks_on = true
	var at: Vector2 = DungeonGen.arrival_point(d)
	var had: Dictionary[int, bool] = {}
	for i: int in 24:
		var kinds: Array[StringName] = Config.HERETIC_KINDS.keys()
		var h: HereticSim = a.spawn_heretic(at, kinds[i % kinds.size()], true)
		had[h.id] = h.trick
	var saved: WorldSave.Saved = WorldSave.Saved.new()
	saved.maps[Config.MAP_DUNGEON] = d
	check_eq(WorldSave._read_arena(WorldSave._arena_bytes(a), Config.MAP_DUNGEON, saved, WorldSave.FORMAT_VERSION), "", "the arena's bytes read again")
	var b: Arena = K.game_arena(d, K.pinned("day"))
	b.tricks_on = true
	WorldSave.apply_arena(b, saved.arenas[Config.MAP_DUNGEON])
	check(b.heretics.size() == had.size() and had.values().has(true) and had.values().has(false), "all of them back, some with the other trick")
	for h: HereticSim in b.heretics:
		check(h.trick == had[h.id], "elite %d has the trick it had" % h.id)


func _check_flag() -> void:
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--test-heretic-kind=knife:elite:1,priest:elite:0:poison"]))
	var a: Arena = K.kind_arena(C.open_world(Vector2i(20, 20)))
	WorldRules.put_test_heretics(a, [Vector2i(5, 5), Vector2i(7, 5)] as Array[Vector2i], o)
	check(o.errors.is_empty() and a.heretics[0].trick and not a.heretics[1].trick and a.heretics[1].poisoned(), "--test-heretic-kind picks the trick")
	check(not CliOptions.parse(PackedStringArray(["--test-heretic-kind=knife:elite:2"])).errors.is_empty(), "there is no third")


func _check_root() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var ground: Vector2i = Vector2i(16, 10)
	var h: HereticSim = _elite(a, Vector2i(12, 10), HereticSim.ROOT)
	var from: Vector2 = h.pos
	var ps: Array[Player] = [_player(d, h.pos + Vector2(0, 100))]
	a.spawn_cells = [ground] as Array[Vector2i]
	a.hit_heretic(h, h.max_hp() / 2)
	check_eq(h.sink_in, 0, "no corrupted ground near: it stays")
	d.set_value(WorldData.Layer.CORRUPTION, ground, 1)
	a.hit_heretic(h, 1)
	K.ticks(a, ps, 10)
	check(h.sink_in > 0 and _warned(a, h) == 1 and h.pos == from, "brought low it sinks, a circle where it will come up")
	d.set_value(WorldData.Layer.CORRUPTION, ground, 0)
	K.ticks(a, ps, 60)
	check(h.sink_in == 0 and h.pos == from and K.stat(a, "sinks_stopped") == 1, "purified meanwhile: it stays")
	d.set_value(WorldData.Layer.CORRUPTION, ground, 1)
	h.hp = h.max_hp() / 3
	a.hit_heretic(h, 1)
	K.ticks(a, ps, 62)
	check(Aim.feet_cell(h.pos) == ground and h.home == h.pos and h.alive(), "else it comes up there")
	h.hp = 5
	a.hit_heretic(h, 1)
	check_eq(h.sink_in, 0, "twice at most")


func _check_name() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + OS.get_user_data_dir().path_join("test_tricks"), "--test-no-spawns"]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	var a: Arena = main.arenas[main.current_map]
	check(a.tricks_on, "the solo game has the tricks")
	var h: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(40, 0), HereticSim.CROSSBOW, true)
	main._physics_process(1.0 / 60.0)
	main._physics_process(1.0 / 60.0)
	var node: Heretic = main._combat_view_of(main.current_map).heretics[h.id]
	check(node.trick_name != null and node.trick_name.visible and node.trick_name.text == NamesKo.trick(h), "near, its trick's name is over its head")
	h.poison_damage = 1
	h.poison_ticks = 600
	h.poison_timer = 60
	main._physics_process(1.0 / 60.0)
	main._physics_process(1.0 / 60.0)
	var name_bottom: float = node.trick_name.position.y + HeadName.TOP_Y + UiText.LINE
	check(not node.marks.shown.is_empty() and name_bottom <= node.bar_y() - 2 - EffectMarks.FABLE_SIZE, "poisoned: the name over the marks, not in them")
	var other: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(-50, 0), HereticSim.CROSSBOW, true)
	main._physics_process(1.0 / 60.0)
	main._physics_process(1.0 / 60.0)
	var second: Heretic = main._combat_view_of(main.current_map).heretics[other.id]
	check(node.trick_name.visible and (second.trick_name == null or not second.trick_name.visible), "two of them near: the nearer one's name alone")
	other.pos = main.player.sim_position + Vector2(-30, 0)
	main._physics_process(1.0 / 60.0)
	check(node.trick_name.visible, "a little nearer: the name stays where it is")
	other.pos = main.player.sim_position + Vector2(-20, 0)
	main._physics_process(1.0 / 60.0)
	check(second.trick_name != null and second.trick_name.visible and not node.trick_name.visible, "much nearer: it goes over")
	a.heretics.erase(other)
	main.player.teleport(h.pos + Vector2(0, 126))
	main._physics_process(1.0 / 60.0)
	check(node.trick_name.visible, "a crossbow's is there before it can shoot")
	main.player.teleport(main.player.sim_position + Vector2(0, 160))
	main._physics_process(1.0 / 60.0)
	check(not node.trick_name.visible, "farther off it is not")
	main.get_parent().remove_child(main)
	main.free()
