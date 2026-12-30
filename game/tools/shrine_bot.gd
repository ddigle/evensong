extends "res://tools/fight_bot.gd"
## One player alone at one of the surface's small shrines (CorruptionSpread, Config.ASH_SHRINE_HP) by day or night: the land has filled for half a minute, he
## starts START_PX off on the altar's side, breaks it, and has won once it is broken and nobody he woke is left near him.
##   godot --headless --path game --script res://tools/shrine_bot.gd -- (fight_bot.gd's flags) [--time=day|night] [--first=foes|shrine] [--alone] [--after]
## --first: whom he goes at while both are there (a foe that stands before him he fights in any case). --alone: nobody comes of himself. --after:
## another of the world's is broken already (Config.WATCH). A line ends with when it
## broke, how many were within sight of it as he set out, how many fell.

const FILL_TICKS: int = 30 * 60
const START_PX: float = 8.0 * Config.TILE
const NEAR_PX: float = 10.0 * Config.TILE


class Breaker:
	extends "res://tools/player_bot.gd"
	var shrine: CorruptionSpread.Source = null
	var shrine_first: bool = false
	## Its hit points and when they last went down: who shoots at it and hits something else goes nearer.
	var _hp_was: int = 0
	var _hit_at: int = 0

	func _pick() -> HereticSim:
		var h: HereticSim = super()
		if h == null or shrine.hp > 0 and h.pos.distance_to(_p.sim_position) > (40.0 if shrine_first else NEAR_PX):
			return null
		return h

	func _at_it() -> bool:
		return _foe == null and shrine.hp > 0

	func _has_foe() -> bool:
		return super() or _at_it()

	func _feet() -> Vector2:
		return shrine.centre_px() + Vector2(0, Config.TILE / 2.0 - 2.0) if _at_it() else super()

	func _aim() -> Vector2:
		return shrine.centre_px() - Vector2(0, Config.SHOT_DRAW_LIFT_PX) if _at_it() else super()  # the aim is measured from where a shot is drawn

	func _stays() -> bool:
		return _at_it() or super()

	func _takes_poison() -> bool:
		return not _at_it() and super()

	func _body() -> float:
		return Config.TILE / 2.0 if _at_it() else super()

	func _want() -> float:
		if not _at_it():
			_hit_at = _tick
			return super()
		if shrine.hp != _hp_was:
			_hp_was = shrine.hp
			_hit_at = _tick
		return maxf(super() - 16.0 * ((_tick - _hit_at) / 120), 20.0)

	func _in_reach() -> bool:
		return _far() <= _blow.reach + 6.0 if _at_it() and _melee() else super()

	## As a shot of his flies; it blocks, so the last of the way to it is not looked at.
	func _sees() -> bool:
		if not _at_it():
			return super()
		var from: Vector2 = Combat.body_point(_p.sim_position)
		return Combat.line_clear(_p.data, from, shrine.centre_px().move_toward(from, 0.75 * Config.TILE))


var _time: String = "day"
var _shrine_first: bool = false
var _alone: bool = false
var _after: bool = false
var _of: CorruptionSpread.Source = null
var _t: int = 0
var _broke: int = -1
var _about: int = 0


func title() -> String:
	return "shrine@%s%s" % [_time, (" alone" if _alone else "") + (" after" if _after else "")]


func own_flag(flag: String, value: String) -> bool:
	match flag:
		"--time":
			_time = value
			return value in ["day", "night"]
		"--first":
			_shrine_first = value == "shrine"
			return value in ["foes", "shrine"]
		"--alone":
			_alone = true
			return true
		"--after":
			_after = true
			return true
	return false


func player(main: Main, a: Arena, p: Player, hand: String, gear: String, world_seed: int) -> PlayerBot:
	var out: Breaker = Breaker.new(main, a, p, hand, gear, world_seed)
	out.shrine = _of
	out.shrine_first = _shrine_first
	return out


func set_up(a: Arena, p: Player, world_seed: int) -> String:
	a.day.pin(_time)
	a.rng.seed = world_seed
	a.stats.clear()
	_t = 0
	_broke = -1
	if a.spread == null or a.spread.standing_shrines().is_empty():
		return "no shrine stands"
	var stand: Array[int] = a.spread.standing_shrines()
	_of = a.spread.sources[stand[world_seed % stand.size()]]
	if _after:
		a.spread.sources[stand[(world_seed + 1) % stand.size()]].hp = 0
	var from: Vector2 = Vector2.ZERO
	var toward: float = _of.centre_px().angle_to_point(a.safe.center)
	for k: int in 32:
		var to: Vector2 = _of.centre_px() + Vector2(START_PX, 0).rotated(toward + TAU / 32.0 * ((k + 1) / 2) * (1 if k % 2 == 0 else -1))
		if Movement.can_stand(a.data, to) and Combat.line_clear(a.data, Combat.body_point(to), Combat.body_point(_of.centre_px().move_toward(to, 1.5 * Config.TILE))):
			from = to
			break
	if from == Vector2.ZERO:
		return "no ground before the shrine"
	p.teleport(from)
	a.spawning = not _alone
	if not _alone:
		for t: int in FILL_TICKS:
			a.step([p] as Array[Player])
			p.vitals.hp = Config.PLAYER_HP_MAX
	_about = a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and h.pos.distance_to(_of.centre_px()) <= NEAR_PX).size()
	p.teleport(from)
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.vitals.stamina = Config.STAMINA_MAX
	return ""


func each_tick(a: Arena, bot: PlayerBot) -> void:
	_t += 1
	if _of.hp <= 0 and _broke < 0:
		_broke = _t
	bot.fight.note = "broke=%.1f about=%d fell=%d" % [_broke * PlayerBot.TICK if _broke >= 0 else -1.0, _about, a.stat("killed")]


func won(a: Arena) -> bool:
	return _of.hp <= 0 and not a.heretics.any(func(h: HereticSim) -> bool: return h.alive() and h.has_target and h.pos.distance_to(_of.centre_px()) <= 1.5 * NEAR_PX)
