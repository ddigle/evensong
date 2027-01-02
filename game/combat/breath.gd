class_name Breath
extends RefCounted
## The saint's breath (docs/design/foes.md, 다음 발굴, ○): while the second dungeon's saint sleeps, every BREATH_EVERY_TICKS the tainted floor round each player
## boils (Arena.Fire.rising: a circle fills up, as before any blow) and lies under pools for a while. Cleansed floor lies still for good, so the way to it can
## be opened; its death ends it. Nobody in a fight or on the ground is breathed on, and each sees one come up beside him before one can come up under him.
## Stepped by its arena while someone is on the map (WorldRules.setup_arena). A guest has none: he is told of the pools as of any other (Ground.BREATH).
## Nothing is saved. Its places come from the world's seed, never from the arena's own stream. On some days it is one great circle (great_on, Arena.Fire.great).

## Once one is due, how often it looks whether there is a place for it.
const LOOK_TICKS: int = 30
## So many ticks before it looks it marks where everybody is: who has come GOES_PX or more since then walks (greats).
const MARK_TICKS: int = 8
const GOES_PX: float = 4.0

## Ticks to the next (0 and less: due).
var wait: int = Config.BREATH_FIRST_TICKS
var drawn: int = 0
## Who has seen one (by the player's instance id).
var _saw: Dictionary[int, bool] = {}
var _was_at: Dictionary[int, Vector2] = {}


func step(a: Arena, players: Array[Player]) -> void:
	if a.boss != null and a.boss.fighting():
		a.hush()
		return
	if WorldProgress.boss2_dead(a.data) or a.ambush != null and a.ambush.under_way() or a.tomb != null and a.tomb.fought(a, players):
		return
	wait -= 1
	if posmod(wait, LOOK_TICKS) == MARK_TICKS:
		_was_at.clear()
		for p: Player in players:
			_was_at[p.get_instance_id()] = p.sim_position
	if wait > 0 or -wait % LOOK_TICKS != 0:
		return
	var great: bool = a.mixed_on and great_on(a.data.world_seed, WorldProgress.of(a.data))
	var at: Array[Vector2] = greats(a, players) if great else places(a, players)
	if at.is_empty():
		return
	for spot: Vector2 in at:
		if great:
			a.add_pool(spot, Config.BREATH_GREAT_PX, 0, Config.BREATH_INTERVAL_TICKS, Config.BREATH_GREAT_DAMAGE, false, Config.BREATH_RISE_TICKS)
		else:
			a.add_pool(spot, Config.BREATH_POOL_PX, Config.BREATH_LIES_TICKS, Config.BREATH_INTERVAL_TICKS, Config.BREATH_DAMAGE, false, Config.BREATH_RISE_TICKS)
	for p: Player in players:
		if at.any(func(spot: Vector2) -> bool: return in_view(a, p, spot)):
			_saw[p.get_instance_id()] = true
	drawn += 1
	wait = Config.BREATH_GREAT_EVERY_TICKS if great else Config.BREATH_EVERY_TICKS


