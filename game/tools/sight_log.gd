extends RefCounted
## For days_bot.gd: what the surface had to see each day, and whether it came into the picture of him who was up there: in the look of the usual new world (MapCam.MA)
## and in the map's own before it (--look=old), both on the one way he goes. So the two differ by nothing but the picture. A line at each dawn for every sight:
##   EVENSONG_SIGHT day=<n> what=<sight> there=<s it was there with him on the surface> old=<s in the picture>,<the longest stay, s>,<how deep> new=<the same>
##       near=<tiles, the nearest he came> grounds=<old>/<new>
## In the picture: its feet are, for half a second on end; what goes by quicker counts for nothing. How deep: 0 = at the picture's edge at the best, 1 = in its
## middle, where he stands. What stands before it, the dark and the mouse that pulls the camera are left out. grounds (tiles): what each picture shows.
## What it cannot say: whether one notices it. The bot knows the map and goes to what he wants, so what he goes for is in the picture either way.

const ViewLog = preload("res://tools/view_log.gd")
const EVERY_TICKS: int = 6
const STILL_TICKS: int = 120  # so often what stands still is looked for again
const GLANCE_LOOKS: int = 5  # half a second


class Seen:
	extends RefCounted
	var there: int = 0
	var near: float = INF
	var by: Array[Stay] = [Stay.new(), Stay.new()]


## In one of the two pictures: the looks (EVERY_TICKS each) of the stay that is on and how deep it went, and of all that were long enough.
class Stay:
	extends RefCounted
	var on: int = 0
	var on_deep: float = 0.0
	var all: int = 0
	var longest: int = 0
	var deep: float = 0.0

	func look(how_deep: float) -> void:
		if how_deep < 0.0:
			on = 0
			on_deep = 0.0
			return
		on += 1
		on_deep = maxf(on_deep, how_deep)
		if on < GLANCE_LOOKS:
			return
		all += on if on == GLANCE_LOOKS else 1
		longest = maxi(longest, on)
		deep = maxf(deep, on_deep)

	func told() -> String:
		return "%.1f,%.1f,%.2f" % [all * EVERY_TICKS / 60.0, longest * EVERY_TICKS / 60.0, deep]


var _day: int = -1
var _of: Dictionary[String, Seen] = {}
var _still: Dictionary[String, PackedVector2Array] = {}
var _still_day: int = -1
var _shapes: Array[PackedVector2Array] = []
var _ground: PackedStringArray = []


## A tick after the game's: the lines there are to say.
func step(main: Main, ticks: int) -> PackedStringArray:
	var said: PackedStringArray = []
	if ticks % EVERY_TICKS != 0 or main.world_progress() == null:
		return said
	if main.world_progress().day != _day:
		for what: String in _of:
			var s: Seen = _of[what]
			said.append("day=%d what=%s there=%d old=%s new=%s near=%.0f grounds=%s" % [_day, what.replace(" ", "_"), roundi(s.there * EVERY_TICKS / 60.0), s.by[0].told(), s.by[1].told(), s.near, "/".join(_ground)])
		_of.clear()
		_day = main.world_progress().day
	if main.current_map != Config.MAP_SURFACE or not main.player.vitals.alive():
		return said
	if _shapes.is_empty():
		for cam: MapCam in [Village.layout_of(main.world.data).cam, MapCam.MA] as Array[MapCam]:
			var shape: PackedVector2Array = ViewLog.ground(cam, cam.view_of(Vector2(480, 270)))
			_shapes.append(shape)
			var twice: float = 0.0
			for i: int in shape.size():
				twice += shape[i].cross(shape[(i + 1) % shape.size()])
			_ground.append("%.0f" % (absf(twice) / 2.0))
	if ticks % STILL_TICKS == 0 or _still_day != _day:
		_still_day = _day
		_still = _standing(main)
	var sights: Dictionary[String, PackedVector2Array] = _moving(main)
	sights.merge(_still)
	for what: String in sights:
		var s: Seen = _of.get(what, null)
		if s == null:
			s = Seen.new()
			_of[what] = s
		s.there += 1
		var deep: Array[float] = [-1.0, -1.0]
		for at: Vector2 in sights[what]:
			var off: Vector2 = (at - main.player.sim_position) / Config.TILE
			s.near = minf(s.near, off.length())
			for i: int in 2:
				deep[i] = maxf(deep[i], 1.0 - _out(off, _shapes[i]))
		for i: int in 2:
			s.by[i].look(deep[i])
	return said


## How far out `off` lies in `shape`, which bulges everywhere and has him (0, 0) in it: 0 where he is, 1 on its edge, more outside.
static func _out(off: Vector2, shape: PackedVector2Array) -> float:
	var out: float = 0.0
	for i: int in shape.size():
		var across: Vector2 = (shape[(i + 1) % shape.size()] - shape[i]).orthogonal()
		out = maxf(out, across.dot(off) / across.dot(shape[i]))
	return out


## Where each of them is now (px): what stands still, and what walks.
func _standing(main: Main) -> Dictionary[String, PackedVector2Array]:
	var out: Dictionary[String, PackedVector2Array] = {}
	var d: WorldData = main.world.data
	var now: int = main.day_clock.ticks
	var ring: Vector2i = WildGrowth.ring_there(d, _day)
	if ring != WildGrowth.NO_RING:
		out["ring"] = [Morning.middle_px(ring)]
	if RareTracks.plain(now) > 0.0:
		for p: RareTracks.Print in RareTracks.prints(d, _day):
			_put(out, "tracks", p.at)
	if NoonFlock.is_time(now):
		for c: Vector2i in NoonFlock.there(d, _day):
			_put(out, "flock", Morning.middle_px(c))
	for c: Vector2i in Reclaimed.grounds(d):
		_put(out, "reclaimed", Morning.middle_px(c))
	for c: Vector2i in WildGrowth.entrance_herbs(d):
		if WildGrowth.is_by_entrance(d, c, d.get_value(WorldData.Layer.VEGETATION, c)):
			_put(out, "entrance herbs", Morning.middle_px(c))
	for id: int in d.drops:
		if Element.CRYSTALS.has(d.drops[id].item):
			_put(out, "crystal on the ground", Vector2(d.drops[id].pos))
	return out


func _moving(main: Main) -> Dictionary[String, PackedVector2Array]:
	var out: Dictionary[String, PackedVector2Array] = {}
	if main.pilgrim.view != null:
		out["pilgrim"] = [main.pilgrim.view.position]
	if main.arenas.has(Config.MAP_SURFACE):
		var a: Arena = main.arenas[Config.MAP_SURFACE]
		if a.snuffer != null and a.snuffer.him != null:
			out["snuffer"] = [a.snuffer.him.pos]
		if a.herd != null:
			for c: CreatureSim in a.herd.list:
				if c.alive():
					_put(out, "herd" if c.of_herd() else "rare" if c.rare() else "beast", c.pos)
	return out


static func _put(out: Dictionary[String, PackedVector2Array], what: String, at: Vector2) -> void:
	var all: PackedVector2Array = out.get(what, PackedVector2Array())
	all.append(at)
	out[what] = all
