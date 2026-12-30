class_name OwlWatch
extends RefCounted
## What the village's ash owl sees of the night's stars once it was stroked at dusk or by night (docs/design/life.md "발굴", ○; VillageBeasts._watch): where the
## next one will come down, long before it sets out (FallingStar, StarShower), and then where what it left lies, until that is taken. It only looks: a star
## chooses its tile as it begins to fall, as ever, and what is seen before that is worked out by the same rule, for the world as it is now.

## IMPL: that costs a search of the map (6 ms), so it is done once, as he strokes it, and anew only when the tile will not do any more (or none was found, or
## the light is another): how often that is looked at (ticks). Where an earlier choice of the star's opens again meanwhile, it turns as the star sets out.
const GUESS_TICKS: int = 20 * 60
const NOWHERE: Vector2i = Vector2i(-1, -1)

## This machine's own (Main; null: it knows none).
var star: FallingStar
var shower: StarShower
var _guess: Vector2i = NOWHERE
var _guess_for: Array = []  # the day, the altar and its light
var _guess_at: int = 0
var searches: int = 0  # how often the map was searched (the tests')


## What there is to look at on day `day` of surface `data`, `ticks` into it (px; INF: nothing tonight, or no more).
func sight(data: WorldData, day: int, ticks: int) -> Vector2:
	if data == null or data.map_id != Config.MAP_SURFACE or day < 0 or star == null or shower == null:
		return Vector2.INF
	var c: Vector2i = _of_many(data, day, ticks) if StarShower.night_of(data.world_seed) == day else _of_one(data, day, ticks)
	return Villagers.feet(c) if c.x >= 0 else Vector2.INF


## Whether many are coming down one after the other: too fast to fly after each.
func is_thick(ticks: int) -> bool:
	return not shower.stars.is_empty() and shower.stars[0].at.x >= 0 and ticks > shower.stars[0].tick and not shower.is_over(ticks)


func _of_one(data: WorldData, day: int, ticks: int) -> Vector2i:
	var lands: int = FallingStar.tick_of(data.world_seed, day)
	if lands < 0:
		return NOWHERE
	if ticks <= lands - FallingStar.FALL_TICKS:
		return _foreseen(data, day, ticks)
	if star.day != day:
		return NOWHERE
	return star.at if ticks <= lands else star.lies(data, ticks)


## The next to come down, else of those that lie there the one nearest to the altar.
func _of_many(data: WorldData, day: int, ticks: int) -> Vector2i:
	if ticks <= StarShower.tick_of(0) - FallingStar.FALL_TICKS:
		return _foreseen(data, day, ticks)
	if shower.day != day:
		return NOWHERE
	for s: FallingStar in shower.stars:
		if s.at.x >= 0 and ticks <= s.tick:
			return s.at
	var best: Vector2i = NOWHERE
	var altar: Vector2 = Vector2(data.altar_rect.get_center())
	for c: Vector2i in shower.left(data, ticks):
		if best.x < 0 or Vector2(c).distance_to(altar) < Vector2(best).distance_to(altar):
			best = c
	return best


func _foreseen(data: WorldData, day: int, ticks: int) -> Vector2i:
	var now: Array = [day, data.altar_rect, SafeZone.for_world(data).radius]
	if now == _guess_for and absi(ticks - _guess_at) < GUESS_TICKS:
		return _guess
	_guess_at = ticks
	if now != _guess_for or _guess.x < 0 or not FallingStar.is_open(data, _guess):
		_guess_for = now
		_guess = NOWHERE
		searches += 1
		if StarShower.night_of(data.world_seed) != day:
			_guess = FallingStar.spot(data, day)
		else:
			for c: Vector2i in StarShower.spots(data):
				_guess = c if _guess.x < 0 else _guess
	return _guess
