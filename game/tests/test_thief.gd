extends "res://tests/base_test.gd"
## docs/design/combat.md "시프" (Thief): the trial alone and never saved, two blades in the time of one blow, only the second of them felt, the run that
## grows with every blade that meets somebody and breaks with a blow, no third blow, and a minute at a dummy on both sides of the miner and the paladin.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const TICK: float = 1.0 / 60.0
const MINUTE: int = 3600

var _nodes: Array[Node] = []


func run() -> Array[String]:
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
	_check_words()
	await _check_game()
	for n: Node in _nodes:
		n.free()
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
	a.player_attack(p, &"sword", Combat.aim_code(Vector2.RIGHT))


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
	check(whole % Config.THIEF_PACE == 0 and Combat.impact_tick(&"sword") % Config.THIEF_PACE == 0, "his pace steps on the frame that lands and on the last")
	for row: Array in [[Thief.ID, &"sword", whole / Config.THIEF_PACE], [Thief.ID, &"pickaxe", Player.action_ticks(RigData.Anim.PICKAXE)], ["paladin", &"sword", whole]]:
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
		p.inventory.slots[0] = ItemStack.new(&"sword", 1, 0)
		var seen: Array[PackedInt32Array] = []
		var lands: Array[Array] = []
		p.action_started.connect(func(_i: StringName, _a: int, _c: Vector2i) -> void: seen.append(PackedInt32Array()))
		p.action_impact.connect(func(_i: StringName, _a: int, _c: Vector2i) -> void:
			lands.append([p.character.frame, p.character.body.texture == ThiefArt.sheet_up()])
			if who == Thief.ID:
				Thief.swung(p.skills, false))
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
	var by: Dictionary[StringName, Array] = {&"sword": [5, 8], &"sword_t1": [8, 12], &"sword_t2": [10, 16]}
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
		var best: int = _minute(Thief.ID, sword, 0)
		var worst: int = _minute(Thief.ID, sword, 300)
		var paladin: int = _minute("paladin", sword, 0)
		var miner: int = _minute("miner", StringName("pickaxe" + tier), 0)
		check(worst < miner and miner < paladin and paladin < best and best < paladin * 5 / 4, "a minute with %s: hit every five seconds %d, miner %d, paladin %d, never hit %d" % [
			sword, worst, miner, paladin, best])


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


func _check_words() -> void:
	check_eq(NamesKo.class_name_of(Thief.ID), NamesKo.THIEF, "his name")
	for line: String in [NamesKo.TRIAL, NamesKo.THIEF_START, NamesKo.THIEF_RUN_BROKEN, NamesKo.THIEF_NO_SKILL, NamesKo.resource_how(Thief.ID)]:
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
		check(not Skills.refusal(p, slot).is_empty(), "slot %d: nothing there yet" % slot)
		check(str(InfoCard.of_skill(Thief.ID, slot, p.inventory.selected_stack(), p).blocks).contains(NamesKo.resource_how(Thief.ID).left(8))
			or slot == Skills.Slot.CHOICE, "slot %d: its card tells of the run" % slot)
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	a.spawning = false
	p.teleport(main.world.data.altar_center_px() + Vector2(0, Config.safe_radius_px() + 40.0))
	p.inventory.slots[Config.START_WEAPON_SLOT] = ItemStack.new(&"sword_t1", 1, 0)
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
	main.hud.canvas.queue_redraw()
	await await_frames(2)
