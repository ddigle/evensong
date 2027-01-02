extends "res://tests/base_test.gd"
## docs/design/combat.md "시프" (Thief): the trial alone and never saved, two blades in the time of one blow, only the second of them felt, the run that
## grows with every blade that meets somebody and breaks with a blow, no third blow, and a minute at a dummy on both sides of the miner and the paladin.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const B := preload("res://tests/test_boss.gd")
const TICK: float = 1.0 / 60.0
const MINUTE: int = 3600

var _nodes: Array[Node] = []


func run() -> Array[String]:
	ItemDB.set_trial(true)  # his blades are items of the trial
	_check_flag()
	_check_swing()
	_check_drawn()
	_check_pair()
	_check_beasts()
	_check_damage()
	_check_run()
	_check_broken()
	_check_other_weapon()
	_check_minute()
	_check_stands()
	_check_kit()
	_check_slip()
	_check_slip_places()
	_check_flurry()
	_check_finisher()
	_check_deeds()
	_check_leader()
	_check_dashes()
	_check_words()
	await _check_game()
	for n: Node in _nodes:
		n.free()
	ItemDB.set_trial(false)
	return failures


func _player(d: WorldData, at: Vector2, class_id: String = Thief.ID) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	p.inventory.add(Combat.class_weapon(class_id), 1)
	p.inventory.select(0)
	_nodes.append(p)
	return p


static func _arena(d: WorldData) -> Arena:
	var a: Arena = K.kind_arena(d)
	a.third.on = true
	return a


static func _foe(a: Arena, at: Vector2) -> HereticSim:
	var h: HereticSim = a.spawn_heretic(at)
	h.hp = 100000
	return h


## One blade to the east.
static func _cut(a: Arena, p: Player) -> void:
	a.player_attack(p, Combat.class_weapon(p.class_id()), Combat.aim_code(Vector2.RIGHT))


func _check_flag() -> void:
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--test-thief"]))
	check(o.errors.is_empty() and o.class_id == Thief.ID and o.no_save and not o.wants_title(), "the flag: his class, nothing written, straight into the game")
	for other: String in ["--host", "--join=127.0.0.1", "--title", "--world=a", "--character=a", "--class=miner"]:
		check(not CliOptions.parse(PackedStringArray(["--test-thief", other])).errors.is_empty(), "refused with %s" % other)
	check(not CliOptions.parse(PackedStringArray(["--class=" + Thief.ID])).errors.is_empty(), "nor is he a class to choose")
	check(not Config.CLASSES.has(Thief.ID) and not Config.CLASS_WEAPONS.has(Thief.ID) and not Config.SKILL_KITS.has(Thief.ID) and not NamesKo.CLASSES.has(Thief.ID),
		"in no list that a save, a message or a menu is made of")


## Held down, his swings follow one another in half the sword's time; with another weapon he is as quick as anybody.
func _check_swing() -> void:
	var whole: int = Player.action_ticks(RigData.Anim.SWORD)
	check(whole % Config.THIEF_PACE == 0 and Combat.impact_tick(Config.THIEF_WEAPON) % Config.THIEF_PACE == 0, "his pace steps on the frame that lands and on the last")
	for row: Array in [[Thief.ID, Config.THIEF_WEAPON, whole / Config.THIEF_PACE], [Thief.ID, &"sword", whole], [Thief.ID, &"pickaxe", Player.action_ticks(RigData.Anim.PICKAXE)], ["paladin", &"sword", whole]]:
		var who: String = row[0]
		var item: StringName = row[1]
		var p: Player = _player(C.open_world(), Vector2(160, 160), who)
		p.inventory.slots[0] = ItemStack.new(item, 1, 0)
		var landed: Array[int] = []
		var clock: Array[int] = [0]
		p.action_impact.connect(func(_i: StringName, _a: int, _c: Vector2i) -> void: landed.append(clock[0]))
		for t: int in whole * 5:
			clock[0] = t
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, p.sim_position + Vector2(40, 0), true, false, true, TICK)
		var apart: Array = range(1, landed.size()).map(func(i: int) -> int: return landed[i] - landed[i - 1])
		var every: int = row[2]
		check(landed.size() >= 4 and apart.all(func(n: int) -> bool: return n == every), "%s with a %s: a blow every %d ticks (%s)" % [who, item, every, apart])


