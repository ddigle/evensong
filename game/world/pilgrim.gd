class_name Pilgrim
extends RefCounted
## The pilgrim who comes in by the lamps of the road (PilgrimRoad; docs/design/life.md "발굴", ○): on the evening of a day he is due and a stretch is
## lit whole (or later that night, when one gets lit) he appears at its last lamp, walks in from lamp to lamp to the altar, stands there through the night, and as it dawns leaves a crystal on
## the ground, or silver if every lamp he came by was thanked for before (WorldProgress.road_place), and goes the way he came. He says a line to whoever comes
## near. A picture, like the villagers: nothing hits him and he hits nothing; all of him follows from the map, the day and the clock, and only what he
## leaves is put into the world (`gift`, by the lone player's game or a session's host). A guest is told when he set out (`set_out`): who comes in at night
## cannot tell it from the lamps that stand by then.

## PROVISIONAL, all of these: how long after nightfall he sets out (ticks), how near one must come for his line and how far go for the next (px).
const SETS_OUT: int = Config.DAY_TICKS + 10 * 60
const HEARS_PX: float = 40.0
const FORGETS_PX: float = 96.0
## And how long after a line the next comes at the least (ticks), and how many he has in a night: who dances round the altar comes by him all the time.
const SAYS_AGAIN: int = 60 * 60
const SAYS_MOST: int = 4
const LEAVES: int = Config.DAY_TICKS + Config.NIGHT_TICKS - Config.DAWN_TICKS
## PROVISIONAL: what he leaves on a night he has no lamp to thank for: a road kept lit still brings something.
const SILVER: int = 10

## For `follow`: nobody else says when he sets out, it is worked out here.
const OWN: int = -1

## IMPL: ticks between two looks at a road still dark, and at a way still barred; how long before he leaves he must be there, to set out late (ticks).
const LOOK_TICKS: int = 60
const BARRED_TICKS: int = 5 * LOOK_TICKS
const STAYS: int = 20 * 60

## How his night stands: none of his, too dark a road, lamps but no way along them to the altar, lit too late, he comes.
enum Night { NONE, DARK, BARRED, LATE, COMES }

var view: PilgrimView
var night: Night = Night.NONE
## This night's way, from the last lamp to the altar (empty: he does not come), the road it is of, the tick he sets out and the day it was worked out for.
var way: PackedVector2Array = []
var road: int = -1
var since: int = SETS_OUT
var day: int = -1
## The day of the last night he left silver (0: none yet); that he left a crystal the world itself knows.
var paid: int = 0
var _at: int = -1  # the tick last looked at: the two who follow him in a tick (Main.step_day, step) search once
var _marks: PackedFloat32Array = []
var _came_by: int = 0  # the outermost lamp of his way (PilgrimRoad.place_of)
var _tried: Array[Vector2i] = []  # the lamps no way led along
var _told: int = 0  # what a guest was told last of when he set out
var _spoke: bool = false
var _said: int = 0
var _said_at: int = 0
var _shown: bool = false  # `view` has stood or walked somewhere before
var _telling: bool = false  # his first line of the night, the tale, is up


## One tick on surface `data`, shown or not: whether and by which way he comes tonight. Day `p_day` (-1: none) stands at `ticks`. `from`: when he set out,
## as a session's host told it (0: he has not; OWN: played alone, and the host).
func follow(data: WorldData, p_day: int, ticks: int, from: int = OWN) -> void:
	if ticks < SETS_OUT or not PilgrimRoad.comes(p_day):
		clear()
		return
	var first: bool = p_day != day
	if first:
		clear()
		day = p_day
	if from > 0 and from != _told:
		_told = from
		_tried = []
		first = true
	if way.is_empty() and (first or ticks < LEAVES and ticks % LOOK_TICKS == 0 and ticks != _at):
		_at = ticks
		_look(data, from if from > 0 else SETS_OUT if first else ticks, from > 0)
		if from == 0 and night == Night.COMES:
			way = []  # the word that he set out is on its way
			night = Night.NONE
		elif from > 0 and way.size() < 2:
			night = Night.NONE  # he came by lamps that are gone since: nothing to be told of
		if since >= LEAVES:
			since = 0  # no time to set out at: he is there


## When he set out tonight (the day's tick), 0: he has not. What a session's host tells its guests.
func set_out() -> int:
	return since if way.size() > 1 else 0


func _look(data: WorldData, from: int, told: bool) -> void:
	var lamps: Array[PilgrimRoad.Post] = PilgrimRoad.followed(PilgrimRoad.posts(data), day)
	var tiles: Array[Vector2i] = []
	for p: PilgrimRoad.Post in lamps:
		tiles.append(p.lamp)
	if lamps.is_empty():
		night = Night.DARK
		_tried = []
	if lamps.is_empty() or not data.altar_rect.has_area() or tiles == _tried and (night != Night.BARRED or from % BARRED_TICKS != 0):
		return  # the altar carried: looked at again once it stands
	_tried = tiles
	way = PilgrimRoad.way(data, lamps)
	_marks = [0.0]
	for i: int in range(1, way.size()):
		_marks.append(_marks[i - 1] + way[i - 1].distance_to(way[i]))
	since = from
	road = lamps[0].road
	_came_by = PilgrimRoad.place_of(PilgrimRoad.posts(data), lamps[-1])
	night = Night.COMES if way.size() > 1 else Night.BARRED
	if way.size() > 1 and not told and from > SETS_OUT and from + _marks[-1] / Config.VILLAGER_SPEED * Config.NET_TICK_RATE > LEAVES - STAYS:
		way = []
		night = Night.LATE


