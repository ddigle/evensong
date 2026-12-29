extends "res://tests/base_test.gd"
## docs/design/combat.md "시프", key 3 (Config.THIEF_CHOICES): only with --test-choice and in no list a save or a message is made of; his shadow's five
## cuts (whom, in what order, how deep, what he does meanwhile) and the husk that takes one blow for him.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const B := preload("res://tests/test_boss.gd")
const TICK: float = 1.0 / 60.0
const KEY: int = Skills.Slot.CHOICE
const HERE: Vector2 = Vector2(320, 160)

var _nodes: Array[Node] = []


func run() -> Array[String]:
	ItemDB.set_trial(true)
	_check_rows()
	_check_chain()
	_check_two()
	_check_links()
	_check_first()
	_check_nobody()
	_check_dead_before()
	_check_gear()
	_check_held()
	_check_struck_early()
	_check_leader()
	_check_husk()
	_check_what_peels()
	_check_husk_ends()
	_check_flinch()
	_check_bolt()
	_check_charge()
	await _check_game()
	for n: Node in _nodes:
		n.free()
	ItemDB.set_trial(false)
	return failures


func _one(a: Arena, at: Vector2, pick: StringName, landed: Array[Skills.Landed] = []) -> Player:
	var p: Player = Player.new()
	p.setup(a.data, Thief.ID, at)
	p.skills_on = true
	p.gear_on = true
	p.inventory.add(Config.THIEF_WEAPON, 1)
	p.inventory.select(0)
	p.skills.choice = pick
	p.arena_provider = func() -> Arena: return a
	p.action_impact.connect(func(i: StringName, _an: int, _c: Vector2i) -> void:
		if Skills.is_skill(i):
			landed.append(Skills.land(p, i, a, [p] as Array[Player])))
	_nodes.append(p)
	return p


static func _arena(d: WorldData = null) -> Arena:
	return K.kind_arena(d if d != null else C.open_world(Vector2i(60, 30)))


## One that stands there and does nothing.
static func _foe(a: Arena, at: Vector2, hp: int = 1000) -> HereticSim:
	var h: HereticSim = a.spawn_heretic(at)
	h.hp = hp
	h.stun_ticks = 100000
	return h


static func _tick(a: Arena, p: Player, mouse: Vector2, slot: int = -1, dash: bool = false, way: Vector2i = Vector2i.ZERO) -> void:
	p.begin_tick()
	p.tick_controls(way, mouse, true, false, false, TICK, dash, false, slot >= 0, slot)
	a.step([p] as Array[Player])


static func _over(h: HereticSim) -> Vector2:
	return Combat.body_centre(h.pos)


## What each of `foes` lost, tick by tick, from the press on: rows of [tick, which, how much].
static func _cuts(a: Arena, p: Player, mouse: Vector2, foes: Array[HereticSim], ticks: int = 90) -> Array[Array]:
	var out: Array[Array] = []
	for t: int in ticks:
		var had: Array = foes.map(func(h: HereticSim) -> int: return h.hp)
		_tick(a, p, mouse, KEY if t == 0 else -1)
		for i: int in foes.size():
			var was: int = had[i]
			if foes[i].hp < was:
				out.append([t, i, was - foes[i].hp])
	return out


func _check_rows() -> void:
	check_eq(Skills.choices(Thief.ID), [Thief.CHAIN, Thief.HUSK] as Array[StringName], "which two, the first first")
	for id: StringName in Config.THIEF_CHOICES:
		check(not Config.CHOICE_ROWS.has(id) and not Config.SKILLS.has(id) and not Skills.ALL.has(id) and Skills.choice_code(id) == 0, "%s: on no wire" % id)
		check(Skills.is_choice(id) and not Skills.at_point(id) and not ChoiceCasts.runs(id), "%s: neither on a point nor along a line" % id)
		check_eq(Skills.choice_numbered(Thief.ID, Skills.num_i(id, "number")), id, "%s: its number" % id)
		check(SkillIcons.texture_for(id) != null and NamesKo.skill(id) != String(id), "%s: a picture and a name" % id)
		var pace: int = maxi(Skills.num_i(id, "pace"), 1)
		check(Skills.impact_tick(id) % pace == 0 and Player.action_ticks(Skills.anim(id)) % pace == 0, "%s: its pace steps on the tick that lands" % id)
		var shows: Array = ThiefArt.PLAYS[id]
		check_eq(shows.size(), RigData.frame_count(Skills.anim(id)), "%s: a picture for every frame" % id)
		var a: Arena = _arena()
		var p: Player = _one(a, HERE, id)
		var said: String = str(InfoCard.of_skill(Thief.ID, KEY, null, p).blocks)
		check(not said.contains("{") and not said.contains("<null>"), "%s: its card: %s" % [id, said])
	check(str(InfoCard.of_skill(Thief.ID, KEY, null, _one(_arena(), HERE, Thief.CHAIN)).blocks).contains("6~14"), "the chain's card says from what to what")
	check(SkillAim.has_place(Thief.CHAIN) and not SkillAim.has_place(Thief.HUSK), "held back with the aim on, only the chain has places to show")


