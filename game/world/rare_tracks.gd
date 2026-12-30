class_name RareTracks
extends RefCounted
## The tracks of a rare creature (docs/design/life.md "발굴", ○): in the morning a few faint prints lie just outside the altar's light and lead off towards
## the rare zone, of a kind the world's collection does not hold yet: which way to go for it, without a word. They tell the way only, never the place,
## and are gone before noon. Everybody sees them: an archer takes the creature, but anyone may show him the way.
## Pure: from the seed, the day, the clock, the collection and the map, so nothing is stored or sent and a session's machines agree by themselves.

## The rare kinds and the collection's entry each is taken for.
const ENTRIES: Dictionary[StringName, StringName] = VillageBeasts.ENTRIES
## PROVISIONAL, all of these (by eye): how long in the morning they lie there and how long they take to go (ticks); how many prints at the most and at
## the least, how far one from the next and how far to the side of their line (px); how far outside the light the first is (px); how far round the light
## from the straight way they may begin (radians), and how far out at the most (px: a world with no open ground there has none, till the altar
## or its light is another); how far from the
## zone's edge they end at the least (px).
const LIE_TICKS: int = 150 * 60
const FADE_TICKS: int = 30 * 60
const MOST: int = 8
const LEAST: int = 5
const STEP_PX: float = 11.0
const SIDE_PX: float = 2.5
const FROM_LIGHT_PX: float = 8.0
const ASIDE: Array[float] = [0.0, 0.12, -0.12, 0.24, -0.24, 0.4, -0.4, 0.6, -0.6, 0.9, -0.9, 1.2, -1.2]
const OUT_PX: float = 3.0 * Config.TILE + FROM_LIGHT_PX
const SHORT_PX: float = 8.0 * Config.TILE


## One print: where (px), and which way it points.
class Print:
	extends RefCounted
	var at: Vector2 = Vector2.ZERO
	var way: Vector2 = Vector2.DOWN


## Whose tracks lie there on day `day` (&"": nobody's, all are in the collection): those missing in turn, a day each. One that does not come at this
## altar's tier yet: those of who stands in for it (Creatures.who_comes), which are as good to follow.
static func kind_of(data: WorldData, day: int) -> StringName:
	var missing: Array[StringName] = []
	for k: StringName in ENTRIES:
		if data.collection == null or not data.collection.has(ENTRIES[k]):
			missing.append(k)
	return Creatures.who_comes(missing[posmod(day, missing.size())], WorldProgress.tier_of(data)) if not missing.is_empty() else &""


## How plain they are at tick `ticks` of the day (0..1).
static func plain(ticks: int) -> float:
	return clampf(float(LIE_TICKS - ticks) / FADE_TICKS, 0.0, 1.0)


## The prints of day `day` (none: no light or no zone, all taken, or no open ground for LEAST of them).
static func prints(data: WorldData, day: int) -> Array[Print]:
	var none: Array[Print] = []
	if data == null or data.map_id != Config.MAP_SURFACE or data.rare_zone == null or kind_of(data, day).is_empty():
		return none
	var light: SafeZone = SafeZone.for_world(data)
	if light.radius <= 0.0:
		return none
	var to: Vector2 = data.rare_zone.center_px()
	var side: float = 1.0 if Weather.chance(data.world_seed, day, 0, "tracks") < 0.5 else -1.0
	var out: float = FROM_LIGHT_PX
	while out <= OUT_PX:  # as near the light as there is open ground for them
		for aside: float in ASIDE:
			var from: Vector2 = light.center + (to - light.center).normalized().rotated(aside * side) * (light.radius + out)
			var line: Array[Print] = _line(data, light, from, (to - from).normalized())
			if line.size() >= LEAST:
				return line
		out += Config.TILE
	return none


## Prints from `from` on, `way`, left and right in turn, as far as the ground is open, `light` does not reach and the zone is still SHORT_PX off, MOST at the most.
static func _line(data: WorldData, light: SafeZone, from: Vector2, way: Vector2) -> Array[Print]:
	var out: Array[Print] = []
	for i: int in MOST:
		var p: Print = Print.new()
		p.at = (from + way * STEP_PX * i + way.orthogonal() * (SIDE_PX if i % 2 == 0 else -SIDE_PX)).round()
		p.way = way
		var c: Vector2i = Vector2i((p.at / Config.TILE).floor())
		if light.is_in_safe_zone(p.at) or not _takes(data, c) or p.at.distance_to(data.rare_zone.center_px()) <= data.rare_zone.radius_px() + SHORT_PX:
			break
		out.append(p)
	return out


## Whether a print shows on tile `c`: open ground (a village's paths too), no field, no built floor, nothing growing on it, not behind a house.
static func _takes(data: WorldData, c: Vector2i) -> bool:
	return data.in_bounds(c) and data.terrain_at(c) != Terrain.SOIL and data.blocked_grid()[c.y * data.size.x + c.x] == 0 and data.get_value(WorldData.Layer.PLACEABLE, c) in [WorldData.PLACEABLE_NONE, WorldData.PLACEABLE_VILLAGE_FLOOR] \
		and data.get_value(WorldData.Layer.VEGETATION, c) == 0 and not data.has_floor_piece(c) and not Village.covered(data, c)
