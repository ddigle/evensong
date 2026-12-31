class_name MixedDay
extends RefCounted
## The days on which heretics are among the corrupted of the second dungeon (● R124, which widens ● R75; docs/design/foes.md "섞이는 날"): one day in EVERY,
## one kind of the first dungeon's, another each time until all of them were there. Which day and which kind is the world's seed's and its day's alone, so
## that every machine finds the same and nothing is kept. They come as the others there do, within the same cap (Arena.roll_kind, where Arena.mixed_on);
## the ambushes, the tomb and the saint call none of them. Whoever is left leaves on the next day (leave).

## PROVISIONAL: the weight of the day's kind beside those of Config.HERETIC_MIX's "dungeon2" (3, 3 and 4), and from how many tiles off the second way down it is told.
const EVERY: int = 3
const WEIGHT: int = 3
const TOLD_TILES: int = 8
const SALT: String = "mixed"


## Which kind is there on day `day` of the world of `world_seed` (&"": none).
static func kind_on(world_seed: int, day: int) -> StringName:
	if day < 1 or posmod(day + hash([world_seed, SALT]), EVERY) != 0:
		return &""
	var kinds: Array = Config.HERETIC_MIX["dungeon"].keys()
	var step: int = 1 + posmod(hash([world_seed, SALT, "step"]), kinds.size() - 1)  # five kinds: every step goes round all of them
	return kinds[posmod(hash([world_seed, SALT, "first"]) + day / EVERY * step, kinds.size())]


## Whoever neither lives in the second dungeon nor is of today's kind goes, once he is after nobody and nobody sees him. Told by his kind alone: a world
## saved on such a day and opened on another needs no word of it. Returns how many went.
static func leave(a: Arena, players: Array[Player]) -> int:
	if a.map_id != Config.MAP_DUNGEON2:
		return 0
	var lives: Dictionary = Config.HERETIC_MIX["dungeon2"]
	var today: StringName = a.mixed_kind()
	var ids: Array[int] = []
	for h: HereticSim in a.heretics:
		if h.alive() and not lives.has(h.kind) and h.kind != today and not h.has_target and not Ambush._seen(a, players, h.pos):
			ids.append(h.id)
	var gone: int = a.remove_heretics(ids) if not ids.is_empty() else 0
	if gone > 0:
		a.count("left_mixed", gone)
	return gone


## Whether one at `feet` on the surface is so near the second way down that he is told of today's.
static func by_the_way(surface: WorldData, feet: Vector2) -> bool:
	var way: Rect2i = SurfaceGen.entrance2_rect(surface) if surface.entrance2_open() else Rect2i()
	return way.has_area() and way.grow(TOLD_TILES).has_point(Aim.feet_cell(feet))
