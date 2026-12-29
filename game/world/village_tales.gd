class_name VillageTales
extends RefCounted
## A villager's tale (docs/design/life.md "이야기줄", ○): so many favours (WorldProgress.tales, saved and sent already) and it begins, so many more and
## the village has something new of his, and at the last it ends with a gift. Everything is read off the number, so there is no cell for any of it. So
## far the farmer's (his new scarecrow, a seed by it each morning, and seeds as it ends) and the smith's (his new grindstone: once a day what is held does
## not wear for its next uses; and lantern posts), and the miller's (his pinwheel tells tomorrow morning's weather; and mushroom soups). The words: NamesKo.VILLAGER_TALES.
## In a session the things stand and work and the seeds come as alone; the tales are told alone only, as the requests are.

## PROVISIONAL (life.md): how many favours it takes; one a day.
const BEGINS: int = 3
const GIVES: int = 7
const ENDS: int = 12
## PROVISIONAL: what each gives as its tale ends, in the hand-over itself (VillagerTalk.hand_over: no room for it, no hand-over). Whoever is not here has
## no end yet, and his number waits before it (most): the world that is there first misses nothing.
const GIFTS: Dictionary[StringName, Array] = {
	&"farmer": [[&"seed_healing", 3], [&"seed_buff", 3]],
	&"smith": [[&"lantern", 3]],
	&"miller": [[&"mushroom_soup", 3]],
}
## What lies by the scarecrow of a morning, day about (the poison herb's seed is the herbalist's, ● R37).
const SEEDS: Array[StringName] = [&"seed_healing", &"seed_buff"]
## Whose things stand in the village: the model each takes the place of where the village has that among its pieces, else its tile there (NEW_AT: by the
## kind of village, in the village's own tiles), and where it stands in the river village (tiles from the middle of its scene): the farmer's in its old one's
## place, the others' where there was none, on a tile that stays open (Village._is_stale takes back what shuts one there).
const THINGS: Array[StringName] = [&"farmer", &"smith", &"miller"]
const OLD_MODEL: Dictionary[StringName, StringName] = {&"farmer": &"scare", &"smith": &"grind"}
const NEW_AT: Dictionary[StringName, Dictionary] = {&"miller": {Village.Kind.OAK: Vector2i(39, 9), Village.Kind.NEAR: Vector2i(15, 21)}}
const RIVER_AT: Dictionary[StringName, Vector2] = {&"farmer": Vector2(-25.6, 9.3), &"smith": Vector2(24.0, 0.0), &"miller": Vector2(-10.0, -7.0)}
## The plot a thing belongs to: not before that stands.
const PLOT: Dictionary[StringName, StringName] = {&"smith": &"smithy", &"miller": &"mill"}
## Those F does something at (FKey).
const PRESSED: Array[StringName] = [&"smith", &"miller"]
## PROVISIONAL (by eye): a seed lies on one of the nearest free tiles to its foot, one before it (south) taken for so much nearer: so many of them count, no
## further than so many tiles.
const BEFORE: float = 0.5
const SPOTS: int = 4
const REACH: int = 5
## IMPL: how far to each side of its foot (px) a thing takes up a tile, so that where it stands astride two either is it.
const HALF_WIDTH: int = 4
## Why the grindstone does nothing (hone_refusal); none of them takes the day's turn.
const WHY_DONE: String = "the grindstone was used today"
const WHY_HAND: String = "no weapon or tool in hand for the grindstone"
const WHY_PLAIN: String = "what is in hand never wears"
const WHY_BROKEN: String = "broken: the anvil comes first"
const WHY_KEEN: String = "it has all its uses yet"


## What `id` gives for its favour number `n`: rows of [item, how many].
static func gifts(id: StringName, n: int) -> Array:
	return GIFTS.get(id, []) if n == ENDS else []


## How far `id`'s number goes: one short of the end while there is none yet (GIFTS).
static func most(id: StringName) -> int:
	return WorldProgress.TALE_MAX if GIFTS.has(id) else ENDS - 1


## Whether what the village has of `id` stands: from the dawn after the favour that brings it.
static func stands(p: WorldProgress, id: StringName) -> bool:
	return p != null and p.tale(id) >= GIVES and not (p.tale(id) == GIVES and p.served.has(id))


## The part of `id`'s tale it has to tell now (BEGINS, GIVES; 0: none). The end is told as the last thing is handed over.
static func chapter(p: WorldProgress, id: StringName) -> int:
	if p == null or p.tale(id) < BEGINS or p.tale(id) >= ENDS:
		return 0
	return GIVES if stands(p, id) else BEGINS


