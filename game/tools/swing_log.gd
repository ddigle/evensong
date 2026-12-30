extends RefCounted
## --swings of fight_bot.gd: a line for the whole fight on what his plain blows came to, by the kind of foe he was at as he began each, and on what those that keep
## their distance (KEEPERS) did meanwhile.
##   EVENSONG_SWINGS <the fight> at=<kind>:<seconds he was at one>/<blows begun>/<met anybody>/<met that one>,... keepers=<backing off>/<standing>/<at a blow>
## A blow that a priest's shield took all of has met. An arrow or the light lands later: it goes to the last one begun, and a fire of his that burns on
## counts as one of them, so for who strikes from afar the numbers are near and no more. keepers: seconds, of all of them together, while they have somebody and
## are neither struck still nor led by a taunt; standing is whatever is no step away from him: cornered, out of breath, or coming nearer.

const PlayerBot = preload("res://tools/player_bot.gd")
const KEEPERS: Array[StringName] = [HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.PRIEST]
const STEP_PX: float = 0.3


class At:
	extends RefCounted
	var ticks: int = 0
	var begun: int = 0
	var met: int = 0
	var met_it: int = 0


var _a: Arena
var _p: Player
var _bot: PlayerBot
var _afar: bool = false
var _at: Dictionary[StringName, At] = {}
var _open: At = null  # the last blow's, till it meets somebody
var _open_it: At = null  # and till it meets whom it was for
var _for: HereticSim = null
var _flash: Dictionary[int, int] = {}
var _was: Dictionary[int, Vector2] = {}
var _keepers: Array[int] = [0, 0, 0]


func _init(a: Arena, bot: PlayerBot) -> void:
	_a = a
	_bot = bot
	_p = bot.player()
	_p.action_started.connect(_begins)


func _begins(item: StringName, _anim: int, _cell: Vector2i) -> void:
	var blow: Combat.Attack = Combat.attack_for(item)
	var foe: HereticSim = _bot.foe()
	if blow == null or not _p.action_skill.is_empty() or foe == null:
		return
	_afar = blow.kind != Combat.Kind.MELEE
	var at: At = _of(foe.kind)
	at.begun += 1
	_open = at
	_open_it = at
	_for = foe


func _of(kind: StringName) -> At:
	if not _at.has(kind):
		_at[kind] = At.new()
	return _at[kind]


## Before a tick of the fight.
func before() -> void:
	for h: HereticSim in _a.heretics:
		_flash[h.id] = h.flash_ticks
		_was[h.id] = h.pos


func after() -> void:
	if _bot.foe() != null:
		_of(_bot.foe().kind).ticks += 1
	var how: HereticSim.Struck = HereticSim.Struck.AFAR if _afar else HereticSim.Struck.BY_HAND
	for h: HereticSim in _a.heretics:
		if h.hurt_by == _p.get_instance_id() and h.hurt_how == how and h.flash_ticks > _flash.get(h.id, 0):
			if _open != null:
				_open.met += 1
				_open = null
			if _open_it != null and h == _for:
				_open_it.met_it += 1
				_open_it = null
		if not h.kind in KEEPERS or not h.alive() or not h.has_target or h.taunted() or not _was.has(h.id):
			continue
		if h.state == HereticSim.State.ATTACK:
			_keepers[2] += 1
		elif h.state == HereticSim.State.CHASE:
			_keepers[0 if (h.pos - _was[h.id]).dot(_p.sim_position.direction_to(h.pos)) > STEP_PX else 1] += 1


func line(what: String) -> String:
	return "EVENSONG_SWINGS %s at=%s keepers=%s" % [what,
		",".join(_at.keys().map(func(k: StringName) -> String: return "%s:%.1f/%d/%d/%d" % [k, _at[k].ticks * 1.0 / Config.NET_TICK_RATE, _at[k].begun, _at[k].met, _at[k].met_it])),
		"/".join(_keepers.map(func(n: int) -> String: return "%.1f" % (n * 1.0 / Config.NET_TICK_RATE)))]
