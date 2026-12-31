extends SceneTree
## A party of player_bot.gd's players in one arena of the real game offline (nothing goes over a wire, nothing is written): an ambush of the first dungeon,
## its leader, the saint of the second or its sealed tomb. Its foes are as many and as strong as for that many people (Arena.step counts them).
##   godot --headless --path game --script res://tools/party_bot.gd -- [--at=ambush|leader|saint|tomb] [--party=paladin,archer,cleric,miner] [--gear=iron] [--hand=ordinary]
##         [--seeds=1,2,3] [--taunts=never,ready,guard] [--react=20] [--potions=3] [--poison=0] [--herbs=0] [--max-seconds=300] [--minds=1.0] [--stays] [--maps=old|new] [--look=old|ma]
## A line a fight, for every habit of the paladin with his taunt ("ready": as soon as it is and somebody is near; "guard": when somebody it reaches is after
## another), and a table. Lost: all of them are down at once. What it counts of the taunts (docs/design/combat.md, "떼어 내기"):
##   taunts   how often he taunted, peels: how often at least one it reached was after another who is up, peeled / boss: how many of them were heretics / the leader
##   open     of the fight's time, the share with the taunt ready and somebody it reaches after another
##   from     of the conviction he gathered, how much came from taunts
## and against a boss, at the line's end, how much of his part each gave (given) and what the vows count (vows: blows/dashed through/bottles).
## At the tomb the same of its own vow (Vow &"unburied"): given: percent of an even part of all that was given; vows: blows / what broke it ("": kept; left: out of
## the room and its doorway, down). --stays: they keep to the room, as whoever has the vow does (tomb_bot.gd).
## --minds, --maps, --look: fight_bot.gd's, for all of them (0 a novice, 1 the ordinary hand). --gear: iron-weapon too.
## A herbalist has the weapon's skill alone without --poison or --herbs. Who is not lifted in 30 s is out. They do not talk, nor share out who takes whom: people do better.

const PlayerBot = preload("res://tools/player_bot.gd")
const BossBot = preload("res://tools/boss2_bot.gd")
const MAPS: Dictionary[String, int] = {"ambush": Config.MAP_DUNGEON, "leader": Config.MAP_DUNGEON, "saint": Config.MAP_DUNGEON2, "tomb": Config.MAP_DUNGEON2}

var at: String = "ambush"
var party: PackedStringArray = ["paladin", "archer", "cleric", "miner"]
var gear: String = "iron"
var hand: String = "ordinary"
var seeds: PackedStringArray = ["1", "2", "3"]
var habits: PackedStringArray = ["never", "ready", "guard"]
var react: int = PlayerBot.REACT
var potions: int = 3
var poison: int = 0
var herbs: int = 0
var max_seconds: int = 300
var minds: float = 1.0
var stays: bool = false
var turned: bool = false


class Tally:
	extends RefCounted
	var result: String = "late"
	var seconds: float = 0.0
	var downs: int = 0
	## What each lost, by class.
	var taken: PackedStringArray = []
	## Against a boss, what each gave of his part of it (FightRecord.given, percent of its HP by as many as they are: Config.VOW_SHARE_PCT), by class.
	var given: PackedStringArray = []
	## And what the vows ask, the same way: blows taken / dashed through / bottles used.
	var asked: PackedStringArray = []
	var taunts: int = 0
	var peels: int = 0
	var peeled: int = 0
	var boss: int = 0
	var open: int = 0
	var gained: int = 0
	var by_taunt: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--at":
				at = value
			"--party":
				party = value.split(",", false)
			"--hand":
				hand = value
			"--gear":
				gear = value
			"--seeds":
				seeds = value.split(",", false)
			"--taunts":
				habits = value.split(",", false)
			"--react":
				react = value.to_int()
			"--potions":
				potions = value.to_int()
			"--poison":
				poison = value.to_int()
			"--stays":
				stays = true
			"--maps":
				if not value in ["old", "new"]:
					_wrong("%s: old or new" % arg)
					return
				Village.new_kind = Village.Kind.RIVER if value == "new" else Village.Kind.OAK
			"--look":  # Main reads it itself (NewMap.turned)
				if not value in ["old", "ma"]:
					_wrong("%s: old or ma" % arg)
					return
				turned = value == "ma"
			"--herbs":
				herbs = value.to_int()
			"--max-seconds":
				max_seconds = value.to_int()
			"--minds":
				minds = value.to_float()
				if not value.is_valid_float() or minds < 0.0 or minds > 1.0:
					_wrong("--minds=%s: from 0 to 1" % value)
					return
			_:
				_wrong("there is no %s" % arg)
				return
	if turned and Village.new_kind != Village.Kind.RIVER:
		_wrong("--look=ma: only a new map is turned (--maps=new)")
		return
	var strange: Array = Array(party).filter(func(c: String) -> bool: return not c in Config.CLASSES and c != Thief.ID)
	if not PlayerBot.HANDS.has(hand) or not MAPS.has(at) or not strange.is_empty() or party.size() < 2 or Array(party).count("paladin") > 1 or gear != "basic" and not Config.READY_GEAR.has(gear) and not PlayerBot.HALF_GEAR.has(gear) \
			or not Array(habits).all(func(h: String) -> bool: return h in ["never", "ready", "guard"]):
		_wrong("--at=%s, --party=%s (two or more, one paladin at most), --gear=%s, --hand=%s or --taunts=%s" % [at, ",".join(party), gear, hand, ",".join(habits)])
		return
	_go.call_deferred()


