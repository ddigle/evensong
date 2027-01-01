class_name LooseRoof
extends RefCounted
## Where the first dungeon's roof is loose (docs/design/foes.md "금 간 천장"; Config.ROOF_*): bends and crossings of its ways, by the world's seed, so every world
## has them and nothing is saved. Not in a room something else happens in, nor before the leader's eyes, nor so near the arrival that no heretic spawns there.
##
## A big blow near one, or a firebomb's fire, and it comes down ROOF_WARN_TICKS later on whoever is under it, player and foe; it hangs anew ROOF_REST_TICKS
## after that, counted while somebody is on the map. The arena that is played steps it; a guest's mirror is told of each fall (`told`).

## The skills whose blow shakes it when it lands, and which of their numbers is how far that reaches; the arrow rain and the rockfall do as they come down
## (Arena._land_strike) and every choice skill does (ChoiceCasts.step). ○ 총괄: every class has one.
const SHAKERS: Dictionary[StringName, String] = {Skills.CRUSHING_BLOW: "reach_px", Skills.HOLY_BURST: "radius_px", Skills.GROUND_SLAM: "radius_px", Skills.SWEEP: "reach_px",
	Thief.FINISHER: "reach_px"}


## One that came loose: what is under it is warned, then hit, then it lies there.
class Drop:
	extends RefCounted
	var id: int = 0
	var age: int = 0
	## Who shook it (node instance id; 0: a foe's fire), and in a mirror the host's tick of age 0.
	var by: int = 0
	var began: int = 0


var places: Array[Vector2i] = []
var falls: Dictionary[Vector2i, Drop] = {}

static var _known: Dictionary[Vector3i, Array] = {}


## Their tiles in the first dungeon of `size`, those with the most floor round them first (none: `size` is no first dungeon's).
static func sites(world_seed: int, size: Vector2i) -> Array[Vector2i]:
	var key: Vector3i = Vector3i(world_seed, size.x, size.y)
	if not _known.has(key):
		_known.clear()  # one world at a time
		_known[key] = _sites(world_seed, size)
	var out: Array[Vector2i] = []
	out.assign(_known[key])
	return out


## The loose roof of map `d` (null: it has none).
static func over(d: WorldData) -> LooseRoof:
	if d.map_id != Config.MAP_DUNGEON:
		return null
	var out: LooseRoof = LooseRoof.new()
	out.places = sites(d.world_seed, d.size)
	return null if out.places.is_empty() else out


## Ticks since what hung over `site` came loose (-1: it hangs), and until it is down (0: it hangs, or lies there).
func age(site: Vector2i) -> int:
	return falls[site].age if falls.has(site) else -1


func left(site: Vector2i) -> int:
	return maxi(Config.ROOF_WARN_TICKS - falls[site].age, 0) if falls.has(site) else 0


## What the fall over `site` goes by (0: it hangs).
func id(site: Vector2i) -> int:
	return falls[site].id if falls.has(site) else 0


## Whether feet at `feet` are where some of it has yet to come down.
func looms(feet: Vector2) -> bool:
	return places.any(func(c: Vector2i) -> bool: return (age(c) < 0 or left(c) > 0) and middle(c).distance_to(feet) <= radius_px())


## Skill `id` of player `p` came down (Skills.land).
static func struck(a: Arena, p: Player, id: StringName) -> void:
	if SHAKERS.has(id):
		a.shake(p.action_target if id == Skills.HOLY_BURST else p.sim_position, Skills.num_f(id, SHAKERS[id]), p.get_instance_id())


## What a blow on the circle of `radius` round `at` would bring down.
func felt(d: WorldData, at: Vector2, radius: float) -> Array[Vector2i]:
	return places.filter(func(c: Vector2i) -> bool:
		return not falls.has(c) and bare(d, c) and middle(c).distance_to(at) <= radius + Config.ROOF_NEAR_PX and Combat.ground_clear(d, at, middle(c)))


## A blow of player `by` (0: a foe's fire) shook the circle of `radius` round `at`: what hangs by a thread within a tile of it comes loose.
func shake(a: Arena, at: Vector2, radius: float, by: int) -> void:
	for c: Vector2i in felt(a.data, at, radius):
		var f: Drop = Drop.new()
		f.id = a.next_id
		a.next_id += 1
		f.by = by
		falls[c] = f
		a.count("roof_shaken")
		if a.logging:
			a.shot_events.append(event(c, a.now))


func step(a: Arena, players: Array[Player]) -> void:
	for c: Vector2i in falls.keys():
		var f: Drop = falls[c]
		f.age += 1
		if f.age == Config.ROOF_WARN_TICKS:
			_land(a, c, f, players)
		elif f.age >= Config.ROOF_WARN_TICKS + Config.ROOF_REST_TICKS:
			falls.erase(c)


## Nobody is left on the map: what was coming down lies there.
func emptied() -> void:
	for f: Drop in falls.values():
		f.age = maxi(f.age, Config.ROOF_WARN_TICKS)


func _land(a: Arena, c: Vector2i, f: Drop, players: Array[Player]) -> void:
	var at: Vector2 = middle(c)
	a.count("roof_falls")
	a.striking = HereticSim.Struck.SIGNATURE
	a.striking_from = at
	for h: HereticSim in a.heretics:
		if a.in_circle(at, radius_px(), h):
			a.hit_heretic(h, maxi(h.max_hp() * Config.ROOF_FOE_PCT / 100, 1), f.by)
			a.count("roof_foes")
			if h.alive():
				a.stun_heretic(h, Config.ROOF_STUN_TICKS)
	a.striking = HereticSim.Struck.AFAR
	a.striking_from = Vector2.INF
	for p: Player in players:
		if not p.vitals.alive() or p.sim_position.distance_to(at) > radius_px() or not Combat.ground_clear(a.data, at, p.sim_position):
			continue
		var ev: int = p.take_hit(roundi(Config.BOSS_PILLARS["player_damage"]), true, false, Element.Hit.NONE)
		p.struck_by(&"roof", ev)
		if ev & PlayerSim.DOWNED:
			a.count("downed")
		if ev & PlayerSim.HURT:
			a.count("player_hits")
			a.count("roof_players")
		elif not ev & PlayerSim.SHED:
			a.count("player_hits_dodged")
			a.near_miss(p)