## Five in a row: the one at the mouse first, then ever the next, each deeper, 5 of the run for each.
func _check_chain() -> void:
	var a: Arena = _arena()
	var landed: Array[Skills.Landed] = []
	var p: Player = _one(a, HERE, Thief.CHAIN, landed)
	var foes: Array[HereticSim] = []
	for i: int in 7:
		foes.append(_foe(a, HERE + Vector2(-60 + i * 30, 24)))
	var at: Vector2 = p.sim_position
	var got: Array[Array] = _cuts(a, p, _over(foes[0]), foes)
	check_eq(got.map(func(r: Array) -> Array: return [r[1], r[2]]), [[0, 6], [1, 8], [2, 10], [3, 12], [4, 14]], "five of the seven, one after the other, each deeper")
	var whens: Array = got.map(func(r: Array) -> int: return r[0])
	check(whens == range(whens[0], whens[0] + 5 * 8, 8), "one every 8 ticks: %s" % [whens])
	check(p.sim_position == at and p.skills.resource == 5 * Config.THIEF_RUN_PER_BLADE, "he stands where he stood, and the run is %d" % p.skills.resource)
	check(landed.size() == 1 and landed[0].ok() and p.skills.cooldown(KEY) == 20 * 60 - (90 - 1 - Skills.impact_tick(Thief.CHAIN)), "it rests from the tick it goes")
	check(p.skills.cooldown(0) == 0 and p.skills.cooldown(3) == 0, "and no other key does")


## With two there it ends with two: nobody is cut twice.
func _check_two() -> void:
	var a: Arena = _arena()
	var p: Player = _one(a, HERE, Thief.CHAIN)
	var foes: Array[HereticSim] = [_foe(a, HERE + Vector2(30, 0)), _foe(a, HERE + Vector2(50, 0))]
	check_eq(_cuts(a, p, _over(foes[0]), foes).map(func(r: Array) -> Array: return [r[1], r[2]]), [[0, 6], [1, 8]], "two foes, two cuts")


## The next is within three tiles of the last and in its sight; the first within five of him and in his.
func _check_links() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 30))
	var a: Arena = _arena(d)
	var p: Player = _one(a, HERE, Thief.CHAIN)
	var near: HereticSim = _foe(a, HERE + Vector2(40, 0))
	_foe(a, near.pos + Vector2(49, 0))
	check_eq(Thief.chain(a, p, _over(near)), [near] as Array[Object], "49 px on: too far")
	a.heretics[1].pos = near.pos + Vector2(48, 0)
	check_eq(Thief.chain(a, p, _over(near)).size(), 2, "48: not, though that is more than five tiles from him")
	C.wall(d, Vector2i(24, 9))
	C.wall(d, Vector2i(24, 10))
	check_eq(Thief.chain(a, p, _over(near)).size(), 1, "with a wall between those two it ends there")
	check(Thief.chain(a, p, _over(a.heretics[1])) == ([near] as Array[Object]), "nor can the one past the wall be the first")
	near.pos = HERE + Vector2(-81, 0)
	check(Thief.chain(a, p, _over(near)).is_empty(), "81 px from him nobody is")


