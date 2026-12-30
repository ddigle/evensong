class_name VillageTales
extends RefCounted
## A villager's tale (docs/design/life.md "이야기줄", ○): so many favours (WorldProgress.tales, saved and sent already) and it begins, so many more and
## the village has something new of his, and at the last it ends with a gift. Everything is read off the number, so there is no cell for any of it. So
## far the farmer's (his new scarecrow, a seed by it each morning, and seeds as it ends) and the smith's (his new grindstone: once a day what is held does
## not wear for its next uses; and lantern posts), the miller's (his pinwheel tells tomorrow morning's weather; and mushroom soups) and the innkeeper's (a long table
## with all of the day's requests on it; and pots of stew). The words: NamesKo.VILLAGER_TALES.
## All of it in a session too: a favour is the world's, whoever does it, and each hears the tale as he talks.

## PROVISIONAL (life.md): how many favours it takes; one a day.
const BEGINS: int = 3
const GIVES: int = 7
const ENDS: int = 12
## So many favours later than GIVES comes what one gives the village: the innkeeper and the smith move in on one day, and each has a morning of his own.
const LATER: Dictionary[StringName, int] = {&"smith": 1}
## PROVISIONAL: what each gives as its tale ends, in the hand-over itself (VillagerTalk.hand_over: no room for it, no hand-over). Whoever is not here has
## no end yet, and his number waits before it (most): the world that is there first misses nothing.
const GIFTS: Dictionary[StringName, Array] = {
	&"farmer": [[&"seed_healing", 3], [&"seed_buff", 3]],
	&"smith": [[&"lantern", 3]],
	&"miller": [[&"mushroom_soup", 3]],
	&"innkeeper": [[&"pot_stew", 2]],
}
## What lies by the scarecrow of a morning, day about (the poison herb's seed is the herbalist's, ● R37).
const SEEDS: Array[StringName] = [&"seed_healing", &"seed_buff"]
## Whose things stand in the village: the model each takes the place of where the village has that among its pieces, else its tile there (NEW_AT: by the
## kind of village, in the village's own tiles), and where it stands in the river village (tiles from the middle of its scene): the farmer's in its old one's
## place, the others' where there was none, on a tile that stays open (Village._is_stale takes back what shuts one there).
const THINGS: Array[StringName] = [&"farmer", &"smith", &"miller", &"innkeeper"]
const OLD_MODEL: Dictionary[StringName, StringName] = {&"farmer": &"scare", &"smith": &"grind", &"innkeeper": &"table"}
const NEW_AT: Dictionary[StringName, Dictionary] = {&"miller": {Village.Kind.OAK: Vector2i(39, 9), Village.Kind.NEAR: Vector2i(15, 21)}}
const RIVER_AT: Dictionary[StringName, Vector2] = {&"farmer": Vector2(-25.6, 9.3), &"smith": Vector2(24.0, 0.0), &"miller": Vector2(-10.0, -7.0)}
## The long table stands on what its old one shuts already: its foot (px from the village's corner, by the village's kind) and the tiles of the old one there,
## which are F's. It has no room between the near village's inn and its bank, and the river village's scene has its own among other things (Town3D): there
## the old one serves (STAYS). Nobody gets to the near village's either: F's are the tiles between it and the inn's door, looked at from there.
const FOOT_AT: Dictionary[StringName, Dictionary] = {
	&"innkeeper": {Village.Kind.OAK: Vector2(280, 225), Village.Kind.NEAR: Vector2(333, 229), Village.Kind.RIVER: Vector2(704, 480)},
}
const COVERS: Dictionary[StringName, Dictionary] = {
	&"innkeeper": {Village.Kind.OAK: Rect2i(16, 13, 3, 2), Village.Kind.NEAR: Rect2i(19, 14, 1, 2), Village.Kind.RIVER: Rect2i(43, 29, 2, 2)},
}
const STAYS: Dictionary[StringName, Array] = {&"innkeeper": [Village.Kind.NEAR, Village.Kind.RIVER]}
## The plot a thing belongs to: not before that stands.
const PLOT: Dictionary[StringName, StringName] = {&"smith": &"smithy", &"miller": &"mill", &"innkeeper": &"inn"}
## Those F does something at (FKey).
const PRESSED: Array[StringName] = [&"smith", &"miller", &"innkeeper"]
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


## The favour that brings what the village has of `id`.
static func gives(id: StringName) -> int:
	return GIVES + LATER.get(id, 0)


## Whether what the village has of `id` stands: from the dawn after the favour that brings it.
static func stands(p: WorldProgress, id: StringName) -> bool:
	return p != null and p.tale(id) >= gives(id) and not (p.tale(id) == gives(id) and p.served.has(id))


## The part of `id`'s tale it has to tell now (BEGINS, GIVES, whichever favour that takes; 0: none). The end is told as the last thing is handed over.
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
	var places: Dictionary = FOOT_AT.get(id, {})
	if places.has(kind):
		var px: Vector2 = places[kind]
		return Vector2(Village.origin_of(data) * Config.TILE) + px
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
	var covers: Dictionary = COVERS.get(id, {})
	if not covers.is_empty():
		var its: Rect2i = covers.get(Village.kind_of(data), Rect2i())
		var l: Village.Layout = Village.layout_of(data)
		for y: int in range(its.position.y, its.end.y):
			for x: int in range(its.position.x, its.end.x):
				if l.plot_at.has(Vector2i(x, y)) or l.solid_at.has(Vector2i(x, y)):
					out.append(Village.origin_of(data) + Vector2i(x, y))
		return out
	for off: int in [-HALF_WIDTH, HALF_WIDTH] as Array[int]:
		var c: Vector2i = Vector2i(((at + Vector2(off, 0.0)) / Config.TILE).floor())
		if not out.has(c):
			out.append(c)
	return out


## Whether `id`'s thing is what stood there before, in a village of kind `kind`.
static func stays(id: StringName, kind: int) -> bool:
	var kinds: Array = STAYS.get(id, [])
	return kinds.has(kind)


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
