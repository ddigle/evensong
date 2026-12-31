class_name FirstVisit
extends RefCounted
## The first time anybody of a world is down in the first dungeon (docs/design/foes.md "첫 방문"; ○): what is new there comes one thing after the other. Of who
## carries the load (Hauler), the rooms where steps are heard (Ambush) and those at prayer (Chapel) the first to begin has the other two wait until it is over and
## HOLDS_TICKS more. Whoever of them stands there already is taken off, unless somebody has seen him, and comes again as he ever does; a room that somebody is in
## meanwhile stays quiet till all have left it. Once everybody has gone up again it is as ever, for good: a number by its name (KEY) among the villagers'
## favours (WorldProgress.tales, as LostHare's), if anything began at all.
## Given its world by who runs it (Main alone, SessionHost); without one (a test's or a bot's own arena) nobody waits.

const KEY: StringName = &"below"
const HAULER: StringName = &"hauler"
const AMBUSH: StringName = &"ambush"
const CHAPEL: StringName = &"chapel"
## PROVISIONAL, both: how long the others wait after one is over, and how long one may keep them waiting at most (it may never be over: who was left standing).
const HOLDS_TICKS: int = 20 * 60
const MOST_TICKS: int = 90 * 60
const LOOK_TICKS: int = 10

var progress: WorldProgress = null
## Who began last (empty: nobody yet on this visit), for how long that keeps the others yet, and how long it may still be counted as under way.
var last: StringName = &""
var _rest: int = 0
var _under: int = 0
## The ids of those somebody has had on the screen.
var _seen: Array[int] = []
var _look_in: int = 0


func give(p: WorldProgress) -> void:
	progress = p


func on() -> bool:
	return progress != null and progress.tale(KEY) == 0


func begun(what: StringName) -> void:
	if on():
		last = what
		_rest = HOLDS_TICKS
		_under = MOST_TICKS


## Whether `what` waits for another.
func holds(what: StringName) -> bool:
	return on() and _rest > 0 and what != last


func step(a: Arena, players: Array[Player]) -> void:
	_look_in = maxi(_look_in - 1, 0)
	if on() and _look_in == 0:
		_look_in = LOOK_TICKS
		for h: HereticSim in _waiting(a):
			if not _seen.has(h.id) and players.any(_on_screen.bind(a, h.pos)):
				_seen.append(h.id)
	_under = maxi(_under - 1, 0)
	if _under == 0 or not _under_way(a):
		_rest = maxi(_rest - 1, 0)


## Whether all of `who` may be taken off: nobody sees one of them, nor has before.
func may_go(a: Arena, players: Array[Player], who: Array[HereticSim]) -> bool:
	return not who.any(func(h: HereticSim) -> bool: return _seen.has(h.id) or Ambush._seen(a, players, h.pos))


## Those who stand there and have not begun.
static func _waiting(a: Arena) -> Array[HereticSim]:
	var out: Array[HereticSim] = []
	if a.hauler != null and a.hauler.him != null and a.hauler.does == Hauler.Does.WAITS:
		out.append(a.hauler.him)
	if a.chapel != null and a.chapel.gathered() and a.chapel.prayed == 0:
		out.append_array(a.chapel._all())
	return out


static func _on_screen(p: Player, a: Arena, at: Vector2) -> bool:
	var off: Vector2 = (at - p.sim_position).abs()
	return off.x <= Config.VIEW_SIZE.x / 2.0 and off.y <= Config.VIEW_SIZE.y / 2.0 and Combat.line_clear(a.data, Combat.body_point(p.sim_position), Combat.body_point(at))


func _under_way(a: Arena) -> bool:
	match last:
		HAULER:
			return a.hauler != null and a.hauler.him != null and a.hauler.does != Hauler.Does.WAITS
		AMBUSH:
			return a.ambush != null and a.ambush.fought()
		CHAPEL:
			return a.chapel != null and a.chapel.fought()
	return false


## The map's last player left.
func emptied() -> void:
	if on() and last != &"":
		progress.tales[KEY] = 1
	last = &""
	_rest = 0
