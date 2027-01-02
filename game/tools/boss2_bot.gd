extends "res://tools/fight_bot.gd"
## One player alone against the corrupted saint (Config.BOSS2) or, with --boss=leader, the heretics' leader in the first dungeon (Config.BOSS), or, with
## --boss=demon, the third dungeon's (Config.BOSS3), to tune their HP: he starts beside it, it wakes, and the time counts from there.
##   godot --headless --path game --script res://tools/boss2_bot.gd -- [--boss=saint|leader|demon] [--hp=2100] [--water=3] [--heeds=slam,cross] [--digs] [--max-seconds=600] (and fight_bot.gd's flags)
## Its lines end with what is left of it, when (seconds) it was at half its health, the blows it took and how often it was left alone and healed (such a
## fight's time says nothing), what the vows on it ask (Config.VOWS): the blows he took and those he dashed through, as the vow counts them (since it woke last, and the one that felled him is not in), then what each of its attacks cost him (by=attack:blows/HP lost; others: the called ones, and what the arena counts, a
## pool's pulses too) and the last that hurt him, and what the screen says felled him (Player.felled_by) and cost him the most, where it says so (Player.worst). --water: holy water. --heeds: those of its attacks that an ordinary hand minds every time, whatever --minds says
## (the saint's slam, cross, scatter, debris; the leader's cleave, bolt, burn, debris; the demon's crush, fan, embers, debris; own: the slam, the cleave or the crush; called: whatever is not its own, the called ones' blows; with --minds=0 he knows these and no other); he still starts a swing before them as often as --cares lets him, and may be in one as they come.
##
## Besides what every bot's player does he sees the warnings of the leader's own (circles, beams, fire bolts, the blow round itself, the pillars), keeps
## out of its pools, steps back while the saint stands on one so that it walks off it (or pours holy water there), and holds his blow while it is about to
## start something. The called ones go first. The miner works on a pillar he happens to stand at, and on the nearest while the saint is on a pool. --digs: he
## fells them himself, one at a time: he leaves it a blow from falling and fights beside it till the boss is under it, and where one swing or skill reaches both
## he takes that way. pillars= how many he broke/how many came down on the boss.

const NEAR_MELEE: float = 100.0  # a called one within this goes before the leader
const NEAR_RANGED: float = 140.0
const KEYS: int = 1000000000000  # the keys of its threats: so many to each kind of attack
## Which those are, by the names the fight counts them by (BossFight._hurt_player); called: all that is not its own (the called ones', all below the first of its own).
const SAINTS: Dictionary[String, int] = {"called": 0, "own": 8, "slam": 8, "scatter": 4, "cross": 5, "debris": 6}
const LEADERS: Dictionary[String, int] = {"called": 0, "own": 8, "cleave": 8, "burn": 4, "bolt": 7, "debris": 6}
const DEMONS: Dictionary[String, int] = {"called": 0, "own": 8, "crush": 8, "embers": 4, "fan": 5, "debris": 6}
const HEEDS: Dictionary[String, Dictionary] = {"leader": LEADERS, "saint": SAINTS, "demon": DEMONS}
const MAPS: Dictionary[String, int] = {"leader": Config.MAP_DUNGEON, "saint": Config.MAP_DUNGEON2, "demon": Config.MAP_DUNGEON3}
const LURE_COST: float = 0.05  # a px from the pillar that waits for the boss, where he picks his place
const CLOSE_PX: float = 60.0  # who shoots minds the leader's own blow from here on

var boss: String = "saint"
var boss_hp: int = 0
var water: int = Config.BOSS2_TEST_KIT[&"holy_water"]
var heeds: PackedStringArray = []
var digs: bool = false


func _init() -> void:
	max_seconds = 600
	gears = ["iron", "silver"]


