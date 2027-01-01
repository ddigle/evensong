class_name FirstField
extends RefCounted
## The farmer's three seeds (docs/design/life-first.md, ○ 2027-01-01): once a world, from its second day on, he gives with his thanks for the day's request
## what a first field takes: the seeds, and his old sickle to who has none. He waters it until it is ripe, so that what is sown before one goes down is
## there to be cut when one comes up. No line of the game's led to farming before. Who has reaped here already is not given them.
## Alone only (Main._step_first_field). What grows is read from the village's garden; how far it has come, and for how many nights, is one number by its
## name (KEY) among the villagers' favours (WorldProgress.tales, as LostHare's): no new field in the file.

const KEY: StringName = &"field"
const WHO: StringName = &"farmer"
const SEED: StringName = &"seed_healing"
const SEEDS: int = 3
const FROM_DAY: int = 2
## The seeds are his and not all sown; they grow; they are ripe and he has been told; it is over.
enum At { NONE, GIVEN, GROWS, RIPE, OVER }
## PROVISIONAL: a night's weight in the number, and after how many nights the row asks for no more sowing, and for nothing at all: who does not care for it
## is not reminded for good.
const NIGHT: int = 8
const SOWS_NIGHTS: int = 2
const MOST_NIGHTS: int = 3


static func at(p: WorldProgress) -> At:
	return p.tale(KEY) % NIGHT as At if p != null else At.NONE


## Whether there is anything to look after.
static func runs(p: WorldProgress) -> bool:
	return at(p) in [At.GIVEN, At.GROWS, At.RIPE]


static func _put(p: WorldProgress, now: At) -> void:
	p.tales[KEY] = p.tale(KEY) / NIGHT * NIGHT + now


## The garden of `data`: x plots to sow, y crops that grow, z ripe ones. A withered one is none of them.
static func plots(data: WorldData) -> Vector3i:
	var out: Vector3i = Vector3i.ZERO
	for c: Vector2i in VillageFavour._garden(data):
		var f: Farming.Field = Farming.field_at(data, c)
		if f != null and f.kind != Farming.KIND_NONE:
			out += Vector3i.ZERO if f.withered else Vector3i(0, 0, 1) if f.ripe() else Vector3i(0, 1, 0)
		elif Farming.is_tilled(data, c) and (f != null or data.get_value(WorldData.Layer.VEGETATION, c) == 0) \
				and data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE and Farming.withers_at(data, c).is_empty():
			out.x += 1  # dry bare soil is no Field
	return out


## What he gives to who holds `inv` with today's thanks ([item, count] each; empty: nothing today). All of it or none: without the room it is another day's.
static func gifts(data: WorldData, inv: Inventory) -> Array:
	var p: WorldProgress = WorldProgress.of(data)
	if p == null or p.day < FROM_DAY or at(p) != At.NONE or plots(data).x < SEEDS or data.collection != null and data.collection.progress_of(&"crops_reaped") > 0:
		return []
	var out: Array = [[SEED, SEEDS]]
	if RightTool.lack(inv, Farming.SICKLE) != RightTool.Lack.BAG:
		out.append([Farming.SICKLE, 1])
	return out if VillagerTalk._give(Crafting.copy_of(inv), out) == 0 else []


static func give(p: WorldProgress, inv: Inventory, its: Array) -> void:
	VillagerTalk._give(inv, its)
	_put(p, At.GIVEN)


## A night has passed.
static func night_over(p: WorldProgress) -> void:
	p.tales[KEY] = p.tale(KEY) + NIGHT


## How far it is now with `garden` (plots), `seeds` of them in his bag; `may_tell`: he may be called to it (else what is ripe waits to be said).
static func step(p: WorldProgress, garden: Vector3i, seeds: int, may_tell: bool) -> At:
	var now: At = at(p)
	var nights: int = p.tale(KEY) / NIGHT
	if now == At.GIVEN and (garden.y + garden.z >= SEEDS or seeds == 0 or garden.x == 0 or nights >= SOWS_NIGHTS):
		now = At.GROWS
	if now == At.GROWS:
		if garden.y + garden.z == 0:
			now = At.OVER
		elif may_tell and (garden.y == 0 or garden.z >= SEEDS):
			now = At.RIPE
	if now == At.RIPE and garden.z == 0 or nights >= MOST_NIGHTS:
		now = At.OVER
	if now != at(p):
		_put(p, now)
	return now


## The middle of the garden.
static func middle(data: WorldData) -> Vector2i:
	var its: Array[Vector2i] = VillageFavour._garden(data)
	var sum: Vector2i = Vector2i.ZERO
	for c: Vector2i in its:
		sum += c
	return sum / maxi(its.size(), 1)
