class_name Belfry
extends RefCounted
## The village's great favour (docs/design/life-days.md; that it is a bell tower ● R126, the rest ○): the dawn after all four villagers have come to live in the
## village (the altar's second tier) a site is staked out, and for each of STAGES stages each of the four asks for one share, handed over whole, to him, in any
## order. With the four of a stage given the tower is a stage further at the next dawn. No day limit, nothing fails, nothing is lost. When it stands, its bell
## rings as every evening begins, and is heard in the dungeons too. The bell tells the hour and does nothing else.
## One number among the villagers' favours says it all (WorldProgress.tales by KEY, as LampHelp's): the stage whose shares come in now times SIXTEEN, and a bit
## for each share given. The site is a plot of the village like a house's (Village.layout), due once the favour has begun.
## In a session the host takes a share like a request of the day (SessionHost._hand) and builds at its dawn; the number goes out behind the villagers' favours
## (NetProtocol.tale_list), so every machine shows the same tower.

const KEY: StringName = &"belfry"
const PLOT: StringName = &"belfry"
const STAGES: int = 4
## The altar's tier all four live here from, and its site is kept from.
const TIER: int = 2
const SIXTEEN: int = 16
## Where it stands (its north-west tile, by the village's kind) and how large. The near village has no room for it: no such favour there.
const AT: Dictionary[int, Vector2i] = {Village.Kind.OAK: Vector2i(31, 21), Village.Kind.RIVER: Vector2i(26, 8)}
const SIZE: Vector2i = Vector2i(3, 2)
## PROVISIONAL (life-days.md's table, counted from the bots' days: 9 to 16 days from an empty bag): what each asks for, and how much for each stage, for one
## player; so much more of it for every further one.
const ASKS: Dictionary[StringName, StringName] = {&"farmer": &"log", &"innkeeper": ItemDB.MONEY, &"smith": &"ingot_copper", &"miller": &"planks"}
const COUNTS: Dictionary[StringName, Array] = {&"farmer": [20, 30, 40, 30], &"innkeeper": [100, 150, 200, 250], &"smith": [3, 4, 5, 6], &"miller": [20, 30, 40, 30]}
const MORE_EACH: float = 0.25
## Who began it, and tells of it.
const HOST: StringName = &"miller"
const WHY_NONE: String = "no share of his is open"
## PROVISIONAL (by ear): the bell rings so many times, so far apart (ticks); on the surface it is heard from its side as if so near (px).
const TOLLS: int = 3
const FIRST_TOLL: int = 60  # after the evening's own sound
const TOLL_TICKS: int = 150
const HEARD_FROM: float = 150.0


## The site's cells, in the village's own.
static func cells(kind: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if AT.has(kind):
		for i: int in SIZE.x * SIZE.y:
			out.append(AT[kind] + Vector2i(i % SIZE.x, i / SIZE.x))
	return out


## The middle of its south edge (world px; INF: that village has none).
static func foot(data: WorldData) -> Vector2:
	var kind: int = Village.kind_of(data)
	if not AT.has(kind):
		return Vector2.INF
	return Vector2((Village.origin_of(data) + AT[kind]) * Config.TILE) + Vector2(SIZE.x / 2.0, SIZE.y) * Config.TILE


## The stage whose shares come in now, from 1 (0: it has not begun, STAGES + 1: it stands).
static func stage(p: WorldProgress) -> int:
	return clampi(p.tale(KEY) / SIXTEEN, 0, STAGES + 1) if p != null else 0


static func stands(p: WorldProgress) -> bool:
	return stage(p) > STAGES


static func given(p: WorldProgress, id: StringName) -> bool:
	return stage(p) >= 1 and not stands(p) and p.tale(KEY) & _bit(id) != 0


static func _bit(id: StringName) -> int:
	return 1 << VillagerTalk.IDS.find(id) if ASKS.has(id) else 0


static func given_by(p: WorldProgress) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(VillagerTalk.IDS.filter(func(id: StringName) -> bool: return given(p, id)))
	return out


## Whose shares of this stage are still open.
static func left(p: WorldProgress) -> Array[StringName]:
	var out: Array[StringName] = []
	if stage(p) >= 1 and not stands(p):
		out.assign(VillagerTalk.IDS.filter(func(id: StringName) -> bool: return not given(p, id)))
	return out


## The share `id` asks for now (null: none is open), for as many as play here.
static func share(p: WorldProgress, id: StringName) -> VillagerTalk.Request:
	return wanted(p, id) if left(p).has(id) else null


## What `id`'s share of this stage is, given or not (null: no stage goes on).
static func wanted(p: WorldProgress, id: StringName) -> VillagerTalk.Request:
	if not ASKS.has(id) or stage(p) < 1 or stands(p):
		return null
	var r: VillagerTalk.Request = VillagerTalk.Request.new()
	r.item = ASKS[id]
	var alone: int = COUNTS[id][stage(p) - 1]
	r.count = ceili(alone * (1.0 + MORE_EACH * (p.people - 1)))
	return r


## Whether wood is asked for and silver is likely to lie about: from the second stage on, while the logs or the planks are not given (the silver axe's card).
static func wants_wood(p: WorldProgress) -> bool:
	return stage(p) >= 2 and left(p).any(func(id: StringName) -> bool: return ASKS[id] in [&"log", &"planks"])


## Hands `id`'s share over from `inv`, whole. Returns why not ("" = done).
static func give(p: WorldProgress, id: StringName, inv: Inventory) -> String:
	var r: VillagerTalk.Request = share(p, id)
	if r == null:
		return WHY_NONE
	if VillagerTalk.held(inv, r.item) < r.count:
		return VillagerTalk.WHY_SHORT
	VillagerTalk.take(inv, r)
	p.tales[KEY] = p.tale(KEY) | _bit(id)
	p.revision += 1
	return ""


## The dawn of a day on surface `data`: the favour begins, or the tower is a stage further. Whether one of these.
static func dawn(data: WorldData) -> bool:
	var p: WorldProgress = data.progress if data != null else null
	if p == null or not AT.has(Village.kind_of(data)) or stands(p):
		return false
	var at: int = stage(p)
	if at == 0 and not VillagerTalk.IDS.all(func(id: StringName) -> bool: return VillagerTalk.lives(data, id)):
		return false
	if at > 0 and not left(p).is_empty():
		return false
	p.tales[KEY] = (at + 1) * SIXTEEN
	p.revision += 1
	return true


## Its number as it goes to a session's guests: a stage there is, and no shares but in one that asks for them, whatever a file had.
static func number(p: WorldProgress) -> int:
	var at: int = stage(p)
	return at * SIXTEEN + (p.tale(KEY) % SIXTEEN if at >= 1 and at <= STAGES else 0)


## Whether `n` is such a number.
static func is_number(n: int) -> bool:
	return n == 0 or n >= SIXTEEN and n <= (STAGES + 1) * SIXTEEN


## The host's number, into a guest's copy of the progress.
static func follow(p: WorldProgress, n: int) -> void:
	if n > 0:
		p.tales[KEY] = n
	else:
		p.tales.erase(KEY)