func own_flag(flag: String, value: String) -> bool:
	match flag:
		"--boss":
			boss = value
			return HEEDS.has(value)
		"--hp":
			boss_hp = value.to_int()
			return boss_hp > 0
		"--water":
			water = value.to_int()
			return water >= 0
		"--heeds":
			heeds = value.split(",", false)
			return not heeds.is_empty()
		"--digs":
			digs = true
			return true
		"--max-seconds":
			max_seconds = value.to_int()
			return max_seconds > 0
	return false


func own_wrong() -> String:
	for one: String in heeds:
		if not HEEDS[boss].has(one):
			return "--heeds=%s: the %s has %s" % [one, title(), ", ".join(HEEDS[boss].keys())]
	return ""


func title() -> String:
	return boss


func map() -> int:
	return MAPS[boss]


func set_up(a: Arena, p: Player, _world_seed: int) -> String:
	var f: BossFight = a.boss
	if f == null or f.sim == null:
		return "no leader here"
	for i: int in p.inventory.hotbar_size:
		if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == &"holy_water":
			p.inventory.remove(i, p.inventory.stack_at(i).count)
	p.inventory.add(&"holy_water", water)
	f.wakes_within = INF  # the fight is what is measured, from the first tick
	for turn: int in 16:
		var at: Vector2 = f.sim.home + Vector2(0, 56).rotated(turn * TAU / 16)
		if f.room.holds(at) and Movement.can_stand(p.data, at):
			p.teleport(at)
			return ""
	return "no place beside it"


func player(main: Main, a: Arena, p: Player, hand: String, gear: String, world_seed: int) -> PlayerBot:
	var b: BossPlayer = BossPlayer.new(main, a, p, hand, gear, world_seed)
	b.digs = digs
	for one: String in heeds:
		var kind: int = HEEDS[boss][one]
		b.heeds.append(kind)
	return b


func each_tick(a: Arena, bot: PlayerBot) -> void:
	var f: BossFight = a.boss
	var b: BossPlayer = bot
	if not b.woke:
		b.from_tick = b.now()
		if f.sim.awake():
			b.woke = true
			if boss_hp > 0:  # the whole fight (its half, the debris) reads hp_max
				f.sim.hp_max = boss_hp
				f.sim.hp = boss_hp
	if f.sim.phase >= 2 and b.half_at < 0.0:
		b.half_at = b.fight.seconds
	b.fight.damage = f.stat("boss_damage")
	b.name_blows()
	var id: int = b.player().get_instance_id()
	b.fight.note = ("" if boss != "demon" else "fires=%d doused=%d smothered=%d kept=%d capped=%d " % [f.stat("fires"), a.stat("fires_doused"), f.stat("fires_smothered"),
		f.stat("fires_kept_off"), f.stat("fires_capped")]) + "pillars=%d/%d boss_hp=%d half_at=%.0f hits=%d resets=%d blows=%d near=%d by=%s last=%s felled=%s worst=%s" % [f.stat("pillars_broken"), f.stat("debris_boss"), f.sim.hp, b.half_at, f.stat("boss_hits"), f.stat("resets"),
		f.record.of(id, FightRecord.Did.BLOWS) if f.record != null else 0, f.record.of(id, FightRecord.Did.NEAR) if f.record != null else 0,
		",".join(b.blows.keys().map(func(k: String) -> String: return "%s:%d/%d" % [k, b.blows[k].x, b.blows[k].y])), b.last_blow, b.player().felled_by, b.player().worst]


func won(a: Arena) -> bool:
	return not a.boss.sim.alive()


