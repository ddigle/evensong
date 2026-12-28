class_name Pilgrim
extends RefCounted
## The pilgrim who comes in by the lamps of the road (PilgrimRoad; docs/design/life.md "발굴", ○): on the evening of a day he is due and a stretch is
## lit whole he appears at its last lamp, walks in from lamp to lamp to the altar, stands there through the night, and as it dawns leaves a crystal on
## the ground and goes the way he came. He says a line to whoever comes near. A picture, like the villagers: nothing hits him and he hits nothing; all of
## him follows from the map, the day and the clock, and only what he leaves is put into the world (`gift`, by the lone player's game).

## PROVISIONAL, all of these: how long after nightfall he sets out (ticks), how near one must come for his line and how far go for the next (px).
const SETS_OUT: int = Config.DAY_TICKS + 10 * 60
const HEARS_PX: float = 40.0
const FORGETS_PX: float = 96.0
const LEAVES: int = Config.DAY_TICKS + Config.NIGHT_TICKS - Config.DAWN_TICKS

var view: PilgrimView
## This night's way, from the last lamp to the altar (empty: he does not come), and the day it was worked out for.
var way: PackedVector2Array = []
var day: int = -1
var _marks: PackedFloat32Array = []
var _spoke: bool = false
var _said: int = 0


## One tick on surface `data` under `parent`: day `p_day` (-1: none) stands at `ticks`; `me`: this machine's player there (INF: not).
func step(parent: Node2D, data: WorldData, p_day: int, ticks: int, me: Vector2 = Vector2.INF) -> void:
	if ticks < SETS_OUT or not PilgrimRoad.comes(p_day):
		clear()
		return
	if p_day != day:
		clear()
		day = p_day
		way = PilgrimRoad.way(data, PilgrimRoad.followed(PilgrimRoad.posts(data), day))
		_marks = [0.0]
		for i: int in range(1, way.size()):
			_marks.append(_marks[i - 1] + way[i - 1].distance_to(way[i]))
	if way.size() < 2:
		return
	if view == null or not is_instance_valid(view) or view.get_parent() != parent:
		if is_instance_valid(view):
			view.queue_free()
		view = PilgrimView.new()
		parent.add_child(view)
	view.show_spot(spot(data, ticks), Vector2.ZERO)
	var far: float = view.position.distance_to(me)
	view.show_name(far <= Config.HEAD_NAME_RANGE_PX, me)
	if far > FORGETS_PX:
		_spoke = false
	elif far <= HEARS_PX and not _spoke and view.visible and not view.walking:
		_spoke = true
		view.say(NamesKo.pilgrim_line((day - PilgrimRoad.FIRST_DAY) / PilgrimRoad.COMES_EVERY, _said))
		_said += 1


## Where he is at tick `ticks` of his night.
func spot(data: WorldData, ticks: int) -> Villagers.Spot:
	var s: Villagers.Spot = Villagers.Spot.new()
	var long: float = _marks[_marks.size() - 1]
	var speed: float = Config.VILLAGER_SPEED / Config.NET_TICK_RATE
	var home: bool = ticks >= LEAVES
	var gone: float = (ticks - (LEAVES if home else SETS_OUT)) * speed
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
	var fade: float = Config.VILLAGER_FADE_TICKS
	s.shown = clampf(minf((ticks - SETS_OUT) / fade, (long - gone) / speed / fade + 1.0 if home else 1.0), 0.0, 1.0)
	s.outdoors = s.shown > 0.0
	return s


## What he leaves as he sets out for home at `ticks` (empty: another tick, he did not come, or the map holds all the drops it may).
func gift(data: WorldData, ticks: int) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if ticks != LEAVES or way.size() < 2 or data.drops.size() >= Config.MAX_DROPS:
		return out
	var c: Vector2i = Vector2i((way[way.size() - 1] / Config.TILE).floor())
	out.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), crystal(data.world_seed, day), 1, ItemDB.Grade.NONE,
		c * Config.TILE + Vector2i(Config.TILE, Config.TILE) / 2)))
	return out


static func crystal(world_seed: int, p_day: int) -> StringName:
	return Element.CRYSTALS[mini(int(Weather.chance(world_seed, p_day, 0, "pilgrim") * Element.CRYSTALS.size()), Element.CRYSTALS.size() - 1)]


func clear() -> void:
	if is_instance_valid(view):
		view.queue_free()
	view = null
	way = []
	day = -1
	_spoke = false
	_said = 0
