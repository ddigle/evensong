extends "res://tests/base_test.gd"
## A boss minds another besides the one it strikes (Config.BOSS_ASIDE, docs/design/foes.md): alone nothing is other than it was, byte for byte; with more there a
## circle comes up under one of the others during a blow aimed at one, from phase 2 on, goes off well after the blow, and goes round among them; never under
## who lifts a friend, nor while a taunt holds the boss, nor beside an attack that has circles for all.

const B := preload("res://tests/test_boss.gd")
const S := preload("res://tests/test_boss2.gd")
const CLEAVE: int = BossSim.Attack.CLEAVE
const VOLLEY: int = BossSim.Attack.VOLLEY
const BURN: int = BossSim.Attack.BURN
const SCATTER: int = BossSim.Attack.SCATTER
const CROSS: int = BossSim.Attack.CROSS
const SLAM: int = BossSim.Attack.SLAM
## A whole logged fight of one player with each boss (solo_trace), taken on main acc33b11, before any of this. The leader's again for ● R124 (1000 HP for 1200,
## its swing 16 for 22; was fc7e8cd8989ea12377e5b3c58d3cb272). The saint's again for Config.SPIT_BURSTS_BLOATED: a root it called spits at him and bursts a bloated one it called
## (with that off it is b20aaaf28737bc1669010a15d6a5a3b6 as before).
const SOLO: Dictionary[StringName, String] = {BossSim.LEADER: "a2b2009bace0a9be43297b5e3d8fcaf3", BossSim.SAINT: "7884a212abde2b851eae914cc7d41284"}

var _nodes: Array[Node] = []


func run() -> Array[String]:
	for who: StringName in SOLO:
		var got: String = solo_trace(who)
		note("%s=%s" % [who, got])
		check_eq(got, SOLO[who], "%s: alone with it the fight is what it was" % who)
	_check_when()
	_check_whom()
	_check_not()
	_check_saint_call()
	_check_wire()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


# --- helpers ---------------------------------------------------------------------------------------------------------------------