## Drawn, the second blade goes back up the way the first came down, and on the tick that lands its arc is another one, turned; where one ends the next
## begins. A paladin's are all the same.
func _check_drawn() -> void:
	for who: String in [Thief.ID, "paladin"]:
		var p: Player = _player(C.open_world(), Vector2(160, 160), who)
		p.inventory.slots[0] = ItemStack.new(Combat.class_weapon(who), 1, 0)
		var seen: Array[PackedInt32Array] = []
		var lands: Array[Array] = []
		p.action_started.connect(func(_i: StringName, _a: int, _c: Vector2i) -> void: seen.append(PackedInt32Array()))
		p.action_impact.connect(func(_i: StringName, _a: int, _c: Vector2i) -> void:
			lands.append([p.character.frame, p.character.body.texture == ThiefArt.sheet_up()])
			if who == Thief.ID:
				Thief.swung(p, false))
		while seen.size() < 5:
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, p.sim_position + Vector2(40, 0), true, false, true, TICK)
			if not seen.is_empty() and (seen[-1].is_empty() or seen[-1][-1] != p.character.frame):
				seen[-1].append(p.character.frame)
		var down: PackedInt32Array = [0, 1, 2, 3, 4, 5, 6, 7]
		var up: PackedInt32Array = [5, 4, 1, 0] if who == Thief.ID else down
		check_eq(str(seen.slice(0, 4)), str([down, up, down, up]), "%s: which frames" % who)
		var cut: Array = [ThiefArt.ARC, false]
		check_eq(lands.slice(0, 4), [cut, [ThiefArt.RAISED, true], cut, [ThiefArt.RAISED, true]] if who == Thief.ID else [cut, cut, cut, cut], "%s: what lands" % who)
		p.tick_controls(Vector2i.ZERO, p.sim_position, false, false, false, TICK)
		while p.action_anim >= 0:
			p.tick_controls(Vector2i.ZERO, p.sim_position, false, false, false, TICK)
		check(p.character.body.texture == RigData.sheet(RigData.Anim.IDLE, Thief.look(who)), "%s: his own sheet again" % who)
	var from: Image = RigData.sheet(RigData.Anim.SWORD, Config.THIEF_LOOK).get_image()
	from.convert(Image.FORMAT_RGBA8)
	for row: int in 3:
		var n: int = ThiefArt.arc(from, row).size()
		var up_cell: Image = ThiefArt.sheet_up().get_image().get_region(RigData.body_rect(row, ThiefArt.RAISED, RigData.Anim.SWORD))
		check(n > 60 and up_cell.get_data() != from.get_region(RigData.body_rect(row, ThiefArt.RAISED, RigData.Anim.SWORD)).get_data(), "row %d has its arc (%d px) turned" % [row, n])


## The first blade of two hurts and no more, the second staggers and pushes, whoever it falls on.
func _check_pair() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, Vector2(160, 160))
	var spot: Vector2 = p.sim_position + Vector2(8, 0)
	var foes: Array[HereticSim] = [_foe(a, spot), _foe(a, p.sim_position + Vector2(-60, 0)), _foe(a, p.sim_position + Vector2(-60, 0))]
	foes[2].elite = true
	var away: Array[Vector2] = [spot, foes[1].pos, foes[2].pos]
	for n: int in 6:
		var h: HereticSim = foes[n / 2 if n < 4 else 2]
		if n == 3:
			h = foes[0]  # the count goes on from one foe to the next
		for i: int in foes.size():
			foes[i].pos = away[i]
			foes[i].state = HereticSim.State.IDLE
		h.pos = spot
		var had: int = h.hp
		_cut(a, p)
		var firm: bool = n % 2 == 1
		check(h.hp < had and (h.state == HereticSim.State.HURT) == firm and (h.pos.x - spot.x > 0.0) == firm, "blade %d: hurt, %s" % [n + 1, "felt" if firm else "not felt"])
	check_eq(a.stat("third_hits"), 0, "six blades and no third blow")
	_cut(a, p)
	foes[0].pos = p.sim_position + Vector2(-60, 0)
	foes[2].pos = foes[0].pos
	_cut(a, p)  # one in the air is one of the two
	foes[0].pos = spot
	foes[0].state = HereticSim.State.IDLE
	_cut(a, p)
	check_eq(foes[0].state, HereticSim.State.IDLE, "one in the air counts as well")
	foes[0].shield = 100000
	foes[0].shield_ticks = 600
	var hp: int = foes[0].hp
	_cut(a, p)
	check(foes[0].hp == hp and foes[0].state == HereticSim.State.IDLE and foes[0].pos.x > spot.x, "a shield that takes it all: no stagger, the push as with anybody's blow")


func _check_beasts() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	a.herd = Creatures.new()
	a.herd.setup(a.data, 1, false)
	var p: Player = _player(a.data, Vector2(160, 160))
	var kinds: Array = Config.CREATURES.keys()
	var plain: StringName = kinds.filter(func(k: StringName) -> bool: return not Creatures.is_rare(k))[0]
	var rare: StringName = kinds.filter(Creatures.is_rare)[0]
	var c: CreatureSim = a.herd.spawn(plain, p.sim_position + Vector2(6, 0))
	for n: int in 2:
		c.hp = 1000
		c.pos = p.sim_position + Vector2(6, 0)
		_cut(a, p)
		check_eq(c.pos.x > p.sim_position.x + 6.0, n == 1, "an animal: pushed by the second")
	check_eq(p.skills.resource, 2 * Config.THIEF_RUN_PER_BLADE, "and in his run")
	c.pos = p.sim_position + Vector2(-60, 0)
	a.herd.spawn(rare, p.sim_position + Vector2(6, 0))
	_cut(a, p)
	check_eq(p.skills.resource, 2 * Config.THIEF_RUN_PER_BLADE, "a rare one is the archer's: not in his run")


func _check_damage() -> void:
	var by: Dictionary[StringName, Array] = {&"dagger": [5, 8], &"dagger_t1": [8, 12], &"dagger_t2": [10, 16], &"dagger_t3": [13, 20]}
	for id: StringName in by:
		var s: ItemStack = ItemStack.new(id, 1, 0)
		check_eq([Thief.damage(s, 0), Thief.damage(s, Config.THIEF_RUN_MOST)], by[id], "%s: with no run, with all of it" % id)
		var last: int = 0
		for run: int in Config.THIEF_RUN_MOST + 1:
			check(Thief.damage(s, run) >= last, "%s at %d: never less for a longer run" % [id, run])
			last = Thief.damage(s, run)
	check_eq(Combat.attack_for(&"sword").damage, 14, "the paladin's sword is as it was")