class BossPlayer:
	extends PlayerBot
	var woke: bool = false
	var half_at: float = -1.0
	## What hurt him: how often, and the HP of it.
	var blows: Dictionary[String, Vector2i] = {}
	var last_blow: String = ""
	var _hurt_by: PackedInt32Array = []
	var _hp_was: int = 0
	var _told: Dictionary[String, int] = {}
	var _f: BossFight
	## The pillar the miner works on now (-1: none).
	var _pillar: int = -1
	## A miner who brings the pillars down on it himself.
	var digs: bool = false
	## The kinds of its attacks (HEEDS) he minds every time.
	var heeds: PackedInt64Array = []
	## The volley under way, or its bolts in the air: one decision to dash for all of them.
	var _volley: int = 0

	func _init(main: Main, a: Arena, p: Player, hand: String, gear: String, world_seed: int) -> void:
		super(main, a, p, hand, gear, world_seed)
		_f = a.boss
		_hp_was = p.vitals.hp
		p.hurt.connect(func(amount: int, _down: bool) -> void: _hurt_by.append(mini(amount, _hp_was)))  # the last blow takes no more than is left

	func now() -> int:
		return _tick

	## Gives what hurt him since the last look the name the fight counted it by; it counts right after the blow, in the same order.
	func name_blows() -> void:
		var names: PackedStringArray = []
		for key: String in _f.stats:
			if key.begins_with("player_hits_"):
				for i: int in _f.stat(key) - _told.get(key, 0):
					names.append(key.trim_prefix("player_hits_"))
				_told[key] = _f.stat(key)
		for i: int in _hurt_by.size():
			last_blow = names[i] if names.size() == _hurt_by.size() else "others" if names.is_empty() else "mixed"
			blows[last_blow] = blows.get(last_blow, Vector2i.ZERO) + Vector2i(1, _hurt_by[i])
		_hurt_by.clear()
		_hp_was = _p.vitals.hp

	# --- whom he is at: a called one near him, the miner's pillar, else the leader -------------------------------------

	func _pick() -> HereticSim:
		var best: HereticSim = null
		var least: float = NEAR_MELEE if _melee() else NEAR_RANGED
		for h: HereticSim in _a.heretics:
			var far: float = h.pos.distance_to(_p.sim_position) - (SWITCH_PX if h == _foe else 0.0)
			if h.alive() and _shows(h.pos) and far < least:
				least = far
				best = h
		_pillar = _next_pillar() if best == null else -1
		return best

	func _at_leader() -> bool:
		return _foe == null and _pillar < 0

	func _has_foe() -> bool:
		return _foe != null or _f.sim.alive()

	func _feet() -> Vector2:
		return _foe.pos if _foe != null else _f.pillars[_pillar].centre() if _pillar >= 0 else _f.sim.pos

	func _aim() -> Vector2:
		return _f.aim_point() if _at_leader() else Combat.body_centre(_feet())

	func _stays() -> bool:
		return _foe == null or super()

	func _takes_poison() -> bool:
		return super() if _foe != null else _at_leader() and _f.sim.awake() and _f.sim.poison_ticks <= 0 and not _f.warded()

	func _falls_to(damage: int, reach: float) -> bool:
		return super(damage, reach) if _foe != null else _at_leader() and _f.sim.hp <= damage

	func _in_reach() -> bool:
		if _foe != null or not _melee():
			return super()
		if _pillar >= 0:
			return _f.pillars_in_arc(_p.sim_position, _swing_way(), _blow.reach, _blow.arc_deg).has(_pillar)
		var dir: Vector2 = _p.sim_position.direction_to(_feet())
		return _f.in_arc(_p.sim_position, dir, _blow.reach, _blow.arc_deg)

	func _at() -> Vector2:
		return Combat.aim_origin(_p.sim_position) + _swing_way() * 24.0 if _pillar >= 0 else super()

	## The way he swings at his pillar: who digs takes one that meets the boss as well, if there is one.
	func _swing_way() -> Vector2:
		var to: Vector2 = _p.sim_position.direction_to(_feet())
		for part: float in [0.5, 0.25, 0.75, 0.0, 1.0] as Array[float]:
			var way: Vector2 = to.slerp(_p.sim_position.direction_to(_f.sim.pos), part)
			if digs and _meets_both(way, _blow.reach, _blow.arc_deg):
				return way
		return to

	func _meets_both(way: Vector2, reach: float, arc_deg: float) -> bool:
		return _f.in_arc(_p.sim_position, way, reach, arc_deg) and _f.pillars_in_arc(_p.sim_position, way, reach, arc_deg).has(_pillar)

	## At a pillar: a skill that reaches the boss as well.
	func _worth_both(id: StringName) -> bool:
		var radius: float = Skills.num_f(id, "radius_px")
		match id:
			&"heavy_strike":
				return _meets_both(_swing_way(), Skills.num_f(id, "reach_px"), Skills.num_f(id, "arc_deg"))
			&"ground_slam":
				return _f.sim.pos.distance_to(_p.sim_position) <= radius - 4.0 and _feet().distance_to(_p.sim_position) <= radius
			&"rockfall":
				return _f.sim.pos.distance_to(_feet()) <= radius - 6.0
		return false

	func _want() -> float:
		if _pillar >= 0:
			return 16.0
		if _foe == null and _f.warded() and _f.sim.state != BossSim.State.ATTACK:
			return 46.0 if _melee() else 110.0  # it comes after him, off its pool
		if minds < 1.0 and _f.saintly() and _backs_off() and _out_of_it():
			return BossSim.attack_num(_own_blow(), "radius_px") + 6.0  # 38 is inside the slam and the crush
		return 38.0 if _backs_off() else super()

	## A fighter out of reach of what it is about to start. One who is out of it already and did not mind this blow waits for it too: he does not walk
	## back into it (the ordinary hand minds them all, and is kept out by the blow itself; one who does not know it at all walks in).
	func _backs_off() -> bool:
		return _at_leader() and _melee() and _careful() and (_soon() or minds < 1.0 and _out_of_it())

	func _out_of_it() -> bool:
		var blow: BossSim.Attack = _own_blow()
		return (minds > 0.0 or heeds.has(SAINTS["own"])) and _f.sim.state == BossSim.State.ATTACK and _f.sim.attack == blow and _f.sim.state_ticks <= BossSim.strike_tick(blow) \
			and _f.sim.pos.distance_to(_p.sim_position) > BossSim.attack_num(blow, "radius_px" if _f.saintly() else "reach_px")

	func _keeps_off() -> bool:
		return super() or _backs_off() or _careful() and _at_leader() and _f.warded() and _f.sim.state != BossSim.State.ATTACK

	func _body() -> float:
		return _f.sim.own("melee_bonus_px") if _at_leader() else 0.0

	func _sees() -> bool:
		return _pillar >= 0 or super()

	func _may_stand(at: Vector2) -> bool:
		return super(at) and (_down_one != null or _f.room.holds(at) or not _f.room.holds(_p.sim_position))

	func _place_cost(at: Vector2) -> float:
		var ripe: int = _ripe() if digs else -1
		if ripe >= 0 and not _f.sim.stunned():
			return at.distance_to(_f.pillars[ripe].centre()) * LURE_COST
		return at.distance_to(_f.room.floor_px().get_center()) * 0.01

	## The pillar that is one blow from falling (-1: none).
	func _ripe() -> int:
		for i: int in _f.pillars.size():
			if _f.pillars[i].whole() and _f.pillars[i].hits >= BossFight.Pillar.hits_per_state() * 3 - 1:
				return i
		return -1

	## The miner's: one a blow from falling with the leader under it; else, while the saint is on a pool (its blows halved) or he digs, the nearest not yet that far.
	func _next_pillar() -> int:
		if _p.class_id() != "miner" or _f.sim.stunned() or _f.sim.exposed():
			return -1
		var best: int = -1
		var least: float = INF
		var ripe: int = _ripe() if digs else -1
		for i: int in _f.pillars.size():
			var q: BossFight.Pillar = _f.pillars[i]
			if not q.whole() or ripe >= 0 and i != ripe:
				continue
			var far: float = q.centre().distance_to(_p.sim_position)
			if q.hits >= BossFight.Pillar.hits_per_state() * 3 - 1:
				if far > 60.0 or q.centre().distance_to(_f.sim.pos) > q.fall_radius - 6.0:
					continue
				far -= 1000.0
			elif not _f.warded() and far > 24.0 and not (digs and _f.sim.awake()):
				continue
			if far < least:
				least = far
				best = i
		return best

	# --- what it does ------------------------------------------------------------------------------------------------

	## Its blow round itself, warned by its body alone.
	func _own_blow() -> BossSim.Attack:
		return BossSim.Attack.CRUSH if _f.id == BossSim.DEMON else BossSim.Attack.SLAM if _f.saint() else BossSim.Attack.CLEAVE

	## It is about to start something, or just did and he has not seen what: who is close to it keeps ready (with the breath for a dash he still swings when
	## the swing ends a dash before a blow started now would land).
	func _soon(swing: int = _swing_ticks()) -> bool:
		if _f.sim.stunned() or not _melee() and _f.sim.pos.distance_to(_p.sim_position) > CLOSE_PX:
			return false
		if _f.sim.state == BossSim.State.ATTACK:
			return _f.sim.state_ticks < react
		var spare: int = BossSim.strike_tick(_own_blow()) - 14 if _p.vitals.stamina >= _p.dash_cost() else 12
		return _f.sim.state == BossSim.State.CHASE and _f.sim.recover < swing - spare

	func _swing_ticks() -> int:
		return Player.action_ticks(ItemDB.get_def(_weapon).action) / (Config.THIEF_PACE if Thief.blades(_p, _weapon) else 1)

	func _may_begin() -> bool:
		return not (_careful() and _soon())

	func _threats() -> Array[Threat]:
		var out: Array[Threat] = super()
		if not dodges:
			return out
		for c: BossFight.Circle in _f.circles:
			if not c.erupted and _seen(4000000000000 + c.id, c.pos):
				var laid: Threat = _circle(4000000000000 + c.id, c.left(), c.damage, c.pos, c.radius)
				laid.act = 4500000000000 + _tick - c.age  # those laid together are one attack
				out.append(laid)
		for b: BossFight.Beam in _f.beams:
			if not b.struck and _seen(5000000000000 + b.id, b.from):
				var t: Threat = _circle(5000000000000 + b.id, b.telegraph - b.age, 20.0, b.from + Vector2(0.0, Config.FEET_HEIGHT / 2.0), 0.0)
				t.act = 5500000000000 + _tick - b.age
				t.shape = Threat.Shape.LINE
				t.dir = b.dir
				t.length = b.length
				t.half = b.half_width + 2.0
				out.append(t)
		for i: int in _f.pillars.size():
			if _f.pillars[i].falling >= 0 and (not eyes.is_valid() or _seen(6500000000000 + i, _f.pillars[i].centre())):
				out.append(_circle(6000000000000 + i, _f.pillars[i].falling, 20.0, _f.pillars[i].centre(), _f.pillars[i].fall_radius))
		if _f.sim.state == BossSim.State.ATTACK and _f.sim.attack == BossSim.Attack.VOLLEY:  # its lanes
			var to_go: int = BossSim.strike_tick(BossSim.Attack.VOLLEY) - _f.sim.state_ticks
			if to_go > 0:
				_volley = 7000000000000 + _tick - _f.sim.state_ticks
			if to_go > 0 and _seen(_volley, _f.sim.pos):
				for dir: Vector2 in _f.sim.volley_dirs:
					out.append(_shot(_volley, to_go, BossSim.attack_num(BossSim.Attack.VOLLEY, "damage"), Combat.body_point(_f.sim.pos), dir,
						BossSim.attack_num(BossSim.Attack.VOLLEY, "range_px"), BossSim.attack_num(BossSim.Attack.VOLLEY, "speed"), false))
		for q: BossFight.Bolt in _f.bolts:
			if not q.done and (not eyes.is_valid() or _since.has(_volley) or _seen(7500000000000 + q.id, q.pos)):
				out.append(_shot(_volley, 0, q.damage, q.pos, q.dir, q.left * q.speed * TICK, q.speed, false))
		var blow: BossSim.Attack = _own_blow()
		var left: int = BossSim.strike_tick(blow) - _f.sim.state_ticks
		var key: int = 8 * KEYS + _tick - _f.sim.state_ticks
		if _f.sim.state == BossSim.State.ATTACK and _f.sim.attack == blow and left >= 0 and _seen(key, _f.sim.pos):
			out.append(_circle(key, left, 24.0, _f.sim.pos, BossSim.attack_num(blow, "radius_px") if _f.saintly() else BossSim.attack_num(blow, "reach_px")))
		return out

	func _sure(t: Threat) -> bool:
		return Array(heeds).any(func(kind: int) -> bool: return t.key < 4 * KEYS if kind == 0 else t.key >= kind * KEYS and t.key < (kind + 1) * KEYS)

	# --- his skills and his water ------------------------------------------------------------------------------------

	func _taunts_whom(off_another: bool) -> bool:
		return super(off_another) or _f.sim.awake() and _f.sim.state != BossSim.State.RETURN and _clear(_f.sim.pos) and _shows(_f.sim.pos) \
			and _f.sim.pos.distance_to(_p.sim_position) <= _taunt_px() and (not off_another or _is_another(_f.sim.target_id))

	func _worth(id: StringName, sees: bool) -> bool:
		if _at_leader():
			if _f.warded() and not id in [&"heal", &"blessing", &"healing_mist", &"guardian_oath", &"taunt"]:
				return false
			if _careful() and id in [Thief.FLURRY, Thief.FINISHER] and _soon(Player.action_ticks(Skills.anim(id))):
				return false  # these hold him twice as long as his blade
			if id == &"star_rain":
				return _a.casts.marked(_p, _f.sim) and _shows(_f.sim.pos)
		return not _wastes(id) and (super(id, sees) if _pillar < 0 else digs and _worth_both(id))

	## It would bring down the pillar he keeps (_ripe) with the boss not under it: these meet the pillars too, whoever they are for.
	func _wastes(id: StringName) -> bool:
		var ripe: int = _ripe() if digs and _at_leader() else -1
		if ripe < 0 or _f.pillars[ripe].centre().distance_to(_f.sim.pos) <= _f.pillars[ripe].fall_radius - 4.0:
			return false
		match id:
			&"ground_slam":
				return _f.pillars_in_circle(_p.sim_position, Skills.num_f(id, "radius_px") + 2.0).has(ripe)
			&"heavy_strike":
				return _f.pillars_in_arc(_p.sim_position, _p.sim_position.direction_to(_feet()), Skills.num_f(id, "reach_px"), Skills.num_f(id, "arc_deg")).has(ripe)
			&"rockfall":
				return _f.pillars[ripe].centre().distance_to(_f.sim.pos) <= Skills.num_f(id, "radius_px") + 12.0
		return false

	## The cell to pour holy water on so that the pools under the saint go (no cell: none left, or out of reach).
	func _pour_at() -> Vector2i:
		if _at_leader() and _f.warded() and slot_of(_p.inventory, &"holy_water") >= 0:
			for pool: Arena.Fire in _a.pools:
				if pool.pos.distance_to(_f.sim.pos) > pool.radius:
					continue
				for d: Vector2i in DIRS:
					var c: Vector2i = Aim.feet_cell(pool.pos) + d
					if Purify.holy_water_refusal(_p.data, _p.sim_position, c).is_empty() \
							and Purify.pool_on(Vector3(pool.pos.x, pool.pos.y, pool.radius), Purify.holy_water_area(c)):
						return c
		return Walls.NO_CELL

	func _uses(due: int) -> Vector2:
		var c: Vector2i = _pour_at()
		if c == Walls.NO_CELL or not _lands(Purify.impact_tick(), Config.HOLY_WATER_ANIM, due):
			return Vector2.INF
		_p.inventory.select(slot_of(_p.inventory, &"holy_water"))
		return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