func player(a: Arena, class_id: String, off: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(a.data, class_id, B.near_home(a, off))
	p.skills_on = true
	p.potions_on = true
	_nodes.append(p)
	return p


func arena_of(who: StringName) -> Arena:
	return S.saint_on() if who == BossSim.SAINT else B.fight_on(B.open_dungeon(), B.test_room())


## `n` of them round `who`, awake, in its second half (and past the saint's call), each a different way off, the first the nearest.
func party_of(a: Arena, n: int) -> Array[Player]:
	var out: Array[Player] = []
	for i: int in n:
		out.append(player(a, Config.CLASSES[i % Config.CLASSES.size()], Vector2(30.0 + 14.0 * i, 0.0).rotated(TAU * i / n)))
	a.boss.wake(out)
	a.boss.sim.phase = 2
	a.boss.sim.adds_called = true
	return out


## Attack `what` at `at` from its start, `ticks` ticks of it; nobody is hurt for good and nobody moves. Returns the circles that came up.
func struck(a: Arena, what: int, at: Player, party: Array[Player], ticks: int) -> Array[BossFight.Circle]:
	a.boss.circles.clear()
	a.boss.begin_attack(what, at, party)
	var of_it: Array[BossFight.Circle] = a.boss.circles.duplicate()
	var out: Array[BossFight.Circle] = []
	for t: int in ticks:
		for p: Player in party:
			if p.vitals.alive():
				p.vitals.hp = Config.PLAYER_HP_MAX
		a.boss.sim.recover = 9999
		B.run_world(a, party, 1)
		for c: BossFight.Circle in a.boss.circles:
			if not c in out and not c in of_it:
				out.append(c)
	return out


func under(circles: Array[BossFight.Circle], party: Array[Player]) -> Array[int]:
	var out: Array[int] = []
	for c: BossFight.Circle in circles:
		for i: int in party.size():
			if c.pos.distance_to(party[i].sim_position) < 1.0:
				out.append(i)
	return out


## One paladin round the boss for a minute: its first half, its second, what it calls, a reset, a kill. An MD5 of everything it put out.
func solo_trace(who: StringName) -> String:
	var a: Arena = arena_of(who)
	a.data.progress = WorldProgress.new()
	a.logging = true
	var out: PackedByteArray = PackedByteArray()
	var p: Player = player(a, "paladin", Vector2(0, 24))
	for t: int in 3600:
		p.sim_position = a.boss.sim.home + Vector2.from_angle(t / 90.0) * (30.0 + 50.0 * absf(sin(t / 200.0)))
		p.vitals.hp = Config.PLAYER_HP_MAX
		if t % 30 == 0:
			a.boss.hit(7, p.get_instance_id())
		if t == 900:
			a.boss.hit(a.boss.sim.hp / 2 + 40, p.get_instance_id())
		if t == 2700:
			a.boss.reset("trace")
		if t == 3400:
			a.boss.hit(100000, p.get_instance_id())
		for e: EditLog.WorldEdit in a.step([p] as Array[Player]):
			EditLog.apply_to_data(a.data, e)
		if not a.shot_events.is_empty():
			out.append_array(NetProtocol.encode_shots(a.data.map_id, a.shot_events))
			a.shot_events.clear()
		if t % 100 == 0:
			out.append_array((a.boss.describe() + str(a.boss.rng.state) + str(a.heretics.size()) + str(p.vitals.hp)).to_utf8_buffer())
			out.append_array(WorldSave._boss_bytes(a.boss))
	out.append_array("\n".join(a.boss.take_events()).to_utf8_buffer())
	return WorldSnapshot.md5(out).hex_encode()


# --- when ------------------------------------------------------------------------------------------------------------------------

func _check_when() -> void:
	for who: StringName in SOLO:
		var own: int = SCATTER if who == BossSim.SAINT else BURN
		for what: int in ([CROSS, SLAM] if who == BossSim.SAINT else [CLEAVE, VOLLEY]):
			var name: String = BossSim.ATTACK_NAMES[what]
			var a: Arena = arena_of(who)
			var party: Array[Player] = party_of(a, 3)
			var hits: PackedInt32Array = []  # the ticks of the blow, of the circle
			a.boss.begin_attack(what, party[0], party)
			for t: int in 200:
				for p: Player in party:
					p.vitals.hp = Config.PLAYER_HP_MAX
				a.boss.sim.recover = 9999
				var went: int = a.boss.stat("eruptions")
				B.run_world(a, party, 1)
				if a.boss.sim.state == BossSim.State.ATTACK and a.boss.sim.state_ticks == BossSim.strike_tick(what):
					hits.append(t)
				if a.boss.stat("eruptions") > went:
					hits.append(t)
			check(hits.size() == 2 and hits[1] - hits[0] == Config.BOSS_ASIDE["apart_ticks"], "%s: one circle, %d ticks after the blow (%s)" % [name, Config.BOSS_ASIDE["apart_ticks"], hits])
			check_eq(a.boss.stat("asides"), 1, name + ": one of them")
			var got: Array[BossFight.Circle] = struck(a, what, party[0], party, BossSim.attack_length(what))
			check(got.size() == 1 and got[0].radius == BossSim.attack_num(own, "radius_px") and got[0].damage == BossSim.attack_int(own, "damage")
				and got[0].telegraph == BossSim.attack_int(own, "telegraph") and got[0].pool == (own == SCATTER) and not got[0].call, name + ": the boss's own kind")
			a.boss.sim.phase = 1
			check(struck(a, what, party[0], party, BossSim.attack_length(what)).size() == int(Config.BOSS_ASIDE["from_phase"] == 1), name + ": in its first half")
		var b: Arena = arena_of(who)
		var all: Array[Player] = party_of(b, 3)
		check_eq(struck(b, own, all[0], all, 100).size(), 0, "%s: none beside its circles for all" % BossSim.ATTACK_NAMES[own])


# --- under whom ------------------------------------------------------------------------------------------------------------------

func _check_whom() -> void:
	for who: StringName in SOLO:
		var what: int = CROSS if who == BossSim.SAINT else VOLLEY
		var n: int = BossSim.attack_length(what)
		var a: Arena = arena_of(who)
		var party: Array[Player] = party_of(a, 4)
		var turns: Array[int] = []
		for i: int in 6:
			turns.append_array(under(struck(a, what, party[0], party, n), party))
		check_eq(turns, [1, 2, 3, 1, 2, 3] as Array[int], "%s: the others in turn, the nearest first" % who)
		check_eq(under(struck(a, what, party[1], party, n), party), [2] as Array[int], "aimed at the next: the one after him")
		check_eq(under(struck(a, what, party[2], party, n), party), [0] as Array[int], "he who was aimed at so long is not forgotten")
		var alone: Arena = arena_of(who)
		var one: Array[Player] = party_of(alone, 1)
		check_eq(struck(alone, what, one[0], one, n).size(), 0, "alone: none")
		var two: Arena = arena_of(who)
		var pair: Array[Player] = party_of(two, 2)
		check_eq(under(struck(two, what, pair[0], pair, n), pair), [1] as Array[int], "two: the other")
		var many: Arena = arena_of(who)
		var five: Array[Player] = party_of(many, 5)
		check_eq(under(struck(many, what, five[0], five, n), five), [1, 2] as Array[int], "five: under two")
		check_eq(under(struck(many, what, five[0], five, n), five), [3, 4] as Array[int], "and then the other two")


# --- under nobody ----------------------------------------------------------------------------------------------------------------

func _check_not() -> void:
	var n: int = BossSim.attack_length(VOLLEY)
	var a: Arena = arena_of(BossSim.LEADER)
	var party: Array[Player] = party_of(a, 3)
	# 1 is down and 2 lifts him
	party[1].vitals.life = Vitals.Life.DOWN
	party[2].sim_position = party[1].sim_position + Vector2(6, 0)
	party[2].vitals.hp = Config.PLAYER_HP_MAX
	var held: Callable = func() -> int:
		var came: int = 0
		a.boss.circles.clear()
		a.boss.begin_attack(VOLLEY, party[0], party)
		for t: int in n:
			for p: Player in party:
				B.tick(p)
			party[2].reviving = true
			a.boss.sim.recover = 9999
			a.boss.step(party)
			came = maxi(came, a.boss.circles.size())
		return came
	check_eq(held.call(), 0, "one down and the other lifting him: under neither")
	party[2].reviving = false
	check_eq(under(struck(a, VOLLEY, party[0], party, n), party), [2] as Array[int], "his hands free: under him")
	# a taunt
	var b: Arena = arena_of(BossSim.LEADER)
	var three: Array[Player] = party_of(b, 3)
	b.boss.pull(three[0].get_instance_id(), n + 1)
	check_eq(struck(b, VOLLEY, three[0], three, n).size(), 0, "taunted: its whole mind is on him")
	b.boss.sim.taunt_ticks = 0
	check_eq(struck(b, VOLLEY, three[0], three, n).size(), 1, "the taunt over: again")
	# a stun before it
	var c: Arena = arena_of(BossSim.LEADER)
	var some: Array[Player] = party_of(c, 3)
	c.boss.begin_attack(VOLLEY, some[0], some)
	B.run_world(c, some, 1)
	c.boss.force_stun(60)
	c.boss.sim.recover = 9999
	B.run_world(c, some, n)
	check_eq(c.boss.stat("asides"), 0, "stunned out of the blow: no circle either")
	# nobody it knows of
	var d: Arena = arena_of(BossSim.LEADER)
	var far: Array[Player] = party_of(d, 2)
	far[1].sim_position = d.boss.sim.home + Vector2(0, 900)
	check_eq(struck(d, VOLLEY, far[0], far, n).size(), 0, "the other far off: none")
	# a new fight begins afresh
	a.boss.reset("test")
	a.boss.wake(party)
	check(a.boss._minded.is_empty(), "a new fight: it has gone for nobody yet")


## ● R79: at its half the saint's scatter comes first and then its call: till then no other circle.
func _check_saint_call() -> void:
	var a: Arena = arena_of(BossSim.SAINT)
	var party: Array[Player] = party_of(a, 3)
	a.boss.sim.adds_called = false
	check_eq(struck(a, SLAM, party[0], party, BossSim.attack_length(SLAM)).size(), 0, "before its call: none")
	a.boss.sim.adds_called = true
	check_eq(struck(a, SLAM, party[0], party, BossSim.attack_length(SLAM)).size(), 1, "after: one")


## A session's guests are told of it as of the boss's other circles.
func _check_wire() -> void:
	for who: StringName in SOLO:
		var a: Arena = arena_of(who)
		a.logging = true
		var party: Array[Player] = party_of(a, 3)
		a.shot_events.clear()
		var got: Array[BossFight.Circle] = struck(a, CROSS if who == BossSim.SAINT else VOLLEY, party[0], party, 60)
		var told: Array[NetProtocol.ShotEvent] = a.shot_events.filter(func(e: NetProtocol.ShotEvent) -> bool: return e.kind == NetProtocol.ShotEvent.Kind.CIRCLE)
		check(got.size() == 1 and told.size() == 1 and told[0].id == got[0].id and told[0].pos == got[0].pos and told[0].ticks == got[0].telegraph
			and told[0].tick == got[0].born and told[0].radius == got[0].radius, "%s: its circle goes out once (%d)" % [who, told.size()])
