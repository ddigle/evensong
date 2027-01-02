class_name FirstField
extends RefCounted
## The farmer's three seeds (docs/design/life-first.md, ○ 2027-01-01): once a world, from its second day on, he gives with his thanks for the day's request
## what a first field takes: the seeds, and his old sickle to who has none. He waters it until it is ripe, so that what is sown before one goes down is
## there to be cut when one comes up. No line of the game's led to farming before. Who has reaped here already is not given them.
## Of who plays together the one who hands the request over has the seeds, and anyone may sow and cut (SessionHost._step_first_field). What grows is read from the village's garden; how far it has come, and for how many nights, is one number by its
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


## Of this run: the day it was looked at last, who of those here (by class) had his seeds last, how many crops stood there before them (the wind sows too,
## Morning), whether any was sown since; who sowed or cut here (a bit for each slot), and whether any was cut.
var _day: int = -1
var _had: Array[String] = []
var _stood: int = 0
var _sown: bool = false
var by: int = 0
var cut: bool = false


## `who` has just been given them (give).
func given(data: WorldData, who: String) -> void:
	var garden: Vector3i = plots(data)
	_stood = garden.y + garden.z
	_had = [who]
	by = 0
	cut = false


## `who` of slot `slot` has gone, and another may have his class and his slot soon.
func left(slot: int, who: String) -> void:
	_had.erase(who)
	by &= ~(1 << slot)


## One look at it, of the machine whose world it is: the nights, his watering (`put`: an edit), how far it has come. `bags`: of who plays here, by class.
func look(data: WorldData, farm: Farm, put: Callable, bags: Dictionary[String, Inventory], may_tell: bool) -> At:
	var p: WorldProgress = WorldProgress.of(data)
	if not runs(p):
		_day = -1
		return at(p)
	var seeds: int = 0
	var has: Array[String] = []
	for who: String in bags:
		var n: int = bags[who].count_of(SEED)
		seeds += n
		if n > 0:
			has.append(who)
	if at(p) != At.RIPE:
		VillageFavour.water(data, farm, put)
	var garden: Vector3i = plots(data)
	var night: bool = _day >= 0 and p.day > _day
	# without a friend here whom he may have handed them to, he need not wait for the night
	if at(p) == At.GIVEN and not _sown and seeds == 0 and garden.y + garden.z <= _stood and bags.size() == 1 and not _had.is_empty():
		_put(p, At.OVER)
	elif night:
		night_over(p, _sown, seeds, not _had.is_empty())
	if night and not _sown:
		_stood = garden.y + garden.z
	_sown = garden.y + garden.z > _stood
	_day = p.day
	if seeds > 0:
		_had = has
	return step(p, garden, seeds, may_tell) if at(p) != At.GIVEN or seeds > 0 or _sown else at(p)


## Who plays in slot `slot` sowed on tile `c`, or `cuts` there.
func worked(data: WorldData, slot: int, c: Vector2i, cuts: bool) -> void:
	if runs(WorldProgress.of(data)) and VillageFavour._garden(data).has(c):
		by |= 1 << slot
		cut = cut or cuts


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


## What of it has come into `inv` since the hand-over `a` was asked for, as a guest finds it there ([]: nothing); `others`: what came with the thanks anyway.
static func came(a: VillagerTalk.Asked, others: Array, inv: Inventory) -> Array:
	var n: int = inv.count_of(SEED) - a.seeds
	for row: Array in others:
		var item: StringName = row[0]
		var many: int = row[1]
		n -= many if item == SEED else 0
	if a.id != WHO or n < SEEDS:
		return []
	return [[SEED, SEEDS], [Farming.SICKLE, 1]] if inv.count_of(Farming.SICKLE) > a.sickles else [[SEED, SEEDS]]


static func give(p: WorldProgress, inv: Inventory, its: Array) -> void:
	VillagerTalk._give(inv, its)
	_put(p, At.GIVEN)


## A night has passed, with `seeds` of them in the bags of who plays here. None `sown` and none left: who had them has sold or lost them, and it is over; or he
## (`stays`: not) has gone with them, and the farmer gives three more, to the next who brings him what he asks for.
static func night_over(p: WorldProgress, sown: bool, seeds: int, stays: bool) -> void:
	if at(p) == At.GIVEN and not sown and seeds == 0:
		p.tales[KEY] = At.OVER if stays else At.NONE
		return
	p.tales[KEY] = mini(p.tale(KEY) / NIGHT + 1, MOST_NIGHTS) * NIGHT + at(p)


## Whether the row asks for them to be sown.
static func asks_to_sow(p: WorldProgress) -> bool:
	return at(p) == At.GIVEN and p.tale(KEY) / NIGHT < SOWS_NIGHTS


## How far it is now with `garden` (plots), `seeds` of them in the bags; `may_tell`: he may be called to it (else what is ripe waits to be said).
static func step(p: WorldProgress, garden: Vector3i, seeds: int, may_tell: bool) -> At:
	var now: At = at(p)
	var nights: int = p.tale(KEY) / NIGHT
	if now == At.GIVEN and garden.y + garden.z > 0 and (garden.y + garden.z >= SEEDS or seeds == 0 or garden.x == 0 or nights >= SOWS_NIGHTS):
		now = At.GROWS
		if nights >= SOWS_NIGHTS:  # sown late, it is looked after all the same
			nights = 0
			p.tales[KEY] = At.GIVEN
	if now == At.GROWS:
		if garden.y + garden.z == 0:
			now = At.OVER
		elif may_tell and (garden.y == 0 or garden.z >= SEEDS):
			now = At.RIPE
	if now == At.RIPE and garden.z == 0 or now != At.GIVEN and nights >= MOST_NIGHTS:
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
