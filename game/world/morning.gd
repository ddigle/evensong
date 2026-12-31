class_name Morning
extends RefCounted
## What the dawn of a new day brings on the surface (docs/design/life.md): what grows wild again (WildGrowth), the seed by the farmer's scarecrow and
## the things a villager's tale puts up (VillageTales). One rule for the world played alone (Main.step_day) and a session's host
## (SessionHost._step_day): `break_on` puts it down edit by edit, since each part looks at the map the one before left. A session's guest gets those
## edits like any other and reads the rest off the map (`look`). The words are the caller's (Main._note_daylight, _note_ring).

## The healing herbs by the first dungeon's entrance among what a guest counts (SessionClient.sprung).
const BY_ENTRANCE: StringName = &"entrance"

var grown: NamesKo.Grown = NamesKo.Grown.NONE
## The middle (px) of this morning's ring of mushrooms and of yesterday's with herbs in it now (INF: none).
var ring_at: Vector2 = Vector2.INF
var kept_at: Vector2 = Vector2.INF
## The first dungeon's entrance (px), when herbs came up round it this morning (INF: none).
var herbs_at: Vector2 = Vector2.INF
## The broken shrine (px) on whose ground, taken back, something came up this morning (Reclaimed; INF: none).
var reclaimed_at: Vector2 = Vector2.INF
## What a villager's tale brought since the day before, by whose it is, and where it stands.
var tales: Dictionary[StringName, Vector2] = {}
## The village's great favour began, or the bell tower is a stage further: the stage it is at now (Belfry.stage; 0: nothing new).
var tower: int = 0
## For the log.
var says: PackedStringArray = []


## The morning of the day `data`'s progress is on by now. `stood`: whose things stood before that day began (VillageTales.standing), `bodies`: the feet
## (px) of who is on the surface, `put`: applies one edit (EditLog.WorldEdit). `quiet`: the first dungeon's heretic shrine is broken (CorruptionSpread.entrance_open): herbs grow
## by its entrance (WildGrowth.by_entrance).
static func break_on(data: WorldData, stood: Array[StringName], bodies: Array[Vector2], put: Callable, quiet: bool = false) -> Morning:
	var out: Morning = Morning.new()
	if data == null or data.progress == null:
		return out
	var day: int = data.progress.day
	_put_all(PilgrimRoad.relit(data), put)
	var kept: Array[EditLog.WorldEdit] = WildGrowth.kept(data, day)
	_put_all(kept, put)
	if not kept.is_empty():
		out.kept_at = middle_px(kept[0].cell)
	var rained: bool = WildGrowth.rained_on(data.world_seed, day - 1)
	var lamps: bool = data.progress.marked_yesterday(WorldProgress.MARK_LAMPS)
	var wild: Array[EditLog.WorldEdit] = WildGrowth.edits(data, day, rained, bodies, quiet, lamps)
	_put_all(wild, put)
	var herbs: int = WildGrowth.count_of(wild, &"wild")
	var mushrooms: int = WildGrowth.count_of(wild, &"mushroom")
	out.grown = told(rained, herbs, mushrooms, wild.size() - herbs - mushrooms, lamps)
	var ring: Array[EditLog.WorldEdit] = WildGrowth.ring(data, day, bodies)  # with what grew already lying there
	_put_all(ring, put)
	if not ring.is_empty():
		out.ring_at = middle_px(ring[0].cell - WildGrowth.RING[0])
	var by_way: Array[EditLog.WorldEdit] = []
	if quiet:
		by_way = WildGrowth.by_entrance(data, day, bodies)
	_put_all(by_way, put)
	if not by_way.is_empty():
		out.herbs_at = by_entrance_px(data)
		out.says.append("EVENSONG_WILD entrance=%d" % by_way.size())
	var back: Array[EditLog.WorldEdit] = Reclaimed.grows(data, day, bodies)
	_put_all(back, put)
	if not back.is_empty():
		out.reclaimed_at = middle_px(Reclaimed.ground_of(data, back[0].cell))
		out.says.append("EVENSONG_WILD reclaimed=%d at=%s" % [back.size(), Reclaimed.ground_of(data, back[0].cell)])
	var sown: Array[EditLog.WorldEdit] = WildGrowth.sown(data, day, bodies)
	_put_all(sown, put)
	out.says.append("EVENSONG_WILD day=%d herbs=%d mushrooms=%d stones=%d rained=%s ring=%s kept=%d sown=%d" % [day, herbs, mushrooms,
		wild.size() - herbs - mushrooms, rained, not ring.is_empty(), kept.size(), sown.size()])
	var seeds: Array[EditLog.WorldEdit] = VillageTales.morning(data, day)
	_put_all(seeds, put)
	for e: EditLog.WorldEdit in seeds:
		out.says.append("EVENSONG_VILLAGE seed=%s at=%s" % [e.drop.item, e.drop.cell()])
	out.tales = new_tales(data, stood)
	if Belfry.dawn(data):
		out.tower = Belfry.stage(data.progress)
		out.says.append("EVENSONG_BELFRY stage=%d" % out.tower)
	return out