## As wide as what a broken pillar of the leader's brings down: its warning looks the same.
static func radius_px() -> float:
	return Config.BOSS_PILLARS["fall_radius_px"]


## --test-room=roof: three tiles off the first of them, and two foes beyond it, who come to him under it. Returns where he stands.
func stand_for_test(a: Arena) -> Vector2:
	var ground: Array[Vector2] = []
	for k: int in 16:
		var way: Vector2 = Vector2.from_angle(TAU * k / 16.0)
		if [1.0, 2.0, 3.0].all(func(n: float) -> bool: return Movement.can_stand(a.data, middle(places[0]) + way * n * Config.TILE)):
			ground.append(middle(places[0]) + way * 3.0 * Config.TILE)
	if ground.is_empty():
		return Arena.spawn_feet(places[0])
	ground.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.distance_squared_to(ground[0]) < y.distance_squared_to(ground[0]))
	for i: int in 2:
		a.spawn_heretic(ground[-1 - i % ground.size()])
	return ground[0]


# --- a session: the strike event with NetProtocol.STRIKE_ROOF ------------------------------------------------------------------------------

## What tells a guest of the fall at `site` (host tick `now`), as it begins or, to one who comes later, while it lies there.
func event(site: Vector2i, now: int) -> NetProtocol.ShotEvent:
	var f: Drop = falls[site]
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.STRIKE
	e.id = f.id
	e.sub = NetProtocol.STRIKE_ROOF
	e.owner = NetProtocol.NO_SLOT
	e.tick = maxi(now - f.age, 0)
	e.pos = middle(site)
	e.radius = radius_px()
	e.ticks = Config.ROOF_WARN_TICKS
	return e


## A mirror's: the host says so.
func told(e: NetProtocol.ShotEvent) -> void:
	var c: Vector2i = Vector2i((e.pos / Config.TILE).floor())
	if not places.has(c):
		return
	var f: Drop = Drop.new()
	f.id = e.id
	f.began = e.tick
	falls[c] = f


## A mirror's: as they are at host tick `now`.
func as_at(now: int) -> void:
	for c: Vector2i in falls.keys():
		falls[c].age = maxi(now - falls[c].began, 0)
		if falls[c].age >= Config.ROOF_WARN_TICKS + Config.ROOF_REST_TICKS:
			falls.erase(c)


# --- where -------------------------------------------------------------------------------------------------------------------------------

static func middle(site: Vector2i) -> Vector2:
	return (Vector2(site) + Vector2(0.5, 0.5)) * Config.TILE


## Whether the floor there is as it was: nothing built or grown on it (the bag of who died there may lie on it).
static func bare(d: WorldData, site: Vector2i) -> bool:
	return d.in_bounds(site) and not Walls.is_wall(d, site) and not Walls.is_face(d, site) \
		and d.get_value(WorldData.Layer.PLACEABLE, site) in [WorldData.PLACEABLE_NONE, WorldData.PLACEABLE_BAG]


static func _sites(world_seed: int, size: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var by: DungeonSet = DungeonSet.of(size)
	if by.sizes[Config.MAP_DUNGEON] != size:
		return out
	var built: Array = DungeonGen.as_made(world_seed, size, Config.MAP_DUNGEON)
	var data: WorldData = built[0]
	var gen: DungeonGen.Layout = built[1]
	var boss: Rect2i = BossRoom.choose(data, gen, world_seed).room
	var picks: QuietRooms.Picks = QuietRooms.of(world_seed, size, Config.MAP_DUNGEON)
	var shut: Array[Rect2i] = [boss, picks.chapel, LostHare.room(world_seed, size), BossRoom.walk_of(gen.rooms[gen.arrival_room]), BossRoom.walk_of(gen.rooms[gen.shrine_room])]
	shut.append_array(picks.ambushes)
	var from_arrival: Dictionary[Vector2i, int] = Arena.arrival_distances(data)
	var rows: Array[Array] = []  # [minus the floor round it, how far in, tile]
	for c: Vector2i in from_arrival:
		if from_arrival[c] < by.spawn_from or shut.any(func(r: Rect2i) -> bool: return r.has_area() and r.grow(Config.ROOF_OFF_ROOMS).has_point(c)) \
				or not bare(data, c) or QuietRooms._boss_sees(data, Config.MAP_DUNGEON, boss, c):
			continue
		var ground: int = 0
		for y: int in range(-2, 3):
			for x: int in range(-2, 3):
				ground += int(from_arrival.has(c + Vector2i(x, y)))
		if ground >= Config.ROOF_FLOOR_LEAST:
			rows.append([-ground, from_arrival[c], c])
	rows.sort()
	for row: Array in rows:
		var c: Vector2i = row[2]
		if out.size() == Config.ROOF_PLACES:
			break
		if out.all(func(o: Vector2i) -> bool: return _apart(o, c) >= Config.ROOF_APART) \
				and picks.marks.all(func(o: Vector2i) -> bool: return _apart(o, c) >= Config.ROOF_OFF_MARKS):
			out.append(c)
	return out


static func _apart(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