func _check_run() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, Vector2(160, 160))
	_cut(a, p)
	check_eq(p.skills.resource, 0, "in the air: nothing")
	var at: Vector2 = p.sim_position + Vector2(8, 0)
	var foes: Array[HereticSim] = [_foe(a, at), _foe(a, at + Vector2(0, 4))]
	_cut(a, p)
	check_eq(p.skills.resource, Config.THIEF_RUN_PER_BLADE, "two under one blade: once")
	for i: int in 30:
		foes[0].pos = at
		_cut(a, p)
	check_eq(p.skills.resource, Config.THIEF_RUN_MOST, "and no more than all of it")
	for t: int in Config.THIEF_RUN_KEPT_TICKS:
		p.skills.tick(Thief.ID, false, true)
	check_eq(p.skills.resource, Config.THIEF_RUN_MOST, "it stays a while with nobody met")
	for t: int in Config.THIEF_RUN_FADE_TICKS * 10:
		p.skills.tick(Thief.ID, true, true)
	check_eq(p.skills.resource, Config.THIEF_RUN_MOST - 10, "then it fades")
	foes[0].pos = at
	_cut(a, p)
	for t: int in Config.THIEF_RUN_KEPT_TICKS:
		p.skills.tick(Thief.ID, false, true)
	check_eq(p.skills.resource, Config.THIEF_RUN_MOST - 10 + Config.THIEF_RUN_PER_BLADE, "a blade that meets somebody starts the while anew")
	p.skills.tick(Thief.ID, false, false)
	check_eq(p.skills.resource, 0, "down: gone")


## A blow that takes HP ends it, one that a dash passes does not, nor do poison, a pool and burning ground.
func _check_broken() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, Vector2(160, 160))
	var party: Array[Player] = [p]
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	for how: String in ["fire", "pool", "poison", "dash"]:
		p.vitals = Vitals.new()
		p.skills.resource = 60
		p.skills.since_hurt = 0
		match how:
			"fire", "pool":
				var g: Arena.Fire = Arena.Fire.new()
				g.pos = p.sim_position
				g.radius = 30.0
				g.damage = 5
				g.ticks = 1
				(a.fires if how == "fire" else a.pools).append(g)
				a.step(party)
			"poison":
				p.vitals.poison_ticks = 200
				p.vitals.poison_damage = 3
				p.vitals.poison_timer = 1
				for t: int in 3:
					p.step_frame(f, TICK)
			"dash":
				p.vitals.dash_ticks = 5
				check_eq(p.take_hit(10, true, false, Element.Hit.BLOW), 0, "dashing: it does not land")
		check(p.vitals.hp < Config.PLAYER_HP_MAX or how == "dash", "%s: felt" % how)
		check_eq(p.skills.resource, 60, "%s: his run goes on" % how)
	p.vitals = Vitals.new()
	check(p.take_hit(10, true, false, Element.Hit.BLOW) != 0 and p.skills.resource == 0, "a blow ends it")
	var other: Player = _player(a.data, Vector2(160, 160), "paladin")
	other.skills.resource = 60
	other.take_hit(10, true, false, Element.Hit.BLOW)
	check(other.skills.resource > 60, "nobody else's meter")


## With a pickaxe he is one of us: its reach, its third blow, no run.
func _check_other_weapon() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, Vector2(160, 160))
	var h: HereticSim = _foe(a, p.sim_position + Vector2(8, 0))
	var had: int = h.hp
	for i: int in 3:
		h.pos = p.sim_position + Vector2(8, 0)
		h.state = HereticSim.State.IDLE
		p.strokes.begins(&"pickaxe", p.own_clock)
		p.strokes.lands(&"pickaxe", p.own_clock)
		a.player_attack(p, &"pickaxe", Combat.aim_code(Vector2.RIGHT))
		check(h.state == HereticSim.State.HURT or h.stun_ticks > 0, "every blow is felt")
	check(had - h.hp == 3 * Combat.attack_for(&"pickaxe").damage and a.stat("third_hits") == 1 and p.skills.resource == 0, "its damage, its third, no run")


## What `p` does in a minute to one that only stands there, hit himself every `every` ticks (0: never).
func _minute(class_id: String, item: StringName, every: int) -> int:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, Vector2(160, 160), class_id)
	p.inventory.slots[0] = ItemStack.new(item, 1, 0)
	var h: HereticSim = _foe(a, Vector2.ZERO)
	var had: int = h.hp
	p.action_impact.connect(func(i: StringName, _an: int, _c: Vector2i) -> void:
		h.pos = p.sim_position + Vector2(8, 0)
		var s: ItemStack = p.inventory.stack_at(0)
		a.player_attack(p, i, Combat.aim_code(Vector2.RIGHT), [], 255,
			Thief.damage(s, p.skills.resource) if Thief.blades(p, i) else Gear.attack_damage(s, Combat.attack_for(i).damage)))
	for t: int in MINUTE:
		if every > 0 and t % every == every - 1:
			p.vitals = Vitals.new()
			p.take_hit(10, true, false, Element.Hit.BLOW)
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, p.sim_position + Vector2(40, 0), true, false, true, TICK)
	return had - h.hp