## The same as a guest of a session sees it on the map `data` a moment after that dawn. `sprung`: how many herbs, mushrooms and stones (WildGrowth.family)
## the host's edits brought meanwhile: the ring's and those in yesterday's among them, which `grown` does not speak of. He does not know whether the first
## dungeon's shrine is broken: all the herbs its entrance may have, in one morning, say so (of the fields' own, in 4000 mornings on bare fields, two came up
## there 17 times and three never). `built`: the stage the bell tower was at before that dawn (Belfry.stage).
static func look(data: WorldData, stood: Array[StringName], sprung: Dictionary[StringName, int], built: int = Belfry.STAGES + 1) -> Morning:
	var out: Morning = Morning.new()
	if data == null or data.progress == null:
		return out
	var day: int = data.progress.day
	var herbs: int = sprung.get(&"wild", 0)
	var mushrooms: int = sprung.get(&"mushroom", 0)
	var stones: int = sprung.get(&"stone", 0)
	var ring: Vector2i = WildGrowth.ring_there(data, day)
	if ring != WildGrowth.NO_RING:
		out.ring_at = middle_px(ring)
		mushrooms -= WildGrowth.RING.size()
	var by_way: int = sprung.get(BY_ENTRANCE, 0)
	var old: Vector2i = WildGrowth.ring_there(data, day - 1)
	if old != WildGrowth.NO_RING:
		for off: Vector2i in WildGrowth.RING_HEART:
			var value: int = data.get_value(WorldData.Layer.VEGETATION, old + off)
			if not WildGrowth.HEART_OF.has(WorldItems.gatherable_for(value)):
				continue
			out.kept_at = middle_px(old + WildGrowth.RING_HEART[0])
			if WildGrowth.is_by_entrance(data, old + off, value):
				by_way -= 1
			else:
				herbs -= 1
	if sprung.has(Reclaimed.AT):
		var by: Vector2i = Vector2i(sprung[Reclaimed.AT] % data.size.x, sprung[Reclaimed.AT] / data.size.x)
		if Reclaimed.lying(data, by).size() <= Reclaimed.MANY:  # more: one of the fields' came up where all of its own lay
			out.reclaimed_at = middle_px(by)
	if by_way >= WildGrowth.ENTRANCE_HERBS:
		out.herbs_at = by_entrance_px(data)
	out.grown = told(WildGrowth.rained_on(data.world_seed, day - 1), maxi(herbs, 0), maxi(mushrooms, 0), stones, data.progress.marked_yesterday(WorldProgress.MARK_LAMPS))
	out.tales = new_tales(data, stood)
	if Belfry.stage(data.progress) > built:
		out.tower = Belfry.stage(data.progress)
	return out


static func told(rained: bool, herbs: int, mushrooms: int, stones: int, lamps: bool = false) -> NamesKo.Grown:
	if lamps and herbs + mushrooms > 0:
		return NamesKo.Grown.AFTER_LAMPS
	if rained and mushrooms > 0:
		return NamesKo.Grown.AFTER_RAIN
	if herbs + mushrooms > 0:
		return NamesKo.Grown.SOME
	return NamesKo.Grown.STONES if stones > 0 else NamesKo.Grown.NONE


static func new_tales(data: WorldData, stood: Array[StringName]) -> Dictionary[StringName, Vector2]:
	var out: Dictionary[StringName, Vector2] = {}
	for id: StringName in VillageTales.standing(data.progress):
		if not stood.has(id) and VillageTales.foot(data, id).is_finite():
			out[id] = VillageTales.foot(data, id)
	return out


static func by_entrance_px(data: WorldData) -> Vector2:
	var way: Rect2i = SurfaceGen.entrance_rect(data)
	return (Vector2(way.position) + Vector2(way.size) / 2.0) * Config.TILE


static func middle_px(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE


## The tiles up to `r` round `at` (px) where one of `kinds` still grows.
static func left_round(data: WorldData, at: Vector2, r: int, kinds: Array[StringName]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var middle: Vector2i = Vector2i((at / Config.TILE).floor())
	for y: int in range(middle.y - r, middle.y + r + 1):
		for x: int in range(middle.x - r, middle.x + r + 1):
			if data.in_bounds(Vector2i(x, y)) and kinds.has(WorldItems.gatherable_at(data, Vector2i(x, y))):
				out.append(Vector2i(x, y))
	return out


static func _put_all(edits: Array[EditLog.WorldEdit], put: Callable) -> void:
	for e: EditLog.WorldEdit in edits:
		put.call(e)
