class_name Chapel
extends RefCounted
## The first dungeon's chapel (docs/design/foes.md, 발굴 4; QuietRooms.chapel; Config.CHAPEL_*): an elite priest (● R70: in a room
## nearer the arrival than elites come, an ordinary one with a crystal on him) and his flock at prayer, their
## backs turned, who see nobody until one is hit or someone comes close, so that this time the players strike first. The prayer runs from the
## moment it is first seen, woken or not. Stepped by its arena while someone is on the map; nothing of it is saved (a world read: those who
## were there are ordinary ones, and new ones gather once the elites have rested and the old ones are dead).

var floor: Rect2i = Rect2i()
## The side of the room somebody from the arrival comes in by: they turn their backs to it, and nobody stands in the
## straight way from it to the priest.
var door: Vector2i = Vector2i(0, 1)
var priest: HereticSim = null
var flock: Array[HereticSim] = []
## Ticks of the prayer so far (0: not seen yet; -1: over, broken off or done).
var prayed: int = 0
var rest: int = 0
## How many prayers were broken off here by the priest's death (FirstDeed).
var broken: int = 0
var _fell: bool = false
## The priests a saved world was read with that an earlier flock's may be (elite, or with the crystal): nobody rests for one who has not fallen, and the
## file's rest may be over, so his death starts it here too, or saving and opening would bring the next at once. Looked for once, at the first step.
var _read: Array[HereticSim] = []
var _looked: bool = false
var _hp: Dictionary[int, int] = {}


func gathered() -> bool:
	return priest != null


## How far the prayer has come (0..1; 0: none under way): the circle under the priest.
func fill() -> float:
	return float(prayed) / Config.CHAPEL_PRAYER_TICKS if gathered() and prayed > 0 and priest.alive() else 0.0


## The gold ring on the floor (px; 0: none): it closes on the priest as his prayer nears its end. No blow: nothing in it hurts.
func ring_px() -> float:
	return lerpf(Config.CHAPEL_RING_PX, Config.TILE / 2.0, fill()) if fill() > 0.0 else 0.0


func step(a: Arena, players: Array[Player]) -> void:
	if not _looked:
		_looked = true
		_read = a.heretics.filter(func(h: HereticSim) -> bool: return h.alive() and h.kind == HereticSim.PRIEST and (h.elite or h.bearer) and not gathered())
	for h: HereticSim in _read:
		if not h.alive():
			a.elite_rest = Config.HERETIC_ELITE_REST_TICKS
	_read = _read.filter(func(h: HereticSim) -> bool: return h.alive())
	if gathered() and not a.heretics.has(priest) and flock.all(func(h: HereticSim) -> bool: return not a.heretics.has(h)):
		_over()  # taken off the map whole
	var waits: bool = a.first_visit != null and a.first_visit.holds(FirstVisit.CHAPEL)
	if waits and gathered() and prayed == 0 and _praying() and not _disturbed(a, players) and not _all().any(func(h: HereticSim) -> bool: return Ambush._seen(a, players, h.pos)):
		var ids: Array[int] = []
		for h: HereticSim in _all():
			ids.append(h.id)
		a.remove_heretics(ids)
		_over()
		rest = 0
	if not gathered():
		rest = maxi(rest - 1, 0)
		if rest == 0 and not waits and a.elite_rest == 0 and (a.spawn_timer % Config.NET_TICK_RATE) == 0:
			_gather(a, players)
		return
	if not priest.alive() and not _fell:
		_fell = true
		a.elite_rest = Config.HERETIC_ELITE_REST_TICKS  # now and not as they gather: he may be there unseen for an hour, and the ambushes wait for it
	if _praying() and _disturbed(a, players):
		_wake()
		if prayed == 0 and a.first_visit != null:
			a.first_visit.begun(FirstVisit.CHAPEL)
	if prayed == 0 and _seen(a, players):
		prayed = 1
		if a.first_visit != null:
			a.first_visit.begun(FirstVisit.CHAPEL)
		_tell(a, NetProtocol.Note.CHAPEL_SEEN)
	elif prayed > 0:
		prayed += 1
		if not priest.alive():
			prayed = -1
			_wake()
			broken += 1
			_tell(a, NetProtocol.Note.CHAPEL_BROKEN)
			for h: HereticSim in flock:
				a.stun_heretic(h, Config.CHAPEL_LOST_TICKS)
		elif prayed >= Config.CHAPEL_PRAYER_TICKS:
			prayed = -1
			_wake()
			_tell(a, NetProtocol.Note.CHAPEL_DONE)
			for h: HereticSim in _all():
				if h.alive():
					h.shield = priest.num_i("shield_hp")
					h.shield_ticks = priest.num_i("shield_ticks")
	elif prayed == 0 and not priest.alive():
		prayed = -1
		_wake()
	if _all().all(func(h: HereticSim) -> bool: return not h.alive()):
		_over()


