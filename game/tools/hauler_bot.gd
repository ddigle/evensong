extends "res://tools/fight_bot.gd"
## The one who carries the load of the day through the first dungeon (Hauler, Config.HAULER_*): one player alone comes in, walks to where he stands and goes
## after him, with the dashes his breath allows, past everybody else. The dungeon has filled for half a
## minute before.
##   godot --headless --path game --script res://tools/hauler_bot.gd -- (fight_bot.gd's flags) [--maps=old|new] [--chase=dash|walk] [--late=0] [--wait=0] [--alone]
## A line a chase: caught, gone or fell; the seconds since he was seen, how far he got of his way (%), and whether he was caught in his room. --late: so many ticks
## he stands before he goes after him, --wait: so many at least between two dashes (a slow hand, chosen, not measured on anybody: 30 and 90, 45 and 120), neither with --chase=walk. --alone: nobody
## else there. A seed whose dungeon has no way for him is left out.

const FILL_TICKS: int = 30 * 60


## Who goes after him: he is his foe whoever else is there. One who knows (dashes_after) runs him down first, shooting nothing on the way, till he turns; one
## who does not walks after him and does as in any fight.
class Chaser:
	extends "res://tools/player_bot.gd"
	var him: HereticSim = null
	var dashes_after: bool = true
	var late: int = 0  # ticks he stands before he goes after him
	var wait: int = 0  # ticks at least between two dashes after him
	var _saw: int = -1
	var _dashed: int = -100000

	func _pick() -> HereticSim:
		if him == null or not him.alive() or not _a.heretics.has(him):
			return super()
		for h: HereticSim in _a.heretics:  # who stands on his toes first
			if h != him and h.alive() and h.has_target and h.pos.distance_to(_p.sim_position) < 30.0 and him.pos.distance_to(_p.sim_position) > 200.0:
				return h
		return him

	func _act() -> void:
		_foe = _pick()
		if _saw < 0 and him != null and him.flees:
			_saw = _tick
		if _saw >= 0 and _tick - _saw < late and _after_him():
			_p.tick_controls(Vector2i.ZERO, _aim(), true, false, false, TICK, false)
			return
		if not _after_him() or _p.action_anim >= 0 or super._melee() and _far() <= _blow.reach - 3.0:
			super()
			return
		var dir: Vector2i = _best_dir([], _sees())
		var to: Vector2 = _p.sim_position + Vector2(dir).normalized() * DASH_PX
		var dash: bool = dir != Vector2i.ZERO and _p.dash_goes(true) and _far() > DASH_PX and _may_stand(to) and _clear(to) and _tick - _dashed >= wait
		if dash:
			_dashed = _tick
		fight.dashes += int(dash)
		_p.tick_controls(dir, _aim(), true, false, false, TICK, dash)

	func _after_him() -> bool:
		return dashes_after and him != null and _foe == him and him.flees

	## Up to him, whatever he fights with.
	func _want() -> float:
		return 0.0 if _after_him() else super()

	func _melee() -> bool:
		return _after_him() or super()

var _dashes: bool = true
var _late: int = 0
var _wait: int = 0
var _alone: bool = false
var _seen_at: int = -1
var _t: int = 0
var _far: int = 0
var _no_way: bool = false
var _in: Arena = null
## Who is there with him from the first on (hauler_crew_bot.gd): the dungeon fills for as many.
var crew: Array[Player] = []


func title() -> String:
	return "hauler"


func own_flag(flag: String, value: String) -> bool:
	match flag:
		"--maps":
			Village.new_kind = Village.Kind.RIVER if value == "new" else Village.Kind.OAK  # a new map brings the wide dungeons
			return value in ["old", "new"]
		"--chase":
			_dashes = value == "dash"
			return value in ["dash", "walk"]
		"--late":
			_late = value.to_int()
			return value.is_valid_int() and _late >= 0
		"--wait":
			_wait = value.to_int()
			return value.is_valid_int() and _wait >= 0
		"--alone":
			_alone = true
			return true
	return false


func own_wrong() -> String:
	return "--late and --wait are of --chase=dash" if not _dashes and (_late > 0 or _wait > 0) else ""


func map() -> int:
	return Config.MAP_DUNGEON


func player(main: Main, a: Arena, p: Player, hand: String, gear: String, world_seed: int) -> PlayerBot:
	var out: Chaser = Chaser.new(main, a, p, hand, gear, world_seed)
	out.dashes_after = _dashes
	out.late = _late
	out.wait = _wait
	return out


func set_up(a: Arena, p: Player, world_seed: int) -> String:
	max_seconds = 120
	_in = a
	_seen_at = -1
	_t = 0
	_far = 0
	a.rng.seed = world_seed
	a.stats.clear()
	a.hauler = Hauler.new()
	var day: WorldProgress = WorldProgress.new()
	day.day = world_seed
	_no_way = Hauler.of_day(a.data.world_seed, a.data.size, day.day) == null
	a.spawning = true  # or he does not come either
	for t: int in FILL_TICKS:
		if t == FILL_TICKS - 120:
			a.hauler.give(day)
		a.step(crew if not crew.is_empty() else ([p] as Array[Player]))
	a.spawning = not _alone
	if _alone:
		var others: Array[int] = []
		for h: HereticSim in a.heretics:
			if not h.laden:
				others.append(h.id)
		a.remove_heretics(others)
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.vitals.stamina = Config.STAMINA_MAX
	return "" if _no_way or a.hauler.him != null else "he has not come"


func each_tick(a: Arena, bot: PlayerBot) -> void:
	_t += 1
	bot.way_tiles = 8000
	(bot as Chaser).him = a.hauler.him
	var h: Hauler = a.hauler
	if h.him != null and h.does != Hauler.Does.WAITS:
		if _seen_at < 0:
			_seen_at = _t
			bot.fight.note = "seen=%.1f" % (_t * PlayerBot.TICK)
		if h.does != Hauler.Does.FIGHTS and h.way != null:
			_far = maxi(_far, roundi(100.0 * Arena.spawn_feet(h.way.start).distance_to(h.him.pos) / maxf(Arena.spawn_feet(h.way.start).distance_to(Arena.spawn_feet(h.way.end)), 1.0)))
	if h.him == null and _seen_at > 0 or not bot.player().vitals.alive():
		bot.fight.note += " run=%.1f got=%d turned=%d end=%s" % [(_t - _seen_at) * PlayerBot.TICK, _far, a.stat("haulers_turned"),
			"caught" if a.stat("haulers_caught") > 0 else "gone" if a.stat("haulers_gone") > 0 else "fell"]


func won(a: Arena) -> bool:
	return a.stat("haulers_caught") > 0


func lost(p: Player) -> bool:
	return _no_way or not p.vitals.alive() or _in.stat("haulers_gone") > 0
