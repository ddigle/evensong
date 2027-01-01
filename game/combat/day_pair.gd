class_name DayPair
extends RefCounted
## Which two of the first dungeon's five heretics most of those down there are today (docs/design/foes.md "오늘의 무리", ○): from the second day on another
## two each day, all five pairs by turns, and never one of yesterday's two. Which, is the world's seed's and its day's alone, so that every machine finds the
## same and nothing is kept (as MixedDay). Only who comes up by himself is drawn so (Arena.roll_kind, where Arena.pairs_on): how many there are, how fast
## they come, the elites and what they drop is as ever, and the rooms (Ambush, Chapel), the hauler and the day's mark have their own.

## How many in a hundred of those who come up are of each kind on a pair's days, the two first. Each pair shares one kind with the next in this ring and none with
## the one after that: so the days go round it in steps of two, one way or the other.
## PROVISIONAL: a day is to cost about as much as one without a pair (HP lost in ten minutes alone, who heeds half the warnings, iron, hour_bot.gd's walk, five
## classes in six worlds: 182 without, 190, 188, 181, 190 and 178 in the order below, each within 5 or 6% of chance). For each he fells one loses 4.9 HP to
## flagellants, 3.2 to crossbows, 2 to knives, 1 to firebombs, none to priests: with 35 and 35 and the rest as on any day, knife_firebomb and crossbow_priest cost
## 24% less, so a quarter are flagellants on those.
const PAIRS: Dictionary[StringName, Dictionary] = {
	&"priest_flagellant": {HereticSim.PRIEST: 35, HereticSim.FLAGELLANT: 35, HereticSim.KNIFE: 17, HereticSim.CROSSBOW: 9, HereticSim.FIREBOMB: 4},
	&"firebomb_flagellant": {HereticSim.FIREBOMB: 35, HereticSim.FLAGELLANT: 35, HereticSim.KNIFE: 17, HereticSim.CROSSBOW: 9, HereticSim.PRIEST: 4},
	&"knife_firebomb": {HereticSim.KNIFE: 35, HereticSim.FIREBOMB: 30, HereticSim.FLAGELLANT: 24, HereticSim.CROSSBOW: 8, HereticSim.PRIEST: 3},
	&"knife_crossbow": {HereticSim.KNIFE: 35, HereticSim.CROSSBOW: 35, HereticSim.FLAGELLANT: 15, HereticSim.PRIEST: 8, HereticSim.FIREBOMB: 7},
	&"crossbow_priest": {HereticSim.CROSSBOW: 35, HereticSim.PRIEST: 30, HereticSim.FLAGELLANT: 24, HereticSim.KNIFE: 8, HereticSim.FIREBOMB: 3},
}
const STEPS: Array[int] = [2, 3]
## PROVISIONAL: the first day that has one, and from how many tiles off the way down it is told.
const FROM_DAY: int = 2
const TOLD_TILES: int = 8
const SALT: String = "pair"


## The pair of day `day` of the world of `world_seed`, a key of PAIRS (&"": none).
static func on(world_seed: int, day: int) -> StringName:
	if day < FROM_DAY:
		return &""
	var step: int = STEPS[posmod(hash([world_seed, SALT, "step"]), STEPS.size())]
	return PAIRS.keys()[posmod(hash([world_seed, SALT]) + day * step, PAIRS.size())]


## The two of `pair`.
static func two(pair: StringName) -> Array:
	return PAIRS[pair].keys().slice(0, 2)


## The first step of a new day with anybody down there: who came up by himself on another day, is whole, after nobody and out of everybody's sight, is drawn again
## where he stands. Without it the six left over from yesterday were the first to be met. Who stood there when the world was opened stays (no file says how he
## came). Returns how many were.
static func turn(a: Arena, players: Array[Player]) -> int:
	var p: WorldProgress = WorldProgress.of(a.data) if a.pairs_on else null
	if a.map_id != Config.MAP_DUNGEON or p == null or players.is_empty() or a.pair_day == p.day:
		return 0
	a.pair_day = p.day
	var old: Array[int] = []
	var at: Array[Vector2] = []
	for h: HereticSim in a.heretics:
		if a.rolled.has(h.id) and h.alive() and not h.elite and h.hp == h.max_hp() and not h.has_target and not h.errand and not Ambush._seen(a, players, h.pos):
			old.append(h.id)
			at.append(h.pos)
	a.remove_heretics(old)
	var stay: Dictionary[int, bool] = {}
	for h: HereticSim in a.heretics:
		if a.rolled.has(h.id):
			stay[h.id] = true
	a.rolled = stay
	for feet: Vector2 in at:
		a.rolled[a.spawn_heretic(feet, a.roll_kind(a.next_id)).id] = true
	return old.size()


## Whether one at `feet` on the surface is so near the way down that he is told of today's.
static func by_the_way(surface: WorldData, feet: Vector2) -> bool:
	var way: Rect2i = SurfaceGen.entrance_rect(surface)
	return way.has_area() and way.grow(TOLD_TILES).has_point(Aim.feet_cell(feet))