func _wrong(why: String) -> void:
	push_error("party_bot: " + why)
	quit(2)


func _go() -> void:
	var rows: PackedStringArray = ["| taunts | won | seconds | taunts a fight | peels a fight | fights with none | heretics peeled | leader | open % | conviction from taunts % | downs |",
		"|---|---|---|---|---|---|---|---|---|---|---|"]
	for habit: String in habits:
		var all: Array[Tally] = []
		for s: String in seeds:
			var t: Tally = await _fight(habit, s.to_int())
			if t == null:
				quit(1)
				return
			all.append(t)
			print("EVENSONG_PARTY at=%s party=%s gear=%s hand=%s habit=%s seed=%s result=%s seconds=%.1f downs=%d taunts=%d peels=%d peeled=%d boss=%d open=%.3f gained=%d by_taunt=%d taken=%s%s" % [at,
				"+".join(party), gear, hand, habit, s, t.result, t.seconds, t.downs, t.taunts, t.peels, t.peeled, t.boss, t.open * PlayerBot.TICK / maxf(t.seconds, 0.1), t.gained, t.by_taunt,
				"/".join(t.taken), "" if t.given.is_empty() else " given=%s vows=%s" % ["/".join(t.given), ",".join(t.asked)]])
		rows.append(_row(habit, all))
	print("\n%s, %s, %s, %s, %s, react %d, minds %s, %d potions, %d seeds\n%s\n%s\n" % [at, PlayerBot.seen_as(), "+".join(party), gear, hand, react, minds, potions, seeds.size(), "\n".join(rows), PlayerBot.said()])
	quit(0)


static func _row(habit: String, all: Array[Tally]) -> String:
	var n: float = all.size()
	var won: int = 0
	var none: int = 0
	var sum: PackedFloat64Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for t: Tally in all:
		won += int(t.result == "won")
		none += int(t.peels == 0)
		var i: int = 0
		for v: float in [t.seconds, t.taunts, t.peels, t.peeled, t.boss, t.open * PlayerBot.TICK, t.gained, t.by_taunt, t.downs] as Array[float]:
			sum[i] += v
			i += 1
	return "| %s | %d/%d | %.1f | %.2f | %.2f | %d/%d | %.2f | %.2f | %.0f | %.0f | %.2f |" % [habit, won, all.size(), sum[0] / n, sum[1] / n, sum[2] / n, none, all.size(), sum[3] / n,
		sum[4] / n, 100.0 * sum[5] / maxf(sum[0], 0.1), 100.0 * sum[7] / maxf(sum[6], 1.0), sum[8] / n]


