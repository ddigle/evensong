class_name VillageTales
extends RefCounted
## A villager's tale (docs/design/life.md "이야기줄", ○): so many favours (WorldProgress.tales, saved and sent already) and it begins, so many more and
## the village has something new of his, and at the last it ends with a gift. Everything is read off the number, so there is no cell for any of it. So
## far the farmer's: his new scarecrow, a seed by it each morning, and seeds as it ends. The words: NamesKo.VILLAGER_TALES.
## Played alone only, as the requests are; in a session the scarecrow is to be seen and the rest waits for the session's days.

## PROVISIONAL (life.md): how many favours it takes; one a day.
const BEGINS: int = 3
const GIVES: int = 7
const ENDS: int = 12
## PROVISIONAL: what each gives as its tale ends, in the hand-over itself (VillagerTalk.hand_over: no room for it, no hand-over).
const GIFTS: Dictionary[StringName, Array] = {
	&"farmer": [[&"seed_healing", 3], [&"seed_buff", 3]],
}
## What lies by the scarecrow of a morning, day about (the poison herb's seed is the herbalist's, ● R37).
const SEEDS: Array[StringName] = [&"seed_healing", &"seed_buff"]
## The old scarecrow's model in the villages that have it among their pieces, and where it stands in the river village's scene (tiles from the middle).
const OLD_MODEL: String = "scare"
const RIVER_AT: Vector2 = Vector2(-25.6, 9.3)
## PROVISIONAL (by eye): a seed lies on one of the nearest free tiles to its foot, one before it (south) taken for so much nearer: so many of them count, no
## further than so many tiles.
const BEFORE: float = 0.5
const SPOTS: int = 4
const REACH: int = 5


## What `id` gives for its favour number `n`: rows of [item, how many].
static func gifts(id: StringName, n: int) -> Array:
	return GIFTS.get(id, []) if n == ENDS else []


## Whether what the village has of `id` stands: from the dawn after the favour that brings it. `alone`: played alone; a session's host passes no
## day, and its clients know nothing of who was served, so there it stands at once.
static func stands(p: WorldProgress, id: StringName, alone: bool = true) -> bool:
	return p != null and p.tale(id) >= GIVES and not (alone and p.tale(id) == GIVES and p.served.has(id))


## The part of `id`'s tale it has to tell now (BEGINS, GIVES; 0: none). The end is told as the last thing is handed over.
static func chapter(p: WorldProgress, id: StringName) -> int:
	if p == null or p.tale(id) < BEGINS or p.tale(id) >= ENDS:
		return 0
	return GIVES if stands(p, id) else BEGINS


## Where the farmer's scarecrow stands in `data`'s village (its foot, world px), the old one and the new; INF: that village has none.
static func scarecrow_foot(data: WorldData) -> Vector2:
	var kind: int = Village.kind_of(data)
	var l: Village.Layout = Village.layout(kind)
	if kind == Village.Kind.RIVER:
		return (Vector2(Village.origin_of(data)) + l.land.middle + Vector2(0.5, 0.5) + RIVER_AT) * Config.TILE
	for e: Variant in l.pieces:
		var piece: Dictionary = e
		if str(piece["solid"]).get_file() == OLD_MODEL:
			return Vector2(Village.origin_of(data) * Config.TILE) + Vector2(Village.num(piece["x"]), Village.num(piece["y"]))
	return Vector2.INF


## The tiles its seed may lie on, the best first: open by the village's own plan, no plot of its garden and not the one it stands on.
static func spots(data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var foot: Vector2 = scarecrow_foot(data)
	if not foot.is_finite():
		return out
	var l: Village.Layout = Village.layout_of(data)
	foot /= Config.TILE
	var from: Vector2i = Vector2i(foot.floor())
	for y: int in range(from.y - REACH, from.y + REACH + 1):
		for x: int in range(from.x - REACH, from.x + REACH + 1):
			var v: Vector2i = Vector2i(x, y) - Village.origin_of(data)
			if Vector2i(x, y) != from and data.in_bounds(Vector2i(x, y)) and not l.solid_at.has(v) and not l.soil.has(v):
				out.append(Vector2i(x, y))
	var far: Callable = func(c: Vector2i) -> float:
		return (Vector2(c) + Vector2(0.5, 0.5)).distance_to(foot) - (BEFORE if c.y > from.y else 0.0)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far.call(a) < far.call(b))
	return out.slice(0, SPOTS)


## The morning of day `day`: one seed by the scarecrow. None while one lies there still, or while its tiles are all built on.
static func morning(data: WorldData, day: int) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if data == null or not stands(data.progress, &"farmer") or data.drops.size() >= Config.MAX_DROPS:
		return out
	var its: Array[Vector2i] = spots(data)
	for id: int in data.drops:
		if SEEDS.has(data.drops[id].item) and its.has(data.drops[id].cell()):
			return out
	for c: Vector2i in its:
		if [WorldData.PLACEABLE_NONE, WorldData.PLACEABLE_VILLAGE_FLOOR].has(data.get_value(WorldData.Layer.PLACEABLE, c)) and not Movement.is_blocked(data, c):
			out.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), SEEDS[posmod(day, SEEDS.size())], 1, ItemDB.Grade.NONE,
				c * Config.TILE + Vector2i(Config.TILE, Config.TILE) / 2)))
			return out
	return out
