class_name VillagerFolk
extends RefCounted
## R92: the oak village's people on one machine: a plan, a hold and a view for each entry of the layout's `villagers`. The caller (Main) makes
## one when the surface's picture is set up, steps it once a tick and asks who stands in F's reach. Pictures only: no save, no wire.
##
## While the altar is off the village's plaza (altar_at) they live their away days (Villagers.away_entry). Whoever such a change, or a house that has
## just risen, puts somewhere else at once fades out where it was and in where it is (_eased); nobody pops up.

## PROVISIONAL (by eye): how much nearer another must be to take the name.
const NAME_KEEP_PX: float = 6.0

## The plans they live by now (null: that one stays in, the altar being on its door).
var plans: Array[Villagers.Plan] = []
var views: Array[VillagerView] = []
var _named: StringName = &""  # whose name is shown
var holds: Array[Villagers.Hold] = []
## The village's cell (0, 0) in world px.
var origin: Vector2 = Vector2.ZERO
var _entries: Array[Dictionary] = []
## The altar's own place in the village, and where it stood when the plans were last made (village cells; no area: carried).
var _home: Rect2i = Rect2i()
var _altar: Rect2i = Rect2i()
## Who dances tonight (Feast), by number; none on other evenings.
var _ring: Array[int] = []
## When it rains today (Weather.rains).
var _rains: Array[Vector2i] = []
## Whether today is a new world's first, where its player came into it (village px), and till when those who live there wait for him (VillagerHello.waits).
var _first: bool = false
var _player: Vector2 = Vector2.ZERO
var _waits: int = Config.VILLAGER_WELCOME_LAST
## Who goes to a lamp this evening (LampHelp).
var _errands: Array[LampHelp.Errand] = []
## What each showed last (null: nothing yet) and the clock then.
var _last: Array[Villagers.Spot] = []
var _ticks: int = 0
## Who says hello (VillagerHello) or is glad of what he got, by number: for how many ticks now (below 0: he will hop).
var _hails: Dictionary[int, int] = {}


## Puts the villagers of `entries` (the layout's) under `parent` (the y-sorted entities) for a village whose cell (0, 0) lies on map cell
## `at` and whose altar place is village cell `altar`, in the world of `world_seed`.
func setup(parent: Node2D, entries: Array, at: Vector2i, altar: Vector2i, world_seed: int = 0) -> void:
	clear()
	origin = Vector2(at * Config.TILE)
	_home = Rect2i(altar, Config.ALTAR_FOOTPRINT)
	_altar = _home
	for e: Variant in entries:
		var entry: Dictionary = e
		var p: Villagers.Plan = Villagers.plan(entry, altar)
		if not VillagerTalk.knows(p.id):
			push_error("VillagerFolk: no villager '%s'" % p.id)
			continue
		var v: VillagerView = VillagerView.new(p.id)
		v.face = Villagers.face_of(world_seed, p.id)
		parent.add_child(v)
		_entries.append(entry)
		_last.append(null)
		plans.append(p)
		views.append(v)
		holds.append(Villagers.Hold.new())


func clear() -> void:
	for v: VillagerView in views:
		if is_instance_valid(v):
			v.queue_free()
	plans.clear()
	_entries.clear()
	_last.clear()
	views.clear()
	holds.clear()
	_hails.clear()
	_rains = []
	_errands = []
	_first = false
	_waits = Config.VILLAGER_WELCOME_LAST


## The altar stands on map cells `rect` now (no area: it is carried): asked every tick, new plans only when it moved.
func altar_at(rect: Rect2i) -> void:
	if rect.has_area():
		rect.position -= Vector2i(origin) / Config.TILE
	if rect == _altar:
		return
	_altar = rect
	_plan_all()


## Whether the evening is a Feast's (`on`), with the groups `raised` standing: asked every tick, new plans only when it changes. True when they dance.
func dance(on: bool, raised: Array[StringName]) -> bool:
	var ring: Array[int] = []
	if on and _altar == _home:
		for i: int in _entries.size():
			if _is_here(i, raised):
				ring.append(i)
	if ring.size() < Feast.LEAST:
		ring.clear()
	if ring != _ring:
		_ring = ring
		_plan_all()
	return not _ring.is_empty()


## It rains from when to when today (Weather.rains): asked now and then, new plans only when it changes.
func rain_at(rains: Array[Vector2i]) -> void:
	if rains != _rains:
		_rains = rains
		_plan_all()


## Who goes to a lamp this evening (LampEvening.errands): asked every tick, new plans only when it changes.
func light(errands: Array[LampHelp.Errand]) -> void:
	if errands != _errands:
		_errands = errands.duplicate()
		_plan_all()