## His basic blows against theirs at one that stands there, in the same gear: he who is never hit does more than the paladin, he who is hit every five
## seconds less than the miner.
func _check_minute() -> void:
	for tier: String in ["", "_t1", "_t2"]:
		var sword: StringName = StringName("sword" + tier)
		var blades: StringName = StringName("dagger" + tier)
		var best: int = _minute(Thief.ID, blades, 0)
		var worst: int = _minute(Thief.ID, blades, 300)
		var paladin: int = _minute("paladin", sword, 0)
		var miner: int = _minute("miner", StringName("pickaxe" + tier), 0)
		check(worst < miner and miner < paladin and paladin < best and best < paladin * 5 / 4, "a minute with %s: hit every five seconds %d, miner %d, paladin %d, never hit %d" % [
			blades, worst, miner, paladin, best])


## A knife that walks up to him comes within his reach, and he cuts it down where he stands.
func _check_stands() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var p: Player = _player(a.data, Vector2(320, 160))
	p.action_impact.connect(func(i: StringName, _an: int, _c: Vector2i) -> void: a.player_attack(p, i, p.action_aim))
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(60, 0))
	var at: Vector2 = p.sim_position
	var t: int = 0
	while h.alive() and t < 900:
		t += 1
		p.vitals.hp = Config.PLAYER_HP_MAX
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, h.pos, true, false, true, TICK)
		a.step([p] as Array[Player])
	check(not h.alive() and p.sim_position == at, "it lies after %d ticks, he has not taken a step" % t)


# --- his skills -----------------------------------------------------------------------------------------------------------------------------

## One with his skills to use: what lands goes through Skills.land, as in the game.
func _ready_one(a: Arena, at: Vector2, landed: Array[Skills.Landed] = []) -> Player:
	var p: Player = _player(a.data, at)
	p.gear_on = true
	p.arena_provider = func() -> Arena: return a
	p.action_impact.connect(func(i: StringName, _an: int, _c: Vector2i) -> void:
		if Skills.is_skill(i):
			landed.append(Skills.land(p, i, a, [p] as Array[Player]))
		else:
			a.player_attack(p, i, p.action_aim))
	return p


## One tick with the mouse on `mouse`, the key of `slot` pressed (-1: none).
static func _tick(p: Player, mouse: Vector2, slot: int = -1, dash: bool = false, way: Vector2i = Vector2i.ZERO) -> void:
	p.begin_tick()
	p.tick_controls(way, mouse, true, false, false, TICK, dash, false, slot >= 0, slot)


static func _over(h: HereticSim) -> Vector2:
	return Combat.body_centre(h.pos)


## Three skills on 1, 2 and R, none of them among those that go over the wire; each lands on a tick his pace steps on.
func _check_kit() -> void:
	var names: Array[StringName] = []
	for slot: int in SkillState.SLOT_COUNT:
		var id: StringName = Skills.kit_skill(Thief.ID, slot)
		if slot == Skills.Slot.CHOICE:
			check(id.is_empty(), "key 3 is locked")
			continue
		names.append(id)
		check(Skills.is_skill(id) and Skills.slot_of(Thief.ID, id) == slot and not Skills.ALL.has(id) and not Config.SKILLS.has(id) and not Config.CHOICE_ROWS.has(id), "%s: his alone" % id)
		var pace: int = maxi(Skills.num_i(id, "pace"), 1)
		check(Skills.impact_tick(id) % pace == 0 and Player.action_ticks(Skills.anim(id)) % pace == 0, "%s: its pace steps on the tick that lands" % id)
		var shows: Array = ThiefArt.PLAYS[id]
		check_eq(shows.size(), RigData.frame_count(Skills.anim(id)), "%s: a picture for every frame" % id)
		for tick: int in Player.action_ticks(Skills.anim(id)):
			if tick == Thief.landing(id, tick):
				var shown: int = shows[tick / Config.ACTION_FRAME_TICKS]
				check(shown == ThiefArt.ARC or shown == ThiefArt.ARC_UP, "%s: an arc as it lands on tick %d" % [id, tick])
		check(SkillIcons.texture_for(id) != null and NamesKo.skill(id) != String(id), "%s: a picture and a name" % id)
	check_eq(names, [Thief.SLIP, Thief.FLURRY, Thief.FINISHER] as Array[StringName], "which three")
	check(Skills.kit_skill(Thief.ID, -1).is_empty() and Skills.kit_skill(Thief.ID, 9).is_empty(), "no other slot")


