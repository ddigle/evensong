class_name Breath
extends RefCounted
## The saint's breath (docs/design/foes.md, 다음 발굴, ○): while the second dungeon's saint sleeps, every BREATH_EVERY_TICKS the tainted floor round each player
## boils (Arena.Fire.rising: a circle fills up, as before any blow) and lies under pools for a while. Cleansed floor lies still for good, so the way to it can
## be opened; its death ends it. Nobody in a fight or on the ground is breathed on, and each sees one come up beside him before one can come up under him.
## Stepped by its arena while someone is on the map (WorldRules.setup_arena). A guest has none: he is told of the pools as of any other (Ground.BREATH).
## Nothing is saved. Its places come from the world's seed, never from the arena's own stream.

## Once one is due, how often it looks whether there is a place for it.
const LOOK_TICKS: int = 30

## Ticks to the next (0 and less: due).
var wait: int = Config.BREATH_FIRST_TICKS
var drawn: int = 0
## Who has seen one (by the player's instance id).
var _saw: Dictionary[int, bool] = {}


func step(a: Arena, players: Array[Player]) -> void:
	if a.boss != null and a.boss.fighting():
		a.hush()
		return
	if WorldProgress.boss2_dead(a.data) or a.ambush != null and a.ambush.under_way() or a.tomb != null and a.tomb.fought(a, players):
		return
	wait -= 1
	if wait > 0 or -wait % LOOK_TICKS != 0:
		return
	var at: Array[Vector2] = places(a, players)
	if at.is_empty():
		return
	for spot: Vector2 in at:
		a.add_pool(spot, Config.BREATH_POOL_PX, Config.BREATH_LIES_TICKS, Config.BREATH_INTERVAL_TICKS, Config.BREATH_DAMAGE, false, Config.BREATH_RISE_TICKS)
	for p: Player in players:
		if at.any(func(spot: Vector2) -> bool: return in_view(a, p, spot)):
			_saw[p.get_instance_id()] = true
	drawn += 1
	wait = Config.BREATH_EVERY_TICKS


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
