class_name FoxWay
extends RefCounted
## Where the lamp fox of the village leads who strokes it in the morning (docs/design/life.md "발굴", ○; VillageBeasts._lead): towards the dearest thing
## the day has out there, the one that comes most seldom first: what last night's star left (FallingStar), a whole ring of mushrooms, today's or
## yesterday's (WildGrowth), else the tracks of a rare creature not yet taken (RareTracks). Only the way: it goes no farther than the light's edge.
## Pure: from the map, the day and the clock, so nothing is stored.

enum Kind { STAR, RING, TRACKS }


## What it leads to: what it goes as near to as the light lets it, and what it looks at from there (px).
class Goal:
	extends RefCounted
	var kind: Kind = Kind.STAR
	var at: Vector2 = Vector2.ZERO
	var look: Vector2 = Vector2.ZERO

	func _init(p_kind: Kind, p_at: Vector2, p_look: Vector2) -> void:
		kind = p_kind
		at = p_at
		look = p_look


## On day `day`, `ticks` into it (null: nothing out there).
static func pick(data: WorldData, day: int, ticks: int) -> Goal:
	for k: Kind in [Kind.STAR, Kind.RING, Kind.TRACKS] as Array[Kind]:
		var g: Goal = of(k, data, day, ticks)
		if g != null:
			return g
	return null


## The one of kind `kind` there is now (null: none, or no more).
static func of(kind: Kind, data: WorldData, day: int, ticks: int) -> Goal:
	if data == null or data.map_id != Config.MAP_SURFACE or day < 0:
		return null
	match kind:
		Kind.STAR:
			var c: Vector2i = FallingStar.left(data, day - 1)
			return Goal.new(kind, _middle(c), _middle(c)) if c.x >= 0 else null
		Kind.RING:
			for d: int in [day, day - 1]:
				var c: Vector2i = WildGrowth.ring_there(data, d)
				if c != WildGrowth.NO_RING:
					return Goal.new(kind, _middle(c), _middle(c))
		Kind.TRACKS:
			var prints: Array[RareTracks.Print] = RareTracks.prints(data, day)
			if RareTracks.plain(ticks) > 0.0 and not prints.is_empty():
				return Goal.new(kind, prints[0].at, prints[prints.size() - 1].at)
	return null


static func _middle(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