## Whether today is a new world's first (`on`), whose player came into it at `player` (world px) and is waited for till tick `until` (VillagerHello.waits):
## asked every tick, new plans only when it changes.
func first_day(on: bool, player: Vector2, until: int = Config.VILLAGER_WELCOME_LAST) -> void:
	if on == _first and (until == _waits or not on):
		return
	_first = on
	_player = player - origin
	_waits = until
	_plan_all()


func _is_here(i: int, raised: Array[StringName]) -> bool:
	var group: StringName = StringName(str(_entries[i].get("group", "")))
	return group.is_empty() or raised.has(group)


func _plan_all() -> void:
	var places: PackedVector2Array = []
	for i: int in _ring:
		var evening: Array = _entries[i]["evening"]
		places.append(Villagers.feet(Villagers._cell(evening[evening.size() - 1])))
	var spread: PackedFloat32Array = Feast.spread(places, (Vector2(_home.position) + Vector2(_home.size) / 2.0) * Config.TILE)
	for i: int in plans.size():
		if _altar == _home:
			var k: int = _ring.find(i)
			plans[i] = Villagers.plan(_entries[i], _home.position, Config.NET_TICK_RATE, false, spread[k] if k >= 0 else NAN)
			if _first and plans[i].group.is_empty():
				Villagers.welcome(plans[i], _entries[i], _player, _waits)
			Villagers.keep_dry(plans[i], _entries[i], _rains, i)
			for e: LampHelp.Errand in _errands:
				if e.id == plans[i].id:
					Villagers.light(plans[i], _entries[i], e)
			continue
		var away: Dictionary = Villagers.away_entry(_entries[i], _altar)
		plans[i] = Villagers.plan(away, _home.position, Config.NET_TICK_RATE, true) if not away.is_empty() else null
		if plans[i] != null:
			Villagers.keep_dry(plans[i], away, _rains, i)


## Once a tick: everyone where the clock's `ticks` puts them. `raised`: the ids of the groups that stand (a villager of another is not here
## yet). `player_feet`: this machine's player on the surface (world px), Vector2.INF when it is not there, down or busy.
func step(ticks: int, raised: Array[StringName], player_feet: Vector2 = Vector2.INF) -> void:
	var jumped: bool = absi(posmod(ticks - _ticks + DayClock.cycle() / 2, DayClock.cycle()) - DayClock.cycle() / 2) > Villagers.Hold.JUMP_TICKS
	_ticks = ticks
	for i: int in views.size():
		if not is_instance_valid(views[i]):
			continue
		var here: bool = plans[i] != null and _is_here(i, raised)
		var reach: float = _hello_px(i) + Config.TILE if _hails.has(i) else Config.VILLAGER_TALK_PX
		var s: Villagers.Spot = holds[i].step(plans[i], ticks, player_feet - origin if here else Vector2.INF, reach) if plans[i] != null else Villagers.Spot.new()
		if not here:
			s.outdoors = false
			s.shown = 0.0
		if _last[i] != null and not jumped:
			s = _eased(_last[i], s)
		s.does = &""
		if s.works != Villagers.IDLE and not _hails.has(i) and not views[i].bubble.talking() and VillagerWork.seen(views[i]):
			s.does = VillagerWork.WORK
			s.facing = s.works
		if _hails.has(i):
			s.hop = maxf(s.hop, VillagerHello.hop(_hails[i]))
			_hails[i] += 1
			if _hails[i] >= VillagerHello.TURN_TICKS:
				_hails.erase(i)
		_last[i] = s
		views[i].show_spot(s, origin)
	_name_nearest(player_feet)


## The name over the nearest one's head only: by the altar three stand so close that their names lay over each other. The one named keeps it
## until another is NAME_KEEP_PX nearer.
func _name_nearest(player_feet: Vector2) -> void:
	var best: VillagerView = null
	var least: float = Config.HEAD_NAME_RANGE_PX
	for i: int in views.size():
		var v: VillagerView = views[i]
		if not is_instance_valid(v) or not v.visible or _last[i] != null and _last[i].dances:
			continue  # in the ring they pass by one after the other
		var far: float = v.position.distance_to(player_feet) - (NAME_KEEP_PX if v.id == _named else 0.0)
		if far <= least:
			least = far
			best = v
	_named = best.id if best != null else &""
	for v: VillagerView in views:
		if is_instance_valid(v):
			v.show_name(v == best, player_feet)


## Their names' tags, shown or not.
func tags() -> Array[HeadName]:
	var out: Array[HeadName] = []
	for v: VillagerView in views:
		if is_instance_valid(v):
			out.append(v.tag)
	return out


## Whether villager `id` lives here by now and is out of doors.
func outside(id: StringName) -> bool:
	for i: int in views.size():
		if is_instance_valid(views[i]) and views[i].id == id:
			return views[i].visible and _last[i] != null and _last[i].shown >= 1.0
	return false