## Those of THINGS whose thing stands in the world of `p`.
static func standing(p: WorldProgress) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in THINGS:
		if stands(p, id):
			out.append(id)
	return out


## Where `id`'s thing stands in `data`'s village (its foot, world px), the old one and the new; INF: that village has none.
static func foot(data: WorldData, id: StringName) -> Vector2:
	var kind: int = Village.kind_of(data)
	var l: Village.Layout = Village.layout(kind)
	if kind == Village.Kind.RIVER:
		return (Vector2(Village.origin_of(data)) + l.land.middle + Vector2(0.5, 0.5) + RIVER_AT[id]) * Config.TILE
	var its: Dictionary = NEW_AT.get(id, {})
	if its.has(kind):
		var tile: Vector2i = its[kind]
		return (Vector2(Village.origin_of(data) + tile) + Vector2(0.5, 0.5)) * Config.TILE
	var old: String = OLD_MODEL.get(id, &"")
	for e: Variant in l.pieces if not old.is_empty() else []:
		var piece: Dictionary = e
		if str(piece["solid"]).get_file() == old:
			return Vector2(Village.origin_of(data) * Config.TILE) + Vector2(Village.num(piece["x"]), Village.num(piece["y"]))
	return Vector2.INF


## Whether whoever stands at `feet` (px) reaches `id`'s thing, which stands in `data`'s village.
static func reached(data: WorldData, id: StringName, feet: Vector2) -> bool:
	return data != null and data.map_id == Config.MAP_SURFACE and stands(data.progress, id) \
		and tiles(data, id).any(func(c: Vector2i) -> bool: return WorldItems.in_reach(feet, c))


## The tiles `id`'s thing takes up (none: that village has none, or its plot does not stand yet).
static func tiles(data: WorldData, id: StringName) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at: Vector2 = foot(data, id)
	var plot: StringName = PLOT.get(id, &"")
	if not at.is_finite() or not Village.raised(data, plot):
		return out
	for off: int in [-HALF_WIDTH, HALF_WIDTH] as Array[int]:
		var c: Vector2i = Vector2i(((at + Vector2(off, 0.0)) / Config.TILE).floor())
		if not out.has(c):
			out.append(c)
	return out


## Why the grindstone does nothing for `piece` in hand (null: an empty hand) in the world of `p` ("": it does).
static func hone_refusal(p: WorldProgress, piece: ItemStack) -> String:
	return WHY_DONE if p == null or p.marked(WorldProgress.MARK_HONED) else piece_refusal(piece)


## The same of `piece` alone, whoever's turn it is.
static func piece_refusal(piece: ItemStack) -> String:
	if piece == null or piece.def() == null or piece.def().kind != ItemDB.Kind.TOOL:
		return WHY_HAND
	if piece.max_durability() == 0:
		return WHY_PLAIN
	if piece.broken():
		return WHY_BROKEN
	return WHY_KEEN if piece.tempered >= Config.HAMMER_KEEPS else ""


## The day's turn at the grindstone: `piece` does not wear for its next Config.HAMMER_KEEPS uses, as after the blow at the anvil (Hammer); what was left of
## those is made up to them, not added to. "" or why not.
static func hone(p: WorldProgress, piece: ItemStack) -> String:
	var why: String = hone_refusal(p, piece)
	if why.is_empty():
		piece.tempered = Config.HAMMER_KEEPS
		p.mark(WorldProgress.MARK_HONED)
	return why


## The tiles the farmer's seed may lie on, the best first: open by the village's own plan, no plot of its garden and not the one it stands on.
static func spots(data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at: Vector2 = foot(data, &"farmer")
	if not at.is_finite():
		return out
	var l: Village.Layout = Village.layout_of(data)
	at /= Config.TILE
	var from: Vector2i = Vector2i(at.floor())
	for y: int in range(from.y - REACH, from.y + REACH + 1):
		for x: int in range(from.x - REACH, from.x + REACH + 1):
			var v: Vector2i = Vector2i(x, y) - Village.origin_of(data)
			if Vector2i(x, y) != from and data.in_bounds(Vector2i(x, y)) and not l.solid_at.has(v) and not l.soil.has(v):
				out.append(Vector2i(x, y))
	var far: Callable = func(c: Vector2i) -> float:
		return (Vector2(c) + Vector2(0.5, 0.5)).distance_to(at) - (BEFORE if c.y > from.y else 0.0)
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
