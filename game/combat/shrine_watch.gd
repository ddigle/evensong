class_name ShrineWatch
extends RefCounted
## Who keep the surface's small shrines (docs/design/foes.md "사당을 지키는 자들"; Config.WATCH_*). The first blow on one makes it cry: heretics rise one after
## another out of the corrupted ground round it and go at whoever is nearest. While one of them is up the shrine takes WATCH_PCT percent of a blow; once it is
## broken those still up stand stunned. Of a world where none is broken yet only the first of WATCH comes: there one learns it. Lured away they
## go back to where they rose and keep it on; it does not cry again while one is up, nor for WATCH_REST_TICKS. After that, with nobody about, those still up
## sink back, and the next blow makes it cry anew. Ground that was purified gives nobody. They take nobody's place (Arena.alive_heretics). Stepped by the
## surface's arena; not saved, and neither are they: read again it cries at the next blow.

class Post:
	extends RefCounted
	var came: Array[HereticSim] = []
	var waiting: Array[StringName] = []
	## Ticks to the next one, and looks for ground for it in vain.
	var next_in: int = 0
	var missed: int = 0
	var rest: int = 0

	func up() -> Array[HereticSim]:
		return came.filter(func(h: HereticSim) -> bool: return h.alive())


## By the shrine's index in CorruptionSpread.sources.
var posts: Dictionary[int, Post] = {}


## Who come when shrine `i` of `sp` cries, for so many people (Arena.people_pct).
static func wave(sp: CorruptionSpread, people_pct: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var whole: bool = sp.sources.all(func(s: CorruptionSpread.Source) -> bool: return s.kind != CorruptionSpread.Kind.SHRINE or s.hp > 0)
	var n: int = maxi((1 if whole else Config.WATCH.size()) * people_pct / 100, 1)
	for i: int in n:
		out.append(Config.WATCH[i % Config.WATCH.size()])
	return out


## What of a blow of `amount` gets through to shrine `i`.
func through(i: int, amount: int) -> int:
	return maxi(amount * Config.WATCH_PCT / 100, 1) if amount > 0 and posts.has(i) and not posts[i].up().is_empty() else amount


## Shrine `i` was struck.
func struck(a: Arena, i: int) -> void:
	if not posts.has(i):
		posts[i] = Post.new()
	var p: Post = posts[i]
	if not a.spawning or a.spread.sources[i].hp <= 0 or p.rest > 0 or not p.waiting.is_empty() or not p.up().is_empty():
		return
	p.waiting = wave(a.spread, a.people_pct())
	p.next_in = Config.WATCH_FIRST_TICKS
	p.missed = 0
	p.rest = Config.WATCH_REST_TICKS
	a.count("shrine_cries")
	a.told.emit(NetProtocol.Note.SHRINE_CRIES, a.spread.sources[i].rect.position, 0)


func step(a: Arena, players: Array[Player]) -> void:
	for i: int in posts:
		var p: Post = posts[i]
		var s: CorruptionSpread.Source = a.spread.sources[i]
		p.rest = maxi(p.rest - 1, 0)
		p.came = p.up()
		if s.hp <= 0:
			for h: HereticSim in p.came:
				h.keeper = false
				a.stun_heretic(h, Config.WATCH_LOST_TICKS)
			p.came.clear()  # whoever was still to come does not
		elif not p.waiting.is_empty():
			p.next_in -= 1
			if p.next_in <= 0:
				p.next_in = Config.WATCH_GAP_TICKS
				_rise(a, players, p, s)
		elif p.rest <= 0 and not p.came.is_empty() and _left(p, players, s):
			var ids: Array[int] = []
			for h: HereticSim in p.came:
				ids.append(h.id)
			p.came.clear()
			a.remove_heretics(ids)


## Whether nobody is near shrine `s` or one of those who keep it, and none of them is after anybody.
static func _left(p: Post, players: Array[Player], s: CorruptionSpread.Source) -> bool:
	return p.came.all(func(h: HereticSim) -> bool: return not h.has_target and players.all(func(who: Player) -> bool:
		return minf(who.sim_position.distance_to(h.pos), who.sim_position.distance_to(s.centre_px())) > Config.WATCH_LEFT_PX))


func _rise(a: Arena, players: Array[Player], p: Post, s: CorruptionSpread.Source) -> void:
	var by: Player = null
	for who: Player in players:
		if who.vitals.alive() and (by == null or who.sim_position.distance_to(s.centre_px()) < by.sim_position.distance_to(s.centre_px())):
			by = who
	if by == null or by.sim_position.distance_to(s.centre_px()) > Config.WATCH_LEFT_PX:
		p.waiting.clear()  # he is off: nobody else comes
		return
	var at: Vector2i = ground(a, players, s, by)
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


## Where the next one rises: corrupted ground WATCH_NEAR to WATCH_FAR tiles of walking from the shrine, off every player and the others, the nearest to `by`
## (NO_CELL: none; whoever purified it all, or walled it in, has none come).
static func ground(a: Arena, players: Array[Player], s: CorruptionSpread.Source, by: Player) -> Vector2i:
	var steps: Dictionary[Vector2i, int] = {s.rect.position: 0}
	var queue: Array[Vector2i] = [s.rect.position]
	var best: Vector2i = Walls.NO_CELL
	var least: float = INF
	var k: int = 0
	while k < queue.size():
		var c: Vector2i = queue[k]
		k += 1
		var feet: Vector2 = Arena.spawn_feet(c)
		if steps[c] >= Config.WATCH_NEAR and Purify.is_corrupted(a.data, c) and a.stands_ok(feet, []) and feet.distance_to(by.sim_position) < least \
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


## The shrine that keeper `h` keeps (null: it stands no more). The nearest as he is first drawn is his from then on, as two may be
## nearer to each other than he goes after somebody; a guest's machine, told only that he keeps one, finds it the same way.
static func kept_by(sp: CorruptionSpread, h: HereticSim) -> CorruptionSpread.Source:
	var best: CorruptionSpread.Source = null
	var least: float = INF
	if sp == null or not h.keeper or not h.alive():
		return null
	for i: int in sp.standing_shrines():
		var s: CorruptionSpread.Source = sp.sources[i]
		if s.rect.position == h.keeps:
			return s
		if h.keeps == Walls.NO_CELL and s.centre_px().distance_to(h.pos) < least:
			least = s.centre_px().distance_to(h.pos)
			best = s
	h.keeps = best.rect.position if best != null else h.keeps
	return best