## Key 1: a fifth of a second on his way past the foe, no blow lands on him and no dash ends it, then one cut from behind it.
func _check_slip() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var landed: Array[Skills.Landed] = []
	var p: Player = _ready_one(a, Vector2(200, 160), landed)
	var h: HereticSim = _foe(a, p.sim_position + Vector2(80, 0))
	var other: HereticSim = _foe(a, h.pos + Vector2(4, 0))
	var from: Vector2 = p.sim_position
	p.skills.resource = 50
	_tick(p, _over(h) + Vector2(-6, 0), Skills.Slot.IDENTITY)
	check(p.action_skill == Thief.SLIP and p.sim_position == from and p.vitals.invulnerable() and p.skills.cooldown(0) == 0, "it starts where he stands")
	var before: float = p.sim_position.x
	var steps: Array[float] = []
	var drawn: bool = true
	var flinched: bool = false  # as one a blow has just struck: it closes his windows
	while landed.is_empty() and steps.size() < 60:
		check(not Thief.sliding(p) or p.take_hit(10) == 0, "on his way nothing lands on him")
		_tick(p, _over(h), -1, true)
		steps.append(p.sim_position.x - before)
		drawn = drawn and p.drawn_between()
		flinched = flinched or p.vitals.struck()
		before = p.sim_position.x
	check(steps.size() == 12 and steps.all(func(by: float) -> bool: return is_equal_approx(by, steps[0])), "twelve even steps, a dash pressed on the way does not end it (%s)" % [steps])
	check_eq(p.sim_position, h.pos + Vector2(Skills.num_f(Thief.SLIP, "past_px"), 0), "behind it")
	check_eq([h.hp, other.hp], [100000 - roundi(Skills.num_i(Thief.SLIP, "damage") * 1.3), 100000], "one cut, with the run he had, to the one he went for")
	check(h.state == HereticSim.State.HURT and h.pos.x == from.x + 80.0, "it staggers where it stands")
	check(p.skills.resource == 55 and p.skills.cooldown(0) == Skills.cooldown_ticks(Thief.SLIP), "a blade that met somebody; the rest begins")
	check_eq(p.facing, RigData.Dir.WEST, "he looks back at it")
	p.update_draw(0.5)
	check(drawn and is_equal_approx(p.position.x, roundf(p.sim_position.x - steps[-1] / 2.0)), "he is seen on every bit of the way, the last too")
	check(not flinched and p.vitals.invuln_ticks == 0 and p.take_hit(10) != 0, "there he is as open as ever (%d)" % p.vitals.invuln_ticks)
	# it falls on the way: he arrives all the same
	p.vitals = Vitals.new()
	p.skills.cooldowns.fill(0)
	landed.clear()
	a.heretics.erase(other)
	for i: int in 60:
		_tick(p, p.sim_position)
	_tick(p, _over(h), Skills.Slot.IDENTITY)
	var to: Vector2 = p.action_target
	h.hp = 0
	h.state = HereticSim.State.DEAD
	for i: int in 30:
		_tick(p, _over(h))
	check(landed.size() == 1 and landed[0].hits == 0 and p.sim_position == to and p.skills.cooldown(0) > 0, "one that falls meanwhile is not cut")


func _why(p: Player, mouse: Vector2) -> String:
	return Skills.prepare(p, Skills.Slot.IDENTITY, mouse, [p] as Array[Player]).why


## Whom he can get behind, and where he stands then: only where his feet could have walked.
func _check_slip_places() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = _arena(d)
	var p: Player = _ready_one(a, C.feet(Vector2i(10, 10)))
	var h: HereticSim = _foe(a, C.feet(Vector2i(14, 10)))
	check_eq(_why(p, p.sim_position + Vector2(0, 60)), Skills.WHY_NO_FOE, "nobody near the cursor")
	check_eq(_why(p, _over(h) + Vector2(Config.SKILL_GRAB_RADIUS_PX - 1.0, 0)), "", "near enough to it")
	h.pos = p.sim_position + Vector2(Skills.num_f(Thief.SLIP, "range_px") + 1.0, 0)
	check_eq(_why(p, _over(h)), Skills.WHY_NO_FOE, "too far off")
	h.pos = C.feet(Vector2i(14, 10))
	C.wall(d, Vector2i(15, 10))
	var got: Skills.Prepared = Skills.prepare(p, Skills.Slot.IDENTITY, _over(h), [p] as Array[Player])
	check(got.ok() and got.throw_to.x < 15 * Config.TILE and not is_equal_approx(got.throw_to.y, h.pos.y) and Movement.can_stand(d, got.throw_to), "a wall behind it: beside it (%s)" % got.throw_to)
	for c: Vector2i in [Vector2i(13, 8), Vector2i(14, 8), Vector2i(15, 8), Vector2i(13, 11), Vector2i(14, 11), Vector2i(15, 11)] as Array[Vector2i]:  # the upper ones' faces take row 9
		C.wall(d, c)
	check_eq(_why(p, _over(h)), Skills.WHY_NO_ROOM, "at the end of a passage: no room")
	var near: HereticSim = _foe(a, C.feet(Vector2i(12, 10)))
	check_eq(Skills.prepare(p, Skills.Slot.IDENTITY, _over(h), [p] as Array[Player]).foe, near.get_instance_id(), "then the next nearest to the cursor")
	a.heretics.erase(near)
	C.wall(d, Vector2i(12, 10))
	check_eq(_why(p, _over(h)), Skills.WHY_NO_FOE, "nor one he does not see")
	check(NamesKo.SKILL_REFUSALS.has(Skills.WHY_NO_FOE) and NamesKo.SKILL_REFUSALS.has(Skills.WHY_NO_ROOM) and NamesKo.SKILL_REFUSALS.has(Skills.WHY_NONE_IN_REACH), "the screen says so")
	var alone: Player = _player(d, p.sim_position)
	check_eq(_why(alone, _over(h)), Skills.WHY_NO_FOE, "with no fight here: nobody")