## The one he pressed for is the first, though another is nearer the mouse when the cuts begin.
func _check_first() -> void:
	var a: Arena = _arena()
	var p: Player = _one(a, HERE, Thief.CHAIN)
	var foes: Array[HereticSim] = [_foe(a, HERE + Vector2(30, 0)), _foe(a, HERE + Vector2(0, 40))]
	var mouse: Vector2 = _over(foes[1])
	_tick(a, p, mouse, KEY)
	foes[1].pos = HERE + Vector2(-30, 30)
	foes[0].pos = HERE + Vector2(0, 40)
	var got: Array[Array] = _cuts(a, p, mouse, foes, 60)
	check_eq(got.map(func(r: Array) -> int: return r[1]), [1, 0], "whom he pressed for, then the other")


## Nobody near, or only a beast: refused, nothing begins. Gone before it goes: nothing is spent.
func _check_nobody() -> void:
	var a: Arena = _arena()
	var landed: Array[Skills.Landed] = []
	var p: Player = _one(a, HERE, Thief.CHAIN, landed)
	a.herd = Creatures.new()
	a.herd.setup(a.data, 1, false)
	a.herd.spawn(&"deer", HERE + Vector2(20, 0))
	_tick(a, p, HERE + Vector2(20, -8), KEY)
	check(p.action_anim < 0 and p.skills.refused_slot == KEY and p.skills.refused_why == Skills.WHY_NONE_IN_REACH, "a deer is no foe: %s" % p.skills.refused_why)
	var h: HereticSim = _foe(a, HERE + Vector2(20, 0))
	_tick(a, p, _over(h), KEY)
	check(p.action_skill == Thief.CHAIN, "with one there it begins")
	a.hit_heretic(h, h.hp, 0)
	for i: int in 60:
		_tick(a, p, _over(h))
	check(landed.size() == 1 and landed[0].why == Skills.WHY_NONE_IN_REACH and p.skills.cooldown(KEY) == 0 and a.casts.list.is_empty(), "dead before it goes: nothing spent (%s)" % [landed.map(func(r: Skills.Landed) -> String: return r.why)])


## One that dies before its turn is passed over: nobody takes its place, and the next cut is as deep as it was to be.
func _check_dead_before() -> void:
	var a: Arena = _arena()
	var p: Player = _one(a, HERE, Thief.CHAIN)
	var foes: Array[HereticSim] = []
	for i: int in 3:
		foes.append(_foe(a, HERE + Vector2(20 + i * 30, 0)))
	_tick(a, p, _over(foes[0]), KEY)
	for i: int in 8:
		_tick(a, p, _over(foes[0]))
	check(a.casts.list.size() == 1 and a.casts.list[0].done == 0, "his shadow is on its way")
	a.hit_heretic(foes[1], foes[1].hp, 0)
	var walked: Vector2 = foes[2].pos + Vector2(60, 0)
	foes[2].pos = walked
	check_eq(_cuts(a, p, HERE, foes, 60).map(func(r: Array) -> Array: return [r[1], r[2]]), [[0, 6], [2, 10]], "the second is passed over, the third found where it went")
	check_eq(p.skills.resource, 2 * Config.THIEF_RUN_PER_BLADE, "the run for two")


## The best blade in his bag counts, once worn a cast; his run does not.
func _check_gear() -> void:
	var a: Arena = _arena()
	var p: Player = _one(a, HERE, Thief.CHAIN)
	p.inventory.add(&"dagger_t2", 1)
	p.skills.resource = 100
	check_eq(Thief.chain_blows(p), PackedInt32Array([12, 16, 20, 24, 28]), "twice as deep with silver, whatever the run")
	var h: HereticSim = _foe(a, HERE + Vector2(20, 0))
	var silver: ItemStack = p.inventory.stack_at(1)
	var whole: int = silver.durability
	_cuts(a, p, _over(h), [h] as Array[HereticSim], 60)
	check(1000 - h.hp == 12 and whole - silver.durability == Config.GEAR_WEAR_PER_ATTACK, "and it wears as by one blow")


