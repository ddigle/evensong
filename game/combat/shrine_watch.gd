class_name ShrineWatch
extends RefCounted
## Who keep the surface's small shrines and the heretics' altar in the first dungeon (docs/design/foes.md "사당을 지키는 자들"; Config.WATCH_*). The first blow
## on one makes it cry: heretics rise one after another round it (on the surface out of the corrupted ground, in the dungeon out of the floor) and go at
## whoever is nearest. While one of them is up the shrine takes WATCH_PCT percent of a blow; once it is
## broken those still up stand stunned. Of a surface where none is broken yet only the first of WATCH comes: there one learns it. Lured away they
## go back to where they rose and keep it on; it does not cry again while one is up, nor for WATCH_REST_TICKS. After that, with nobody about, those still up
## sink back, and the next blow makes it cry anew. Ground that was purified gives nobody. They take nobody's place (Arena.alive_heretics). Stepped by the
## map's arena; not saved, and neither are they: read again it cries at the next blow. A shrine is named by the rect it stands on.

class Post:
	extends RefCounted
	var at: Rect2i
	var came: Array[HereticSim] = []
	var waiting: Array[StringName] = []
	## Ticks to the next one, and looks for ground for it in vain.
	var next_in: int = 0
	var missed: int = 0
	var rest: int = 0

	func up() -> Array[HereticSim]:
		return came.filter(func(h: HereticSim) -> bool: return h.alive())


## By where the shrine's rect begins.
var posts: Dictionary[Vector2i, Post] = {}
## The altar's room (no area: on the surface). Nobody else comes up in it while the altar stands (Arena.kept_quiet): whoever strikes it is to meet those who
## keep it, not also two who stood about.
var floor: Rect2i = Rect2i()


## The shrines of `a`'s map that stand: the surface's small ones, or the first dungeon's altar.
static func stones(a: Arena) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if a.spreading():
		for i: int in a.spread.standing_shrines():
			out.append(a.spread.sources[i].rect)
	elif a.shrine_hp_now() > 0:
		out.append(a.shrine_rect())
	return out


## Whether nobody but those who keep it comes up on tile `c` of `a`'s map.
func holds(a: Arena, c: Vector2i) -> bool:
	return floor.has_point(c) and a.shrine_hp_now() > 0


static func middle(at: Rect2i) -> Vector2:
	return (Vector2(at.position) + Vector2(at.size) / 2.0) * Config.TILE


## Who come when one of `a`'s shrines cries, for the people there (Arena.people_pct).
static func wave(a: Arena) -> Array[StringName]:
	var out: Array[StringName] = []
	var whole: bool = a.spreading() \
			and a.spread.sources.all(func(s: CorruptionSpread.Source) -> bool: return s.kind != CorruptionSpread.Kind.SHRINE or s.hp > 0)
	var who: Array[StringName] = Config.WATCH if a.spreading() else Config.WATCH_ALTAR
	var n: int = maxi((1 if whole else who.size()) * a.people_pct() / 100, 1)
	for i: int in n:
		out.append(who[i % who.size()])
	return out


## What of a blow of `amount` gets through to the shrine on `at`.
func through(at: Rect2i, amount: int) -> int:
	var kept: bool = posts.has(at.position) and not posts[at.position].up().is_empty()
	return maxi(amount * Config.WATCH_PCT / 100, 1) if amount > 0 and kept else amount


## The shrine on `at` was struck.
func struck(a: Arena, at: Rect2i) -> void:
	if not posts.has(at.position):
		posts[at.position] = Post.new()
	var p: Post = posts[at.position]
	p.at = at
	if not a.spawning or not stones(a).has(at) or p.rest > 0 or not p.waiting.is_empty() or not p.up().is_empty():
		return
	p.waiting = wave(a)
	p.next_in = Config.WATCH_FIRST_TICKS
	p.missed = 0
	p.rest = Config.WATCH_REST_TICKS
	a.count("shrine_cries")
	a.told.emit(NetProtocol.Note.SHRINE_CRIES, at.position, 0)


func step(a: Arena, players: Array[Player]) -> void:
	if posts.is_empty():
		return
	var stand: Array[Rect2i] = stones(a)
	for p: Post in posts.values() as Array[Post]:
		p.rest = maxi(p.rest - 1, 0)
		p.came = p.up()
		if not stand.has(p.at):
			for h: HereticSim in p.came:
				h.keeper = false
				a.stun_heretic(h, Config.WATCH_LOST_TICKS)
			p.came.clear()  # whoever was still to come does not
		elif not p.waiting.is_empty():
			p.next_in -= 1
			if p.next_in <= 0:
				p.next_in = Config.WATCH_GAP_TICKS
				_rise(a, players, p)
		elif p.rest <= 0 and not p.came.is_empty() and _left(p, players):
			var ids: Array[int] = []
			for h: HereticSim in p.came:
				ids.append(h.id)
			p.came.clear()
			a.remove_heretics(ids)