## Whether villager `id` is seen within `within` of `at` (world px).
func stands_by(id: StringName, at: Vector2, within: float) -> bool:
	return views.any(func(v: VillagerView) -> bool: return is_instance_valid(v) and v.id == id and v.visible and v.position.distance_to(at) <= within)


## Villager `id`'s name shown in place of the nearest's, as that would be (not while it speaks, nor in the ring), to a player at `player_feet` (world px).
func name_him(id: StringName, player_feet: Vector2) -> HeadName:
	for i: int in views.size():
		if is_instance_valid(views[i]) and views[i].id == id:
			views[i].show_name(_last[i] == null or not _last[i].dances, player_feet)
			return views[i].tag
	return null


## `s` as it shows a tick after `was`: a step of the fade at the most, and first gone from where it was when it is somewhere else (or in) at once.
func _eased(was: Villagers.Spot, s: Villagers.Spot) -> Villagers.Spot:
	var step_by: float = 1.0 / maxi(Config.VILLAGER_FADE_TICKS, 1)
	if was.outdoors and was.shown > step_by and (not s.outdoors or was.pos.distance_to(s.pos) > Config.TILE):
		was.shown -= step_by
		was.walking = false
		return was
	s.shown = minf(s.shown, (was.shown if was.outdoors and was.pos.distance_to(s.pos) <= Config.TILE else 0.0) + step_by)
	return s


## Who can be talked to from feet `player_feet` (world px): the nearest one shown within Config.VILLAGER_TALK_PX, &"" = nobody. `toward`: only those in
## the half that way (ZERO: all round). `dancers`: those in the ring too. `within`: how far (px).
func near(player_feet: Vector2, toward: Vector2 = Vector2.ZERO, dancers: bool = true, within: float = Config.VILLAGER_TALK_PX) -> StringName:
	var best: StringName = &""
	var least: float = within
	for i: int in views.size():
		var v: VillagerView = views[i]
		if not dancers and _last[i] != null and _last[i].dances:
			continue
		if is_instance_valid(v) and v.visible and v.position.distance_to(player_feet) <= least \
				and (v.position - player_feet).dot(toward) >= 0.0:
			least = v.position.distance_to(player_feet)
			best = v.id
	return best


## Villager `id` says `text` (nothing when it is not shown).
func say(id: StringName, text: String) -> void:
	for v: VillagerView in views:
		if is_instance_valid(v) and v.id == id and v.visible:
			v.say(text)


## Who may say hello (VillagerHello) to a player at `player_feet` (world px): the nearest in its reach and in the picture of those `may` allows that is wholly there, sees him
## and does not dance, run, see to a lamp or have enough of waiting for him; &"" for nobody, and while anybody speaks.
func greeter(data: WorldData, player_feet: Vector2, may: Callable) -> StringName:
	var best: StringName = &""
	var least: float = INF
	if views.any(func(v: VillagerView) -> bool: return is_instance_valid(v) and SpeechBubble.anyone(v.get_parent())):
		return best
	for i: int in views.size():
		var v: VillagerView = views[i]
		if not is_instance_valid(v) or not v.visible:
			continue
		var far: float = v.position.distance_to(player_feet)
		if far <= minf(least, _hello_px(i)) and _free(i) and View3D.pictured(v.position) and may.call(v.id) and Combat.ground_clear(data, v.position, player_feet):
			least = far
			best = v.id
	return best


## Whether villager `id` can say something to a player at `player_feet` no farther than `within` px: outside, at nothing else, and nobody speaks.
func can_say(id: StringName, player_feet: Vector2, within: float) -> bool:
	for i: int in views.size():
		if is_instance_valid(views[i]) and views[i].id == id:
			return views[i].visible and _free(i) and View3D.pictured(views[i].position) and views[i].position.distance_to(player_feet) <= within and not SpeechBubble.anyone(views[i].get_parent())
	return false


func _free(i: int) -> bool:
	var s: Villagers.Spot = _last[i]
	return s != null and s.shown >= 1.0 and not s.dances and not s.busy and s.pace <= 1.0 and not holds[i].tired


## From how near number `i` says hello (px): from farther while it waits on a new world's first morning.
func _hello_px(i: int) -> float:
	var waits: bool = _first and _ticks < _waits and plans[i] != null and plans[i].group.is_empty()
	return Config.VILLAGER_WELCOME_HELLO_PX if waits else VillagerHello.REACH_PX


## Villager `id` says hello with `text`: it stops, turns to the player and hops.
func hail(id: StringName, text: String) -> void:
	hop(id)
	say(id, text)


## Villager `id` hops, in `wait` ticks, and stands turned to the player meanwhile.
func hop(id: StringName, wait: int = 0) -> void:
	for i: int in views.size():
		if is_instance_valid(views[i]) and views[i].id == id:
			_hails[i] = -wait