## Where pools would come up now, round each player who is up and in no fight (none: nowhere).
func places(a: Arena, players: Array[Player]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var calm: Array[Player] = []
	var spared: Array[Player] = []  # none near these
	var new_to_it: Array[Player] = []
	for p: Player in players:
		if p.vitals.life == Vitals.Life.DEAD:
			continue
		if p.vitals.life == Vitals.Life.DOWN or in_fight(a, p):
			spared.append(p)
			continue
		if not _saw.has(p.get_instance_id()):
			new_to_it.append(p)
			if Purify.is_corrupted(a.data, Aim.feet_cell(p.sim_position)):
				continue
		calm.append(p)
	for p: Player in calm:
		var n: int = 0
		for spot: Vector2 in _tainted_round(a, p):
			if n >= Config.BREATH_SPOTS or out.size() >= Config.BREATH_MOST:
				break
			if out.any(func(o: Vector2) -> bool: return o.distance_to(spot) < Config.BREATH_APART_PX) \
					or spared.any(func(o: Player) -> bool: return o.sim_position.distance_to(spot) <= Config.BREATH_REACH_PX) \
					or new_to_it.any(func(o: Player) -> bool: return o.sim_position.distance_to(spot) <= Config.BREATH_POOL_PX + Config.TILE):
				continue
			out.append(spot)
			n += 1
	return out


## Whether it comes up in one great circle today, in the world of `world_seed` and `p`: two days of it, then two of the small ones, so that the days of the
## roaming pack (Roamers.drives_on), which go by twos, fall on both. Which two is the seed's.
static func great_on(world_seed: int, p: WorldProgress) -> bool:
	return p != null and p.day > 0 and posmod(p.day + hash([world_seed, "breath"]), 4) < 2


## The middles of the great circles that would come up now, one for each player who is up and in no fight, but for who sees another's already. Who has seen none
## yet since he came down has it beside him, and so has he with nowhere to go from one he would stand in.
func greats(a: Arena, players: Array[Player]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Player in players:
		if not p.vitals.alive() or in_fight(a, p) or out.any(func(o: Vector2) -> bool: return in_view(a, p, o)):
			continue
		var beside: Vector2 = Vector2.INF
		for spot: Vector2 in _tainted_round(a, p):
			var far: float = p.sim_position.distance_to(spot)
			var under: bool = far >= Config.BREATH_GREAT_NEAR_PX and far <= Config.BREATH_GREAT_FAR_PX and _saw.has(p.get_instance_id())
			if not under and (beside != Vector2.INF or far <= Config.BREATH_GREAT_PX + Config.TILE) or not _is_fair(a, spot, players):
				continue
			if under:
				beside = spot
				break
			beside = spot
		if beside != Vector2.INF:
			out.append(beside)
	return out


## Whether everybody can get out of a great circle round `spot`: nobody lies in it or has seen none yet, each who stands in it has his way, and whoever walks is not
## in it if he only goes on as he does until it is full (one ahead of him struck nearly all who did not heed it).
func _is_fair(a: Arena, spot: Vector2, players: Array[Player]) -> bool:
	var near: float = Config.BREATH_GREAT_PX + Config.TILE
	for p: Player in players:
		if p.vitals.alive() and goes_to(p).distance_to(spot) <= near and goes_to(p) != p.sim_position:
			return false
		if p.vitals.life == Vitals.Life.DEAD or p.sim_position.distance_to(spot) > near:
			continue
		if not p.vitals.alive() or not _saw.has(p.get_instance_id()) or in_fight(a, p) or not way_off(a, spot, p.sim_position):
			return false
	return true


## Where `p` is when a circle that begins now is full, if he goes on as he went since the last mark, as fast (one who walks is half as fast as one who runs; a
## dash is over by then); where he stands, if he did not go.
func goes_to(p: Player) -> Vector2:
	var went: Vector2 = p.sim_position - _was_at.get(p.get_instance_id(), p.sim_position)
	if went.length() < GOES_PX:
		return p.sim_position
	return p.sim_position + went.limit_length(Config.WALK_SPEED * MARK_TICKS / Config.NET_TICK_RATE) * Config.BREATH_RISE_TICKS / MARK_TICKS


## Whether the straight way from `feet` off the middle `spot` of a great circle is open to beyond its rim, no longer than from NEAR on, and leads to nobody.
static func way_off(a: Arena, spot: Vector2, feet: Vector2) -> bool:
	var far: float = feet.distance_to(spot)
	if far < Config.BREATH_GREAT_NEAR_PX:
		return false
	var way: Vector2 = spot.direction_to(feet)
	var px: float = far
	while px < Config.BREATH_GREAT_PX + Config.BREATH_GREAT_ROOM_PX:
		px += Config.TILE / 4.0
		if not Movement.can_stand(a.data, spot + way * px):
			return false
	var there: Vector2 = spot + way * (Config.BREATH_GREAT_PX + Config.BREATH_GREAT_ROOM_PX)
	return not a.heretics.any(func(h: HereticSim) -> bool: return h.alive() and h.pos.distance_to(there) <= Config.BREATH_GREAT_FOES_PX)


## Whether an enemy that is up and about is near `p`.
static func in_fight(a: Arena, p: Player) -> bool:
	for h: HereticSim in a.heretics:
		if h.alive() and h.state != HereticSim.State.IDLE and h.state != HereticSim.State.RETURN \
				and h.pos.distance_to(p.sim_position) <= Config.BREATH_FIGHT_PX:
			return true
	return false


static func in_view(a: Arena, p: Player, spot: Vector2) -> bool:
	return p.sim_position.distance_to(spot) <= Config.BREATH_REACH_PX and Combat.ground_clear(a.data, p.sim_position, spot)


## Whether a circle on tile `c` lies whole on open floor (a rock stands over the floor and hides what lies close behind it).
static func open_round(d: WorldData, c: Vector2i) -> bool:
	for y: int in range(c.y - 1, c.y + 2):
		for x: int in range(c.x - 1, c.x + 2):
			if not d.in_bounds(Vector2i(x, y)) or Movement.is_blocked(d, Vector2i(x, y)):
				return false
	return true


## The middles of the tainted floor tiles in `p`'s view, the one under him first, the others in an order of this breath's own.
func _tainted_round(a: Arena, p: Player) -> Array[Vector2]:
	var feet: Vector2i = Aim.feet_cell(p.sim_position)
	var r: int = ceili(Config.BREATH_REACH_PX / Config.TILE)
	var rank: Dictionary[Vector2i, int] = {}
	for y: int in range(feet.y - r, feet.y + r + 1):
		for x: int in range(feet.x - r, feet.x + r + 1):
			var c: Vector2i = Vector2i(x, y)
			var spot: Vector2 = middle(c)
			if Purify.is_corrupted(a.data, c) and open_round(a.data, c) and in_view(a, p, spot) and not a.kept_quiet(spot) and not a.in_light(spot):
				rank[c] = -1 if c == feet else absi(hash([a.data.world_seed, drawn, c]))
	var cells: Array[Vector2i] = rank.keys()
	cells.sort_custom(func(m: Vector2i, n: Vector2i) -> bool: return rank[m] < rank[n])
	var out: Array[Vector2] = []
	for c: Vector2i in cells:
		out.append(middle(c))
	return out


static func middle(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