## Key 2: four blades in one action, each with the run the one before left; the second and the fourth stagger. Cut short, the rest do not come.
func _check_flurry() -> void:
	for how: String in ["whole", "hit", "dash"]:
		var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
		var landed: Array[Skills.Landed] = []
		var p: Player = _ready_one(a, Vector2(200, 160), landed)
		p.inventory.slots[0] = ItemStack.new(&"dagger_t1", 1, 0)
		var s: ItemStack = p.inventory.selected_stack()
		var whole: int = s.durability
		var h: HereticSim = _foe(a, p.sim_position + Vector2(14, 0))
		var at: Vector2 = h.pos
		p.skills.resource = 80
		_tick(p, _over(h), Skills.Slot.WEAPON)
		var ticks: Array[int] = []
		var firm: Array[bool] = []
		var want: int = 0
		for t: int in range(1, 60):
			h.state = HereticSim.State.IDLE
			var run: int = p.skills.resource
			var had: int = landed.size()
			_tick(p, _over(h), -1, how == "dash" and landed.size() == 2, Vector2i.UP if how == "dash" else Vector2i.ZERO)
			if landed.size() > had:
				ticks.append(t)
				firm.append(h.state == HereticSim.State.HURT)
				want += Thief.damage(s, run, Skills.num_i(Thief.FLURRY, "damage"))
			if how == "hit" and landed.size() == 2:
				p.take_hit(10)
		check_eq(ticks, [6, 18, 30, 42] as Array[int] if how == "whole" else [6, 18] as Array[int], "%s: when they land" % how)
		check_eq(firm, [false, true, false, true] as Array[bool] if how == "whole" else [false, true] as Array[bool], "%s: which are felt" % how)
		check(100000 - h.hp == want and h.pos == at, "%s: %d in all, nobody pushed" % [how, want])
		check_eq(whole - s.durability, Config.GEAR_WEAR_PER_ATTACK, "%s: the blade wears once" % how)
		check_eq(p.skills.cooldown(1), Skills.cooldown_ticks(Thief.FLURRY) - (59 - 6), "%s: the rest is from the first" % how)
		if how == "whole":
			check_eq(p.skills.resource, 100, "four that met somebody")
	var b: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var q: Player = _ready_one(b, Vector2(200, 160))
	q.inventory.slots[0] = ItemStack.new(&"pickaxe", 1, 0)
	_tick(q, q.sim_position + Vector2(20, 0), Skills.Slot.WEAPON)
	check(q.action_anim < 0 and q.skills.refused_why == Skills.WHY_NO_WEAPON, "not with a pickaxe")


## Key R: one foe, all of the run; nobody there, nothing spent; who falls gives it back. It is spent, not broken.
func _check_finisher() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(40, 20)))
	var landed: Array[Skills.Landed] = []
	var p: Player = _ready_one(a, Vector2(200, 160), landed)
	var h: HereticSim = _foe(a, p.sim_position + Vector2(14, 0))
	var other: HereticSim = _foe(a, p.sim_position + Vector2(18, 0))
	p.skills.resource = 49
	_tick(p, _over(h), Skills.Slot.SIGNATURE)
	check(p.action_anim < 0 and p.skills.refused_why == Skills.WHY_RESOURCE, "49 is too little")
	check(NamesKo.skill_refusal(Skills.WHY_RESOURCE, Thief.ID).begins_with(NamesKo.THIEF_RUN_NAME), "and the screen says of what")
	for row: Array in [[50, 20], [80, 26], [100, 30]]:
		var run: int = row[0]
		var want: int = row[1]
		p.skills.resource = run
		p.skills.cooldowns.fill(0)
		h.hp = 100000
		h.pos = p.sim_position + Vector2(14, 0)
		landed.clear()
		_tick(p, _over(h), Skills.Slot.SIGNATURE)
		for i: int in 48:
			_tick(p, _over(h))
		check(landed.size() == 1 and landed[0].spent == run and 100000 - h.hp == want and other.hp == 100000, "%d of the run: %d, to the nearest alone (%d)" % [run, want, 100000 - h.hp])
		check(p.skills.resource == 0 and p.skills.breaks == 0 and p.action_anim < 0, "all of it, and nothing broke")
	p.skills.resource = 70
	p.skills.cooldowns.fill(0)
	h.hp = 24
	h.pos = p.sim_position + Vector2(14, 0)
	_tick(p, _over(h), Skills.Slot.SIGNATURE)
	for i: int in 48:
		_tick(p, _over(h))
	check(not h.alive() and p.skills.resource == 70, "it falls: his run is whole again (%d)" % p.skills.resource)
	check(p.skills.since_hurt < 48, "and does not fade at once (%d)" % p.skills.since_hurt)
	a.heretics.clear()
	p.skills.cooldowns.fill(0)
	landed.clear()
	_tick(p, p.sim_position + Vector2(20, 0), Skills.Slot.SIGNATURE)
	for i: int in 48:
		_tick(p, p.sim_position + Vector2(20, 0))
	check(landed.size() == 1 and landed[0].why == Skills.WHY_NONE_IN_REACH and p.skills.resource == 70 and p.skills.cooldown(3) == 0, "nobody there: nothing spent")
	p.take_hit(10)
	check(p.skills.breaks == 1 and p.skills.broke == 70, "a blow breaks it")