func _fight(habit: String, world_seed: int) -> Tally:
	# The game's own player is the first who is no paladin: a paladin's taunt has to be counted before it lands (_impact).
	var order: PackedStringArray = party.duplicate()
	for i: int in order.size():
		if order[i] != "paladin":
			var c: String = order[i]
			order.remove_at(i)
			order.insert(0, c)
			break
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = PlayerBot.flags(order[0], PackedStringArray(["--world=PartyBot", "--no-save", "--seed=%d" % world_seed, "--weather=clear",
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_party_bot_%d" % OS.get_process_id())]))
	main.save_flags.test_thief = party.has(Thief.ID)  # whoever of them is the first
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	main.travel(MAPS[at])
	main.ensure_combat(MAPS[at])
	var a: Arena = main.arenas[MAPS[at]]
	a.heretics.clear()
	a.elite_rest = 0
	a.spawning = at == "ambush"
	if at in ["ambush", "tomb"]:
		a.boss = null  # his room may be next door
	if at == "tomb" and a.tomb == null:
		_wrong("seed %d has no tomb" % world_seed)
		return null
	a.herd = null
	var t: Tally = Tally.new()
	var players: Array[Player] = [main.player]
	for i: int in range(1, order.size()):
		var ally: Player = joined(main, order[i])
		ally.action_impact.connect(_impact.bind(main, a, ally, t))
		players.append(ally)
	var start: Vector2 = Arena.spawn_feet(a.ambush.places[0].floor.get_center()) if at == "ambush" else _at_tomb(a) if at == "tomb" else _beside(a)
	var bots: Array[PlayerBot] = []
	var paladin: PlayerBot = null
	for i: int in players.size():
		var p: Player = players[i]
		var why: String = PlayerBot.dress(p, gear, {&"potion_healing": potions,
			&"potion_poison": poison if p.class_id() == Potions.HERB_CLASS else 0, Config.HERBALIST_MATERIAL_ITEM: herbs if p.class_id() == Potions.HERB_CLASS else 0})
		if not why.is_empty():
			_wrong("%s seed %d: %s" % [p.class_id(), world_seed, why])
			return null
		var place: Vector2 = _near(a, start, i)
		if place == Vector2.INF:
			_wrong("seed %d: no place for %d of them" % [world_seed, players.size()])
			return null
		p.teleport(place)
		var bot: PlayerBot = BossBot.BossPlayer.new(main, a, p, hand, gear, world_seed) if a.boss != null else PlayerBot.new(main, a, p, hand, gear, world_seed)
		bot.react = react
		bot.minds = minds
		bot.cares = minds
		if p.class_id() == "paladin":
			bot.taunts = habit
			paladin = bot
		if a.boss == null:
			bot.stay = p.sim_position
			bot.seeks_from = 30 * Config.NET_TICK_RATE if at == "ambush" else 0
			if at == "tomb" and stays:
				bot.within = a.tomb.floor.grow(1)
		p.hurt.connect(func(_amount: int, down: bool) -> void: t.downs += int(down))
		for c: Dictionary in p.respawn_due.get_connections():  # who is not lifted in time is out of this fight: nobody comes back at the altar
			var back: Callable = c["callable"]
			p.respawn_due.disconnect(back)
		bots.append(bot)
	if at == "tomb":  # as tomb_bot.gd opens it
		a.tomb.press(a, players[0])
		a.tomb.sure -= Tomb.SURE_FROM_TICKS
		for e: EditLog.WorldEdit in a.tomb.press(a, players[0]):
			main.current_world().apply_edit(e)
	if a.boss != null:
		a.boss.wakes_within = INF
	var woke: int = 0
	var out: Dictionary[Player, bool] = {}  # who left the tomb's room
	var had: int = 0
	for tick: int in max_seconds * Config.NET_TICK_RATE:
		if at == "ambush":
			a.spawn_timer = 1  # nobody but the wave
		for bot: PlayerBot in bots:
			bot.play()
		for e: EditLog.WorldEdit in a.step(main.players_on(MAPS[at])):
			main.current_world().apply_edit(e)
		if a.boss != null and not a.boss.sim.awake() and a.boss.sim.alive():
			woke = tick + 1
		if at == "tomb":
			for p: Player in players:
				if not a.tomb.floor.grow(1).has_point(Aim.feet_cell(p.sim_position)):
					out[p] = true
		if paladin != null:
			var p: Player = paladin.player()
			t.gained += maxi(p.skills.resource - had, 0)
			had = p.skills.resource
			t.open += int(p.vitals.alive() and p.skills.cooldown(Skills.Slot.IDENTITY) == 0 and paladin._taunts_whom(true))
		t.seconds = (tick + 1 - woke) * PlayerBot.TICK
		if a.ambush.beaten > 0 if at == "ambush" else _emptied(a) if at == "tomb" else not a.boss.sim.alive():
			t.result = "won"
			break
		if players.all(func(p: Player) -> bool: return not p.vitals.alive()):
			t.result = "down"
			break
	for bot: PlayerBot in bots:
		t.taken.append("%s:%d" % [bot.fight.class_id, bot.fight.taken])
		if a.boss != null and a.boss.record != null:
			t.given.append("%s:%d" % [bot.fight.class_id, a.boss.record.given(bot.player().get_instance_id()) * 100 * bots.size() / a.boss.sim.hp_max])
			t.asked.append("%s:%d/%d/%d" % [bot.fight.class_id, a.boss.record.of(bot.player().get_instance_id(), FightRecord.Did.BLOWS),
				a.boss.record.of(bot.player().get_instance_id(), FightRecord.Did.NEAR), bot.player().bottles_used])
		if at == "tomb" and t.result == "won":  # the parts are given out with the win
			var id: int = bot.player().get_instance_id()
			t.given.append("%s:%d" % [bot.fight.class_id, a.tomb.record.given(id) * Config.VOW_SHARE_PCT / maxi(a.tomb.record.of(id, FightRecord.PART), 1)])
			t.asked.append("%s:%d/%s" % [bot.fight.class_id, a.tomb.record.of(id, FightRecord.Did.BLOWS), "down" if not bot.player().vitals.alive() else "left" if out.has(bot.player()) \
				else Vow.missed(&"unburied", a.tomb.record, id, bot.fight.class_id)])
	root.remove_child(main)
	main.free()
	return t


## Another of `main`'s party, with what the game's own player has.
static func joined(main: Main, class_id: String) -> Player:
	var ally: Player = main.add_ally(class_id, false)
	for on: StringName in [&"potions_on", &"gear_on", &"purify_on", &"third_on"] as Array[StringName]:
		ally.set(on, main.player.get(on))
	ally.party_provider = main.player.party_provider
	ally.arena_provider = main.player.arena_provider
	ally.mark_provider = main._has_mark.bind(ally)
	Main.give_start_weapon(ally, true)
	return ally


func _impact(item: StringName, anim: int, target: Vector2i, main: Main, a: Arena, p: Player, t: Tally) -> void:
	if item == Skills.TAUNT:
		_count_taunt(a, p, t)
	var had: int = p.skills.resource
	lands(item, anim, target, main, a, p)
	if item == Skills.TAUNT:
		t.by_taunt += maxi(p.skills.resource - had, 0)


## What the game does on its own player's impact frames (Main._on_action_impact), for another.
static func lands(item: StringName, anim: int, target: Vector2i, main: Main, a: Arena, p: Player) -> void:
	if Skills.is_skill(item):
		main.skill_impact(p, item)
	elif Potions.is_drink(item):
		main.potion_impact(p, item, anim)
	elif Purify.is_holy_water(item):
		main.holy_water_impact(p, target)
	else:
		if Gear.base(item) == Mining.PICKAXE:
			a.dig_roots(p, item, target)
		if Combat.attack_for(item) != null and (not Combat.is_mining_swing(p.data, item, target) or a.pick_points_at(p, item, p.action_aim)):
			main._attack(p, item)


## Whom the taunt about to land takes off another who is up (Arena.taunt's and BossFight.taunt's own conditions).
func _count_taunt(a: Arena, p: Player, t: Tally) -> void:
	var reach: float = Skills.num_f(Skills.TAUNT, "pull_radius_px" if a.kinds_on else "radius_px")
	var others: Array[int] = []
	for q: Player in p.party():
		if q != p and q.vitals.alive():
			others.append(q.get_instance_id())
	var n: int = 0
	for h: HereticSim in a.heretics:
		n += int(h.alive() and h.has_target and h.state != HereticSim.State.RETURN and others.has(h.target_id) and h.pos.distance_to(p.sim_position) <= reach
			and Combat.line_clear(a.data, Combat.body_point(h.pos), Combat.body_point(p.sim_position)))
	var f: BossFight = a.boss
	var led: bool = f != null and f.sim != null and f.sim.awake() and f.sim.state != BossSim.State.RETURN and others.has(f.sim.target_id) \
		and f.sim.pos.distance_to(p.sim_position) <= reach and Combat.line_clear(a.data, Combat.body_point(f.sim.pos), Combat.body_point(p.sim_position))
	t.taunts += 1
	t.peels += int(n > 0 or led)
	t.peeled += n
	t.boss += int(led)


## The `i`th place to stand round `middle`, on its side of the walls and in the leader's room (INF: there are not so many).
static func _near(a: Arena, middle: Vector2, i: int) -> Vector2:
	var n: int = 0
	for ring: float in [0.0, 18.0, 30.0, 42.0]:
		for turn: int in 8:
			var feet: Vector2 = middle + Vector2(ring, 0).rotated(turn * TAU / 8.0)
			if Movement.can_stand(a.data, feet) and (ring > 0.0 or turn == 0) and Combat.line_clear(a.data, Combat.body_point(middle), Combat.body_point(feet)) \
					and (a.boss == null or a.boss.room.holds(feet)):
				if n == i:
					return feet
				n += 1
	return Vector2.INF


static func _at_tomb(a: Arena) -> Vector2:
	return Arena.spawn_feet(Vector2i(a.tomb.rect.position.x + 1, a.tomb.rect.end.y))


static func _emptied(a: Arena) -> bool:
	return a.data.get_value(WorldData.Layer.PLACEABLE, a.tomb.rect.position) == WorldData.PLACEABLE_TOMB_EMPTY


## A place in the leader's room beside it, as boss2_bot.gd's player has.
static func _beside(a: Arena) -> Vector2:
	for turn: int in 16:
		var feet: Vector2 = a.boss.sim.home + Vector2(0, 56).rotated(turn * TAU / 16.0)
		if a.boss.room.holds(feet) and Movement.can_stand(a.data, feet):
			return feet
	return a.boss.sim.home