## From the first cut on nothing lands on him and no dash gets him off; two are over sooner than five.
func _check_held() -> void:
	var held: Array[int] = []
	for many: int in [2, 5]:
		var a: Arena = _arena()
		var p: Player = _one(a, HERE, Thief.CHAIN)
		for i: int in many:
			_foe(a, HERE + Vector2(20 + i * 20, 0))
		var at: Vector2 = p.sim_position
		_tick(a, p, HERE + Vector2(20, -8), KEY)
		var t: int = 1
		var open: int = 0
		while p.mid_action() and t < 100:
			if a.casts.list.is_empty() or a.casts.list[0].done == 0:
				open += 1
			else:
				check(p.vitals.invulnerable() and p.take_hit(10, true, false, Element.Hit.BLOW) == 0, "tick %d of %d cuts: nothing lands on him" % [t, many])
			_tick(a, p, HERE + Vector2(20, -8), -1, t > Skills.impact_tick(Thief.CHAIN), Vector2i(1, 0))
			t += 1
		check(p.sim_position == at, "his feet are where they were")
		check(a.casts.list[0].done == many, "%d cuts, all through when he is free" % many)
		check(open <= 13, "open to blows for the first %d ticks only" % open)
		held.append(t)
		for i: int in 3:
			_tick(a, p, HERE + Vector2(20, -8), -1, true, Vector2i(1, 0))
		check(p.vitals.dashing(), "then he can dash")
	check(held[0] in range(36, 40) and held[1] in range(44, 50), "how long he stands: %s" % [held])


## Struck before it goes, nothing is spent.
func _check_struck_early() -> void:
	var a: Arena = _arena()
	var p: Player = _one(a, HERE, Thief.CHAIN)
	var h: HereticSim = _foe(a, HERE + Vector2(20, 0))
	_tick(a, p, _over(h), KEY)
	_tick(a, p, _over(h))
	p.take_hit(10, true, false, Element.Hit.BLOW)
	for i: int in 60:
		_tick(a, p, _over(h))
	check(h.hp == 1000 and p.skills.cooldown(KEY) == 0 and p.skills.refused_why == Skills.WHY_CUT, "cut off, and it says so")


## A leader is cut as any other, and farther off, as wide as it is; no foe can be reached from behind it that is not near it.
func _check_leader() -> void:
	var d: WorldData = B.open_dungeon()
	var a: Arena = B.fight_on(d, B.test_room())
	var boss: BossSim = a.boss.sim
	var p: Player = _one(a, boss.pos + Vector2(0, 40), Thief.CHAIN)
	var had: int = boss.hp
	check_eq(Thief.chain(a, p, boss.pos), [boss] as Array[Object], "it is the first")
	for i: int in 40:
		_tick(a, p, boss.pos, KEY if i == 0 else -1)
	check_eq(had - boss.hp, 6, "one cut")


# --- the husk -------------------------------------------------------------------------------------------------------------------------------

## With the husk just put on, a run of 60.
func _husked(a: Arena, at: Vector2 = HERE) -> Player:
	var p: Player = _one(a, at, Thief.HUSK)
	p.skills.resource = 60
	_tick(a, p, at + Vector2(40, 0), KEY)
	while p.skills.husk == 0 and p.action_anim >= 0:
		_tick(a, p, at + Vector2(40, 0))
	return p


## A fifth of a second on, one blow of a foe's does nothing to him, then the next does.
func _check_husk() -> void:
	var a: Arena = _arena()
	var p: Player = _one(a, HERE, Thief.HUSK)
	_tick(a, p, HERE + Vector2(40, 0), KEY)
	var t: int = 1
	while p.skills.husk == 0 and t < 60:
		_tick(a, p, HERE + Vector2(40, 0))
		t += 1
	check(t in range(12, 15), "it is on after %d ticks" % t)
	check(p.skills.husk == 2 * 60 and p.skills.cooldown(KEY) == 25 * 60, "for two seconds")
	while p.mid_action():
		_tick(a, p, HERE + Vector2(40, 0))
		t += 1
	check(t < 20, "his hands are free after %d" % t)
	p.skills.resource = 60
	p.gear_on = true
	p.inventory.armor = ItemStack.new(&"armor_t1", 1, 0)
	var whole: int = p.inventory.armor.durability
	var told: Array[int] = []
	p.hurt.connect(func(much: int, _down: bool) -> void: told.append(much))
	var blows: int = p.blows_taken
	check_eq(p.take_hit(30, true, false, Element.Hit.BLOW), PlayerSim.SHED, "it says so")
	check(p.vitals.hp == Config.PLAYER_HP_MAX and p.skills.resource == 60 and not p.vitals.staggered() and p.vitals.flash_ticks == 0, "nothing of it reaches him, and his run goes on")
	check(told.is_empty() and p.blows_taken == blows and p.inventory.armor.durability == whole, "no blow was taken: not told, not counted, no armour worn")
	check(p.skills.husk == 0 and p.skills.sheds == 1 and p.skills.breaks == 0, "the husk is gone, for one blow")
	check_eq(p.take_hit(30, true, false, Element.Hit.BLOW), 0, "what comes with it (the other knives of a volley) does not land either")
	for i: int in Config.HURT_INVULN_TICKS + 1:
		_tick(a, p, HERE + Vector2(40, 0))
	check(p.take_hit(10, true, false, Element.Hit.BLOW) & PlayerSim.HURT != 0 and p.skills.resource == 0, "half a second on, the next one does")