## A leader can be got behind and finished, a rare beast is the archer's.
## The three of his collection page count where he does them, and nothing but those.
func _check_deeds() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	d.collection = Collection.new()
	var a: Arena = _arena(d)
	var landed: Array[Skills.Landed] = []
	var p: Player = _ready_one(a, Vector2(200, 160), landed)
	var h: HereticSim = _foe(a, p.sim_position + Vector2(8, 0))
	for i: int in 30:
		h.pos = p.sim_position + Vector2(8, 0)
		_cut(a, p)
	check_eq(d.collection.progress_of(&"thief_run"), 1, "all of the run: once, however long it stays")
	for t: int in Config.THIEF_RUN_KEPT_TICKS + Config.THIEF_RUN_FADE_TICKS * 10:
		p.skills.tick(Thief.ID, true, true)
	Thief.fed(p)
	Thief.fed(p)
	Thief.fed(p)
	check(p.skills.resource == Config.THIEF_RUN_MOST and d.collection.progress_of(&"thief_run") == 1, "nor when it had only faded a little")
	h.hp = 1
	_strike_down(p, h)
	check(not h.alive() and p.skills.resource == Config.THIEF_RUN_MOST, "he fells one and has it back")
	Thief.fed(p)
	check_eq([d.collection.progress_of(&"thief_run"), d.collection.progress_of(&"thief_finish")], [1, 1], "which fills nothing, but it is one felled")
	p.take_hit(10)
	for i: int in 30:
		Thief.fed(p)
	check_eq(d.collection.progress_of(&"thief_run"), 2, "broken and filled again: the second")
	h = _foe(a, p.sim_position + Vector2(14, 0))
	_strike_down(p, h)
	check(h.alive() and d.collection.progress_of(&"thief_finish") == 1, "one that stands after it is none")
	for i: int in 2:
		p.vitals = Vitals.new()
		p.skills.cooldowns.fill(0)
		h.pos = p.sim_position + Vector2(60, 0)
		_tick(p, _over(h), Skills.Slot.IDENTITY)
		for t: int in 40:
			_tick(p, _over(h))
	check_eq([landed[-1].id, landed[-1].hits, d.collection.progress_of(&"thief_behind")], [Thief.SLIP, 1, 1], "behind the same one twice is one")
	check(Collection.page_rows(Thief.ID).size() == 3 and Collection.total() == Config.COLLECTION_ENTRIES.size(), "three of his own, in no count")


func _strike_down(p: Player, h: HereticSim) -> void:
	p.skills.cooldowns.fill(0)
	h.pos = p.sim_position + Vector2(14, 0)
	_tick(p, _over(h), Skills.Slot.SIGNATURE)
	for i: int in 48:
		_tick(p, _over(h))


func _check_leader() -> void:
	var d: WorldData = B.open_dungeon()
	var a: Arena = B.fight_on(d, B.test_room())
	var landed: Array[Skills.Landed] = []
	var p: Player = _ready_one(a, a.boss.sim.pos + Vector2(-80, 0), landed)
	a.boss.wake([p] as Array[Player])
	a.boss.frozen = true
	var hp: int = a.boss.sim.hp
	_tick(p, a.boss.aim_point(), Skills.Slot.IDENTITY)
	for i: int in 24:
		_tick(p, a.boss.aim_point())
	check(landed.size() == 1 and hp - a.boss.sim.hp == Skills.num_i(Thief.SLIP, "damage") and p.sim_position.x > a.boss.sim.pos.x, "behind a leader (%d)" % (hp - a.boss.sim.hp))
	p.skills.resource = 100
	hp = a.boss.sim.hp
	_tick(p, a.boss.aim_point(), Skills.Slot.SIGNATURE)
	for i: int in 48:
		_tick(p, a.boss.aim_point())
	check(hp - a.boss.sim.hp == 30 and p.skills.resource == 0, "and the last blow on it")
	var w: Arena = _arena(C.open_world(Vector2i(40, 20)))
	w.herd = Creatures.new()
	w.herd.setup(w.data, 1, false)
	var q: Player = _ready_one(w, Vector2(200, 160))
	for kind: StringName in Config.CREATURES:
		w.herd.list.clear()
		var c: CreatureSim = w.herd.spawn(kind, q.sim_position + Vector2(40, 0))
		check_eq(_why(q, c.pos), Skills.WHY_NO_FOE if Creatures.is_rare(kind) else "", "a beast: %s" % kind)


## Two dashes in a row where another has to wait half a second; the first blade to meet somebody within a second after one adds twice as much.
func _check_dashes() -> void:
	var a: Arena = _arena(C.open_world(Vector2i(60, 20)))
	for cls: String in [Thief.ID, "archer"]:
		var p: Player = _player(a.data, Vector2(160, 160), cls)
		var began: Array[int] = []
		for t: int in 45:
			p.begin_tick()
			var had: int = p.vitals.stamina
			p.tick_controls(Vector2i.RIGHT, p.sim_position, false, false, false, TICK, true)
			if p.vitals.stamina < had - 10:
				began.append(t)
		check_eq(began, [0, 10] as Array[int] if cls == Thief.ID else [0, 40] as Array[int], "%s: Space pressed again and again" % cls)
		check(cls == Thief.ID or p.skills.dashed == 0, "nobody else's blade is the better for it")
	for after: int in [0, 59, 60]:
		var p: Player = _player(a.data, Vector2(160, 160))
		var h: HereticSim = _foe(a, Vector2(700, 160))
		p.begin_tick()
		p.tick_controls(Vector2i.RIGHT, p.sim_position, false, false, false, TICK, true)
		for t: int in Config.DASH_TICKS + after - 1:
			_tick(p, p.sim_position)
		check(not p.vitals.dashing() or after == 0, "setup: over (%d)" % after)
		h.pos = p.sim_position + Vector2(-100, 0)
		_cut(a, p)
		check_eq(p.skills.resource, 0, "%d after: a blade that meets nobody adds nothing" % after)
		h.pos = p.sim_position + Vector2(10, 0)
		_cut(a, p)
		var first: int = p.skills.resource
		h.pos = p.sim_position + Vector2(10, 0)
		_cut(a, p)
		check_eq([first, p.skills.resource - first], [Config.THIEF_DASH_RUN if after < 60 else Config.THIEF_RUN_PER_BLADE, Config.THIEF_RUN_PER_BLADE],
			"%d after the end of a dash: the first that meets somebody, and the next" % after)
		a.heretics.clear()