## Whether nobody is near their shrine or one of those who keep it, and none of them is after anybody.
static func _left(p: Post, players: Array[Player]) -> bool:
	return p.came.all(func(h: HereticSim) -> bool: return not h.has_target and players.all(func(who: Player) -> bool:
		return minf(who.sim_position.distance_to(h.pos), who.sim_position.distance_to(middle(p.at))) > Config.WATCH_LEFT_PX))


func _rise(a: Arena, players: Array[Player], p: Post) -> void:
	var by: Player = null
	var it: Vector2 = middle(p.at)
	for who: Player in players:
		if who.vitals.alive() and (by == null or who.sim_position.distance_to(it) < by.sim_position.distance_to(it)):
			by = who
	if by == null or by.sim_position.distance_to(it) > Config.WATCH_LEFT_PX:
		p.waiting.clear()  # he is off: nobody else comes
		return
	var at: Vector2i = ground(a, players, p.at, by)
	if at == Walls.NO_CELL:
		p.missed += 1
		if p.missed >= Config.WATCH_MISSES:
			p.waiting.clear()
		return
	var kind: StringName = p.waiting.pop_front()
	var h: HereticSim = a.spawn_heretic(Arena.spawn_feet(at), kind)
	h.keeper = true
	h.alert_by = by.get_instance_id()
	h.alert_ticks = Config.HERETIC_ALERT_TICKS
	p.came.append(h)
	a.add_burst(Arena.BurstKind.ROOT_DUG, h.pos, float(Config.TILE))


## Where the next one rises: ground (on the surface corrupted ground) within WATCH_FAR tiles of walking from the shrine on `at`, off every player and the
## others, the nearest to `by` (NO_CELL: none; whoever purified it all, or walled it in, has none come).
static func ground(a: Arena, players: Array[Player], at: Rect2i, by: Player) -> Vector2i:
	var steps: Dictionary[Vector2i, int] = {}
	var queue: Array[Vector2i] = []
	for y: int in range(at.position.y, at.end.y):
		for x: int in range(at.position.x, at.end.x):
			steps[Vector2i(x, y)] = 0
			queue.append(Vector2i(x, y))
	var ash: bool = a.map_id == Config.MAP_SURFACE
	var best: Vector2i = Walls.NO_CELL
	var least: float = INF
	var k: int = 0
	while k < queue.size():
		var c: Vector2i = queue[k]
		k += 1
		var feet: Vector2 = Arena.spawn_feet(c)
		if (not ash or Purify.is_corrupted(a.data, c)) and a.stands_ok(feet, []) and feet.distance_to(by.sim_position) < least \
				and players.all(func(p: Player) -> bool: return p.sim_position.distance_to(feet) >= Config.WATCH_OFF_PX) \
				and not a.heretics.any(func(h: HereticSim) -> bool: return h.alive() and h.pos.distance_to(feet) < 1.5 * Config.TILE):
			least = feet.distance_to(by.sim_position)
			best = c
		if steps[c] < Config.WATCH_FAR:
			for d: Vector2i in DungeonGen.STEPS:
				var n: Vector2i = c + d
				if not steps.has(n) and a.data.in_bounds(n) and not Arena.terrain_blocked(a.data, n) and Movement.can_stand(a.data, Arena.spawn_feet(n)):
					steps[n] = steps[c] + 1
					queue.append(n)
	return best


## The map's last player left: who has not risen yet does not.
func emptied() -> void:
	for p: Post in posts.values() as Array[Post]:
		p.waiting.clear()


## The shrine of `a` that keeper `h` keeps (empty: it stands no more). The nearest as he is first drawn is his from then on, as two may be
## nearer to each other than he goes after somebody; a guest's machine, told only that he keeps one, finds it the same way.
static func kept_by(a: Arena, h: HereticSim) -> Rect2i:
	var best: Rect2i = Rect2i()
	var least: float = INF
	if not h.keeper or not h.alive():
		return best
	for at: Rect2i in stones(a):
		if at.position == h.keeps:
			return at
		if h.keeps == Walls.NO_CELL and middle(at).distance_to(h.pos) < least:
			least = middle(at).distance_to(h.pos)
			best = at
	h.keeps = best.position if best.has_area() else h.keeps
	return best