## The ground's fire, a pool and poison pass it by, as does a blow he dashes through; a stone that falls on him does not.
func _check_what_peels() -> void:
	var a: Arena = _arena()
	var p: Player = _husked(a)
	Arena.pulsing = true
	check(p.take_hit(2, true, true) & PlayerSim.HURT != 0 and p.skills.husk > 0, "a pool")
	p.vitals.invuln_ticks = 0
	check(p.take_hit(2, true) & PlayerSim.HURT != 0 and p.skills.husk > 0, "a fire under him")
	Arena.pulsing = false
	check(p.skills.resource == 60, "and his run stands: they never break it")
	p.vitals.invuln_ticks = 5
	check(p.take_hit(10, true, false, Element.Hit.BLOW) == 0 and p.skills.husk > 0, "one that would not have landed")
	p.vitals.invuln_ticks = 0
	check(p.take_hit(Config.PLAYER_HP_MAX) & PlayerSim.DOWNED != 0, "what no foe does (--test-down) is not kept off")
	_tick(a, p, HERE)
	check_eq(p.skills.husk, 0, "and who is down has none")
	var q: Player = _husked(_arena())
	check_eq(q.take_hit(10, true, false, Element.Hit.NONE), PlayerSim.SHED, "a falling stone")


## With nobody to strike him it is over by itself, and no blow is counted.
func _check_husk_ends() -> void:
	var a: Arena = _arena()
	var p: Player = _husked(a)
	for i: int in 2 * 60 - 1:
		_tick(a, p, HERE + Vector2(40, 0))
	check(p.skills.husk == 1, "to the last tick of two seconds")
	_tick(a, p, HERE + Vector2(40, 0))
	check(p.skills.husk == 0 and p.skills.sheds == 0, "over, with none taken")
	check(p.take_hit(10, true, false, Element.Hit.BLOW) & PlayerSim.HURT != 0, "the next blow lands")


## In the game's own order: a knife comes down on the husk, he who swung it and his neighbour start back, one farther off does not, a leader never.
func _check_flinch() -> void:
	var a: Arena = _arena()
	var p: Player = _husked(a)
	var by: HereticSim = a.spawn_heretic(HERE + Vector2(16, 0))
	var beside: HereticSim = a.spawn_heretic(HERE + Vector2(0, 39))
	var far: HereticSim = a.spawn_heretic(HERE + Vector2(0, -41))
	for h: HereticSim in [by, beside, far] as Array[HereticSim]:
		h.stun_ticks = 0
	by.state = HereticSim.State.ATTACK
	by.state_ticks = Config.HERETIC_TELEGRAPH_TICKS - 1
	by.attack_dir = Vector2.LEFT
	by.has_target = true
	var spots: Array[Vector2] = [beside.pos, far.pos]
	var t: int = 0
	while p.skills.sheds == 0 and t < 40:
		beside.pos = spots[0]
		far.pos = spots[1]
		beside.state = HereticSim.State.IDLE
		far.state = HereticSim.State.IDLE
		_tick(a, p, HERE + Vector2(40, 0))
		t += 1
	check(p.skills.sheds == 1 and p.vitals.hp == Config.PLAYER_HP_MAX, "the knife came down on it (%d ticks)" % t)
	beside.pos = spots[0]
	far.pos = spots[1]
	_tick(a, p, HERE + Vector2(40, 0))
	check(by.stun_ticks >= 18 and beside.stun_ticks >= 18, "both start back: %d, %d" % [by.stun_ticks, beside.stun_ticks])
	check(far.stun_ticks == 0, "not the one past two and a half tiles")
	check(not p.skills.shed_due, "once")