func _check_words() -> void:
	check_eq(NamesKo.class_name_of(Thief.ID), NamesKo.THIEF, "his name")
	for line: String in [NamesKo.TRIAL, NamesKo.THIEF_START, NamesKo.THIEF_RUN_BROKEN, NamesKo.resource_how(Thief.ID)]:
		check(not line.is_empty() and not line.contains("{") and UiText.width(line) < 300, "it fits: %s (%d px)" % [line, UiText.width(line)])
	var view: Vector2i = Vector2i(480, 270)
	var words: Rect2i = Hud.trial_rect(NamesKo.TRIAL, view)
	check(Rect2i(Vector2i.ZERO, view).encloses(words) and words.end.x < Hud.armor_slot_origin(Config.HOTBAR_SLOTS, view).x,
		"the trial's words stand in the corner, clear of the armour and the hotbar: %s" % words)


func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--test-thief"]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	check(p.class_id() == Thief.ID and p.inventory.selected_stack() != null and p.inventory.selected_stack().id == Config.THIEF_WEAPON, "he starts with his blades in hand")
	check(main.saves == null and not main.save_writes, "nothing is open to be saved")
	check(main.hud.trial == NamesKo.TRIAL and main.hud._note_texts.has(NamesKo.THIEF_START), "the screen says it is a trial and how he fights")
	check(p.character.signature != null and p.character.body.texture == RigData.sheet(p.character.anim, Config.THIEF_LOOK), "he is drawn, in borrowed clothes")
	for slot: int in SkillState.SLOT_COUNT:
		check_eq(Skills.refusal(p, slot), {Skills.Slot.CHOICE: Skills.WHY_LOCKED, Skills.Slot.SIGNATURE: Skills.WHY_RESOURCE}.get(slot, ""), "slot %d: whether it goes" % slot)
	p.skills.resource = 50
	for row: Array in [[Skills.Slot.IDENTITY, "13"], [Skills.Slot.WEAPON, "5"], [Skills.Slot.SIGNATURE, "20~30"]]:
		var slot: int = row[0]
		var lines: String = str(InfoCard.of_skill(Thief.ID, slot, p.inventory.selected_stack(), p).blocks)
		check(lines.contains("피해 %s" % row[1]) and not lines.contains("{"), "slot %d: its card with the run he has: %s" % [slot, lines.left(160)])
	p.skills.resource = 0
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	a.spawning = false
	p.teleport(main.world.data.altar_center_px() + Vector2(0, Config.safe_radius_px() + 40.0))
	p.inventory.slots[Config.START_WEAPON_SLOT] = ItemStack.new(&"dagger_t1", 1, 0)
	p.inventory.select(Config.START_WEAPON_SLOT)
	var s: ItemStack = p.inventory.selected_stack()
	check(str(InfoCard.of_gear(s, p.inventory, p).blocks).contains(str(Thief.damage(s, 0))) and InfoCard.third_line(s, p).is_empty(), "the card: his damage, no third")
	var whole: int = s.durability
	var h: HereticSim = _foe(a, p.sim_position)
	var had: int = h.hp
	var want: int = 0
	p.action_aim = Combat.aim_code(Vector2.RIGHT)
	p.action_slot = Config.START_WEAPON_SLOT
	for i: int in 10:
		h.pos = p.sim_position + Vector2(8, 0)
		want += Thief.damage(s, p.skills.resource)
		main._attack(p, s.id)
	check_eq(had - h.hp, want, "in the game: his damage with his run")
	check_eq(whole - s.durability, 5 * Config.GEAR_WEAR_PER_ATTACK, "two blades wear it as one blow does")
	check_eq(p.skills.resource, 10 * Config.THIEF_RUN_PER_BLADE, "ten in a row")
	main.hud.skills_key()
	p.take_hit(10, true, false, Element.Hit.BLOW)
	main.hud.skills_key()
	check(p.skills.resource == 0 and main.hud._run_broke == 10 * Config.THIEF_RUN_PER_BLADE and main.hud._run_broke_until > Time.get_ticks_msec(),
		"a blow: the meter shows what is gone")
	main.hud._run_broke_until = 0
	h.pos = p.sim_position + Vector2(14, 0)
	p.skills.resource = 100
	main.hud.skills_key()
	p.action_skill = Thief.FINISHER
	p.action_skill_slot = Skills.Slot.SIGNATURE
	main.skill_impact(p, Thief.FINISHER)
	main.hud.skills_key()
	check(p.skills.resource == 0 and main.hud._run_broke_until == 0, "spent, the meter shows no break")
	main.hud.canvas.queue_redraw()
	await await_frames(2)