## One tick on surface `data` shown under `parent`: follow, and his picture. `me`: this machine's player there (INF: not).
func step(parent: Node2D, data: WorldData, p_day: int, ticks: int, me: Vector2 = Vector2.INF, from: int = OWN) -> void:
	follow(data, p_day, ticks, from)
	if way.size() < 2:
		hide()
		return
	if view == null or not is_instance_valid(view) or view.get_parent() != parent:
		hide()
		view = PilgrimView.new()
		view.face = Villagers.face_of(data.world_seed, view.id, (day - PilgrimRoad.FIRST_DAY) / PilgrimRoad.COMES_EVERY)
		_shown = false
		parent.add_child(view)
	var walked: bool = view.walking
	view.show_spot(spot(data, ticks), Vector2.ZERO)
	if view.walking != walked and _shown:
		Sfx.play(&"pilgrim", view.position)  # come to the altar, or off again
	_shown = true
	if _telling and not view.bubble.talking():
		_telling = false
		if not view.bubble.told:
			_said = 0  # cut short (another was spoken to, he went below): whoever comes by again hears it from its beginning
	var far: float = view.position.distance_to(me)
	view.show_name(far <= Config.HEAD_NAME_RANGE_PX, me)
	if far > FORGETS_PX:
		_spoke = false
	elif far <= HEARS_PX and not _spoke and view.visible and not view.walking and _said < SAYS_MOST and (_said == 0 or ticks - _said_at >= SAYS_AGAIN) \
			and View3D.pictured(view.position) and not SpeechBubble.anyone(parent):
		_spoke = true
		_said_at = ticks
		var first: bool = data.progress != null and data.progress.road == 0  # none came before him: what one of them looks for is told first
		view.say(NamesKo.pilgrim_line(0 if first else (day - PilgrimRoad.FIRST_DAY) / PilgrimRoad.COMES_EVERY, _said))
		_telling = _said == 0
		_said += 1


## Where he is at tick `ticks` of his night.
func spot(data: WorldData, ticks: int) -> Villagers.Spot:
	var s: Villagers.Spot = Villagers.Spot.new()
	var long: float = _marks[_marks.size() - 1]
	var speed: float = Config.VILLAGER_SPEED / Config.NET_TICK_RATE
	var home: bool = ticks >= LEAVES
	var gone: float = (ticks - (LEAVES if home else since)) * speed
	var at: float = clampf(long - gone if home else gone, 0.0, long)
	s.walking = gone < long
	var i: int = 1
	while i < _marks.size() - 1 and _marks[i] <= at:
		i += 1
	s.pos = way[i - 1].lerp(way[i], (at - _marks[i - 1]) / maxf(_marks[i] - _marks[i - 1], 0.001))
	if s.walking:
		s.facing = RigData.facing_toward(way[i], way[i - 1]) if home else RigData.facing_toward(way[i - 1], way[i])
	else:
		s.facing = RigData.facing_toward(s.pos, data.altar_center_px())
		s.does = VillagerWork.PRAY if not home else &""
	var fade: float = Config.VILLAGER_FADE_TICKS
	s.shown = clampf(minf((ticks - since) / fade, (long - gone) / speed / fade + 1.0 if home else 1.0), 0.0, 1.0)
	s.outdoors = s.shown > 0.0
	return s


## What he leaves as he sets out for home at `ticks` (empty: another tick, he did not come, or the map holds all the drops it may): a crystal for each
## stretch lit since he last thanked, and the world remembers for which lamps; none lit since, or they are out by now: SILVER.
func gift(data: WorldData, ticks: int) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if ticks != LEAVES or way.size() < 2 or data.drops.size() >= Config.MAX_DROPS:
		return out
	var n: int = PilgrimRoad.thank(data, road, _came_by)
	if n == 0:
		paid = day
	var c: Vector2i = Vector2i((way[way.size() - 1] / Config.TILE).floor())
	out.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), crystal(data.world_seed, day) if n > 0 else ItemDB.MONEY, n if n > 0 else SILVER, ItemDB.Grade.NONE,
		c * Config.TILE + Vector2i(Config.TILE, Config.TILE) / 2)))
	return out


static func crystal(world_seed: int, p_day: int) -> StringName:
	return Element.CRYSTALS[mini(int(Weather.chance(world_seed, p_day, 0, "pilgrim") * Element.CRYSTALS.size()), Element.CRYSTALS.size() - 1)]


## His picture goes (the surface is not shown); his night goes on.
func hide() -> void:
	if is_instance_valid(view):
		view.queue_free()
	view = null


func clear() -> void:
	hide()
	way = []
	night = Night.NONE
	road = -1
	since = SETS_OUT
	day = -1
	_at = -1
	_told = 0
	_tried = []
	_spoke = false
	_telling = false
	_said = 0
