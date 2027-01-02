class_name WayOut
extends RefCounted
## docs/design/combat.md: where a dash goes that was pressed without a direction. It goes the way he looks, and who strikes looks at what he strikes: so Space alone under
## the saint's slam took him to the middle of it. Where that would end inside of one of those that go off at once all over their place (the slam, the beams, a
## body about to burst, the great circle of the saint's breath, the third dungeon's circles, of which the scorcher's lie in a row to him), it goes the way that takes him farthest out instead; if none does, as he looks. Nor does it
## take him out of one of them into what burns: out of the blow by any way where there is no better, for the blow costs more. A dash at anything else is as good as one away from it.
## Asked on the machine that pressed it, of what is drawn there (a session's guest has it too); what is sent is a dash with a direction, as if he had held the key.


## The way (one of eight) for somebody at `feet` who looks `looks`.
static func of(a: Arena, feet: Vector2, looks: Vector2i) -> Vector2i:
	if a == null:
		return looks
	var end: Vector2 = _after(a.data, feet, looks)
	var out: bool = _clear(a, end) > 0.0
	if out and (_dry(a, end) > 0.0 or _clear(a, feet) > 0.0):
		return looks
	var best: Vector2i = _farthest(a, feet, true)
	if best == Vector2i.ZERO and not out:
		best = _farthest(a, feet, false)
	return best if best != Vector2i.ZERO else looks


## The way that ends farthest out of them, and (`dry`) in no fire either (ZERO: none does).
static func _farthest(a: Arena, feet: Vector2, dry: bool) -> Vector2i:
	var best: Vector2i = Vector2i.ZERO
	var most: float = 0.0
	for way: Vector2i in Aim.SECTOR_OFFSETS:
		var end: Vector2 = _after(a.data, feet, way)
		var clear: float = minf(_clear(a, end), _dry(a, end)) if dry else _clear(a, end)
		if clear > most:
			most = clear
			best = way
	return best


## Where a dash that way ends, the walls and the water counted.
static func _after(d: WorldData, feet: Vector2, way: Vector2i) -> Vector2:
	for i: int in Config.DASH_TICKS:
		feet = Movement.step(d, feet, way, 1.0 / Config.NET_TICK_RATE, Config.DASH_SPEED)
	return feet


## How far `feet` are out of them (px; 0 or less: in one), by the rules' own reach (BossFight._strike, Arena._burst_body, _breath_lands).
static func _clear(a: Arena, feet: Vector2) -> float:
	var out: float = INF
	for h: HereticSim in a.heretics:
		if h.swell() > 0.0:
			out = minf(out, feet.distance_to(h.pos) - h.num("burst_radius_px"))
		elif h.deep():
			for m: Vector3 in a.trick_marks(h):
				out = minf(out, feet.distance_to(Vector2(m.x, m.y)) - m.z)
	for pool: Arena.Fire in a.pools:
		if pool.rising() and pool.great():
			out = minf(out, feet.distance_to(pool.pos) - pool.radius)
	if a.boss == null or a.boss.sim == null:
		return out
	var body: Vector2 = Combat.body_point(feet)
	for m: BossFight.Beam in a.boss.beams:
		if not m.struck:
			out = minf(out, body.distance_to(m.from + m.dir * clampf((body - m.from).dot(m.dir), 0.0, m.length)) - m.half_width)
	var b: BossSim = a.boss.sim
	if BossSim.like(b.attack) == BossSim.Attack.SLAM and b.state == BossSim.State.ATTACK and not b.stunned() and b.state_ticks < BossSim.strike_tick(b.attack):
		out = minf(out, feet.distance_to(b.pos) - BossSim.attack_num(b.attack, "radius_px"))
	return out


## And how far out of what comes up, burns or is foul there: nobody is sent into it.
static func _dry(a: Arena, feet: Vector2) -> float:
	var out: float = INF
	for f: Arena.Fire in a.fires + a.pools:
		out = minf(out, feet.distance_to(f.pos) - f.radius)
	if a.boss != null:
		for c: BossFight.Circle in a.boss.circles:
			if not c.erupted:
				out = minf(out, feet.distance_to(c.pos) - c.radius)
	return out
