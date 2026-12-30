class_name VillageFavour
extends RefCounted
## What a villager does in return on handing its request over, beside the silver (docs/design/life.md "발굴", ○): the farmer waters some dry plots of the
## village's garden, the miller tells tomorrow morning's weather (the morning's after it once his pinwheel tells that one, VillageTales), the innkeeper on which side the nearest heretic shrine stands, the smith on which side
## of the dungeon's stairs ore is left. Once a request (Main.talk_to); what was told, not done, is told once more at the next talk that day (VillagerTalk.Visit.tells_again).
## The same as the last time gives way to its thanks (lasting); that next talk has it all the same.
## They tell a side, never a place.
## Only the farmer's changes anything: wet plots, as a watering can makes them (water: the lone game's, or the session's host).

## PROVISIONAL: so many plots at the most: the rest stays the player's work.
const WATERS: int = 4


## The words of `id`'s favour ("": none of it) on day `day`, he who handed over at `feet` on `data`, of class `class_id`; `below`: the first dungeon's data
## (null: not there). `watered`: how many plots the farmer has just watered.
static func words(id: StringName, data: WorldData, below: WorldData, day: int, feet: Vector2, class_id: String, watered: int) -> String:
	match id:
		&"farmer":
			if watered > 0:
				return NamesKo.FAVOUR_WATERED.format({"n": watered})
			return NamesKo.FAVOUR_NO_DRY if _garden(data).any(func(c: Vector2i) -> bool: return _sown(Farming.field_at(data, c))) else NamesKo.FAVOUR_UNSOWN
		&"miller":
			if VillageTales.stands(WorldProgress.of(data), &"miller"):
				return NamesKo.FAVOUR_WEATHER_AFTER[Weather.kind_of(data.world_seed, day + 2, 0)]
			return NamesKo.FAVOUR_WEATHER[Weather.kind_of(data.world_seed, day + 1, 0)]
		&"innkeeper":
			var shrines: Array[Vector2i] = _cells(data, WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_ASH_SHRINE)
			return NamesKo.favour_side(NamesKo.FAVOUR_SHRINE, _nearest(shrines, feet) - feet) if not shrines.is_empty() else NamesKo.FAVOUR_NO_SHRINE
		&"smith":
			return _ore_words(below, class_id)
	return ""


## The dry plots of the village's garden the farmer waters: planted, still growing, WATERS at the most.
static func dry_plots(data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in _garden(data):
		var f: Farming.Field = Farming.field_at(data, c)
		if out.size() < WATERS and f != null and not f.wet and not f.withered and not f.ripe():
			out.append(c)
	return out


## The farmer waters those of `data`, whose fields `farm` keeps; `put` applies an edit. How many he did.
static func water(data: WorldData, farm: Farm, put: Callable) -> int:
	var n: int = 0
	for c: Vector2i in dry_plots(data):
		var r: Farm.Result = farm.water(Villagers.feet(c + Vector2i.DOWN), c)  # beside it, as one waters
		for e: EditLog.WorldEdit in r.edits:
			put.call(e)
		n += 1 if r.ok() else 0
	return n


## What `id`'s favour's `words` tell that holds until somebody does something about it: the shrine that stands, the ore that is left, nothing to water. Said
## twice running it is only noise (VillagerTalk.Visit.same_again). "": the plots he watered and tomorrow's weather, another day's each time. With the
## shrines on `data`: one broken, the next on the same side is news.
static func lasting(id: StringName, words: String, data: WorldData) -> String:
	if words.is_empty() or id == &"smith" or words in [NamesKo.FAVOUR_NO_DRY, NamesKo.FAVOUR_UNSOWN]:
		return words
	return "%s %d" % [words, FirstDeed.shrines_on(data)] if id == &"innkeeper" else ""


## Whether `id`'s favour is something it tells, which a bubble may have said to nobody (the farmer's lies there to be seen).
static func is_told(id: StringName) -> bool:
	return id != &"farmer"


static func _garden(data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var kind: int = Village.kind_of(data)
	if kind != Village.Kind.NONE:
		for off: Vector2i in Village.layout(kind).soil:
			out.append(off + Village.origin_for(data.size, kind))
	return out


static func _sown(f: Farming.Field) -> bool:
	return f != null and f.kind != Farming.KIND_NONE


## Iron for a miner, who alone can cut it; copper for the others, and for him when no iron is left.
static func _ore_words(below: WorldData, class_id: String) -> String:
	if below == null:
		return ""
	var stairs: Array[Rect2i] = below.footprints(WorldData.PLACEABLE_EXIT)
	if stairs.is_empty():
		return ""
	var from: Vector2 = DungeonGen.arrival_below(stairs[0])
	for ore: int in ([Walls.ORE_IRON, Walls.ORE_COPPER] if class_id == "miner" else [Walls.ORE_COPPER]) as Array[int]:
		var veins: Array[Vector2i] = _cells(below, WorldData.Layer.ORE, ore)
		if not veins.is_empty():
			return NamesKo.favour_side(NamesKo.FAVOUR_IRON if ore == Walls.ORE_IRON else NamesKo.FAVOUR_COPPER, _nearest(veins, from) - from)
	return NamesKo.FAVOUR_NO_ORE


static func _cells(data: WorldData, layer: int, value: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var i: int = data.layers[layer].find(value)
	while i >= 0:
		out.append(Vector2i(i % data.size.x, i / data.size.x))
		i = data.layers[layer].find(value, i + 1)
	return out


static func _nearest(cells: Array[Vector2i], to: Vector2) -> Vector2:
	var best: Vector2 = Vector2.INF
	for c: Vector2i in cells:
		var at: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
		if at.distance_to(to) < best.distance_to(to):
			best = at
	return best