func _tell(a: Arena, note: int) -> void:
	a.told.emit(note, Aim.feet_cell(priest.pos), 0)


func _over() -> void:
	priest = null
	flock.clear()
	_hp.clear()
	rest = Config.CHAPEL_REST_TICKS


func _all() -> Array[HereticSim]:
	var out: Array[HereticSim] = [priest]
	out.append_array(flock)
	return out


## Whether they are at it still: the prayer runs, or one of them is after somebody.
func fought() -> bool:
	return gathered() and (prayed > 0 or _all().any(func(h: HereticSim) -> bool: return h.alive() and h.has_target))


func _praying() -> bool:
	return _all().any(func(h: HereticSim) -> bool: return h.praying)


func _wake() -> void:
	for h: HereticSim in _all():
		h.praying = false


## They come out of nowhere only while nobody sees it: every place free as for any spawn (Arena.stands_ok, lamps_hold) and out of every player's
## sight; and no heretic left in the room, so that those a saved world was read with are not joined by as many again.
func _gather(a: Arena, players: Array[Player]) -> void:
	if a.heretics.any(func(h: HereticSim) -> bool: return h.alive() and floor.has_point(Aim.feet_cell(h.pos))):
		return
	var middle: Vector2 = Arena.spawn_feet(floor.get_center())
	var kinds: Array[StringName] = Config.CHAPEL_FLOCK.duplicate()
	for i: int in (mini(a.people, Config.HERETIC_PLAYERS_MAX) - 1) / 2:
		kinds.append(Config.CHAPEL_FLOCK[i % Config.CHAPEL_FLOCK.size()])
	var at: Array[Vector2] = [middle]
	for i: int in kinds.size():
		at.append(middle + (Vector2(door) * Config.CHAPEL_RING_PX).rotated(TAU * (i + 0.5) / kinds.size()))
	for feet: Vector2 in at:
		if not a.stands_ok(feet, players) or a.lamps_hold(feet) or Ambush._seen(a, players, feet):
			return
	var deep: bool = a.deep_cells().has(floor.get_center())
	priest = a.spawn_heretic(middle, HereticSim.PRIEST, deep)
	priest.bearer = not deep
	flock.clear()
	for i: int in kinds.size():
		flock.append(a.spawn_heretic(at[i + 1], kinds[i]))
	for h: HereticSim in _all():
		h.praying = true
		h.facing = RigData.facing_toward(Vector2(door), Vector2.ZERO)
		_hp[h.id] = h.hp
	prayed = 0
	_fell = false
	a.count("chapels")


## --test-room=chapel: they gather now; where to stand to see them pray without waking them, by the door (not far north of
## them if there is another place: the hotbar would lie over them).
func gather_for_test(a: Arena) -> Vector2:
	_gather(a, [] as Array[Player])
	var middle: Vector2 = Arena.spawn_feet(floor.get_center())
	for below: bool in [false, true]:
		for far: int in [6, 5, 7, 8, 4]:
			for i: int in 16:
				var feet: Vector2 = middle + (Vector2(door) * far * Config.TILE).rotated(TAU * i / 16.0)
				if (below or middle.y - feet.y <= 3.0 * Config.TILE) and Movement.can_stand(a.data, feet) \
						and Combat.line_clear(a.data, Combat.body_point(feet), Combat.body_point(middle)) \
						and _all().all(func(h: HereticSim) -> bool: return h.pos.distance_to(feet) > Config.CHAPEL_WAKE_PX):
					return feet
	return middle


## One of them was hit since they gathered (or is dead, stunned, poisoned: anything that cost it HP), or someone up is close to one.
func _disturbed(a: Arena, players: Array[Player]) -> bool:
	for h: HereticSim in _all():
		if h.hp < _hp.get(h.id, h.hp) or h.stunned():
			return true
		for p: Player in players:
			if p.vitals.alive() and p.sim_position.distance_to(h.pos) <= Config.CHAPEL_WAKE_PX and _clear(a, p, h):
				return true
	return false


func _seen(a: Arena, players: Array[Player]) -> bool:
	return players.any(func(p: Player) -> bool:
		return p.vitals.alive() and p.sim_position.distance_to(priest.pos) <= Config.CHAPEL_SEEN_PX and _clear(a, p, priest))


static func _clear(a: Arena, p: Player, h: HereticSim) -> bool:
	return Combat.line_clear(a.data, Combat.body_point(p.sim_position), Combat.body_point(h.pos))