## A bolt goes no farther than the husk, and the foes round him start back from that too.
func _check_bolt() -> void:
	var a: Arena = _arena()
	var p: Player = _husked(a)
	var b: BossFight.Bolt = BossFight.Bolt.new()
	b.pos = Combat.body_point(HERE) + Vector2(30, 0)
	b.origin = b.pos
	b.dir = Vector2.LEFT
	b.speed = 180.0
	b.damage = 20
	b.left = 60
	for i: int in 30:
		if not b.done:
			a._step_bolt(b, [p] as Array[Player])
	check(b.done and b.stopped_by == "player" and p.skills.sheds == 1 and p.vitals.hp == Config.PLAYER_HP_MAX, "stopped by %s" % b.stopped_by)


## Nor does a flagellant's charge: it ends on the husk as it does on him, and does not run through.
func _check_charge() -> void:
	for husked: bool in [true, false]:
		var a: Arena = _arena()
		var p: Player = _husked(a)
		if not husked:
			p.skills.husk = 0
		var h: HereticSim = a.spawn_heretic(HERE + Vector2(40, 0), HereticSim.FLAGELLANT)
		h.stun_ticks = 0
		h.has_target = true
		h.state = HereticSim.State.ATTACK
		h.state_ticks = h.telegraph()
		h.attack_dir = Vector2.LEFT
		var ran: int = 0
		while h.state == HereticSim.State.ATTACK and ran < 60:
			a.step([p] as Array[Player])
			ran += 1
		check(h.pos.x > HERE.x and ran < 60, "husk %s: it ends before him (%s after %d)" % [husked, h.pos - HERE, ran])
		check(p.skills.sheds == int(husked) and (p.vitals.hp == Config.PLAYER_HP_MAX) == husked, "struck: %d, hp %d" % [p.skills.sheds, p.vitals.hp])
		check(a.stat("player_hits_dodged") == 0 and a.stat("charge_hits") == int(not husked), "and it was not dodged")


# --- the game -------------------------------------------------------------------------------------------------------------------------------

## With --test-thief alone key 3 is locked. With --test-choice too the first is in it, he can change it at the altar, and the world keeps nothing of that.
func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--test-thief", "--test-choice"]))
	check(main.save_flags.errors.is_empty(), "the two flags go together: %s" % [main.save_flags.errors])
	add_node(main)
	main.set_physics_process(false)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	p.skills.choice = &""
	main._fill_choice(p)
	check(not main.keep_choice(p, Thief.HUSK) and p.skills.choice.is_empty(), "without the second flag nothing goes in")
	check_eq(Skills.refusal(p, KEY), Skills.WHY_LOCKED, "and the key is locked")
	main.choice_on = true
	main._fill_choice(p)
	check_eq(p.skills.choice, Thief.CHAIN, "with it the first is in")
	var col: Collection = main.world_collection()
	var was: PackedByteArray = col.chosen()
	var revision: int = col.revision
	check(main.keep_choice(p, Thief.HUSK) and p.skills.choice == Thief.HUSK, "he takes the other: %s" % p.skills.choice)
	main._fill_choice(p)
	check_eq(p.skills.choice, Thief.HUSK, "and keeps it")
	check(main.keep_choice(p, Thief.CHAIN) and p.skills.choice == Thief.CHAIN, "and back")
	check(not main.keep_choice(p, Skills.JUDGEMENT) and p.skills.choice == Thief.CHAIN, "none of another class's")
	check(col.chosen() == was and col.revision == revision and main.saves == null and not main.save_writes, "the world knows nothing of it")
	main.hud.choice.open_for(p)
	check_eq(main.hud.choice.ids, [Thief.CHAIN, Thief.HUSK] as Array[StringName], "both stand in the panel")
	main.hud.choice.queue_redraw()
	await await_frames(2)
	main.hud.choice.visible = false
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	a.spawning = false
	p.teleport(main.world.data.altar_center_px() + Vector2(0, Config.safe_radius_px() + 40.0))
	p.action_skill = Thief.CHAIN
	p.action_skill_slot = KEY
	main.skill_impact(p, Thief.CHAIN)
	check(p.skills.refused_slot == KEY and p.skills.refused_why == Skills.WHY_NONE_IN_REACH, "nobody there: the key says so")
	p.skills.husk = 60
	main.hud.canvas.queue_redraw()
	await await_frames(2)
	await _check_seen(main)


## Headless there is no picture to look at: that each thing is there when it should be, stands where it should, and leaves nothing behind.
func _check_seen(main: Main) -> void:
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(2)
	var p: Player = main.player
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	var casts: Casts3D = view.casts
	p.skills.husk = 0
	p.action_skill = &""
	casts.husk(p, p.sim_position, a)
	casts.follow(a, true, 0.016)
	var had: int = casts.get_child_count()
	var foes: Array[HereticSim] = [_foe(a, p.sim_position + Vector2(40, 0)), _foe(a, p.sim_position + Vector2(60, 30)), _foe(a, p.sim_position + Vector2(20, 30))]
	p.action_target = _over(foes[0])
	SkillAim.on = true
	p.skills.choice = Thief.CHAIN
	p.skills.cooldowns[KEY] = 0
	p.aim.slot = KEY
	casts.show_aim(p, a, _over(foes[0]))
	var lit: Array[MeshInstance3D] = casts._aims.filter(func(n: MeshInstance3D) -> bool: return n.visible)
	check(lit.size() == 3 and lit[0].scale.x < lit[1].scale.x and lit[1].scale.x < lit[2].scale.x, "held back with the aim on: a light under each of the three, each larger (%d)" % lit.size())
	p.aim.slot = -1
	SkillAim.on = false
	casts.show_aim(p, a, Vector2.ZERO)
	had = casts.get_child_count()
	var r: Skills.Landed = Skills.Landed.new()
	check(Thief.land(p, Thief.CHAIN, a, r), "setup: it goes")
	var c: ChoiceCasts.Cast = r.cast
	casts.follow(a, true, 0.016)
	var s: CastFx.Show = casts._shows[c.id]
	check(s.yoke != null and s.yoke.get_child_count() >= 1 and s.yoke.position.distance_to(casts.over(c.from)) < 0.3, "his shadow leaves him")
	var last_at: Vector3 = s.yoke.position
	var near_: Array[float] = []
	for i: int in c.lands_at(c.spots.size() - 1):
		a.casts.step()
		casts.follow(a, true, 0.016)
		if s.yoke != null:
			last_at = s.yoke.position
		if c.done > near_.size():
			near_.append(casts.over(c.spots[c.done - 1]).distance_to(last_at) / CastFx.PX)
	check(s.done == 3 and near_.size() == 3 and near_.all(func(d: float) -> bool: return d < 40.0), "beside each foe as it is cut: %s" % [near_])
	check(s.yoke == null, "after the last it runs no more")
	a.casts.clear()
	casts.follow(a, true, 0.016)
	check(casts._shows.is_empty() and casts.get_child_count() <= had + 1, "and nothing of it stays")
	for f: HereticSim in foes:
		a.heretics.erase(f)
	# the husk: on, struck, and run out
	for struck: bool in [true, false]:
		p.skills.husk = 60
		casts.husk(p, p.sim_position, a)
		var skin: Node3D = casts._husk
		check(skin != null and skin.get_child_count() >= 2 and skin.position.distance_to(casts.over(p.sim_position)) < 0.2, "it is round him, all his layers")
		check(skin.position.z < casts.over(p.sim_position).z and skin.scale.x > 1.0, "behind him and larger: a rim")
		casts.husk(p, p.sim_position + Vector2(5, 0), a)
		check(casts._husk == skin and skin.position.distance_to(casts.over(p.sim_position + Vector2(5, 0))) < 0.2, "it goes with him")
		p.skills.husk = 0
		if struck:
			p.skills.sheds += 1
		casts.husk(p, p.sim_position, a)
		check(casts._husk == null and skin.position.z > casts.over(p.sim_position).z, "over: it is before him now, on its own (struck: %s)" % struck)
		main.hud.skills_key()
		check((main.hud._husk_struck_until > Time.get_ticks_msec()) == struck, "and his bar knows which")
		main.hud._husk_struck_until = 0
