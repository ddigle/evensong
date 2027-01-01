class_name WayOut
extends RefCounted
## docs/design/combat.md: where a dash goes that was pressed without a direction. It goes the way he looks, and who strikes looks at what he strikes: so Space alone under
## the saint's slam took him to the middle of it. Where that would leave him inside of something that is about to go off, it goes the way that takes him farthest out instead.
## Asked on the machine that pressed it, of what is drawn there (a session's guest has it too); what is sent is a dash with a direction, as if he had held the key.


## The way (one of eight) for somebody at `feet` who looks `looks`.
static func of(a: Arena, feet: Vector2, looks: Vector2i) -> Vector2i:
	if a == null or _clear(a, feet) > 0.0:
		return looks
	var ahead: Vector2 = _after(a.data, feet, looks)
	if _clear(a, ahead) > 0.0:
		return looks
	var best: Vector2i = looks
	var most: float = 0.0
	for way: Vector2i in Aim.SECTOR_OFFSETS:
		var end: Vector2 = _after(a.data, feet, way)
		var clear: float = minf(_clear(a, end), _dry(a, end))
		if clear > most:
			most = clear
			best = way
	return best


## Where a dash that way ends.
static func _after(d: WorldData, feet: Vector2, way: Vector2i) -> Vector2:
	for i: int in Config.DASH_TICKS:
		feet = Movement.step(d, feet, way, 1.0 / Config.NET_TICK_RATE, Config.DASH_SPEED)
	return feet


## How far `feet` are out of all that goes off around its maker, under somebody or along a line (px; 0 or less: in it). Not what strikes before its maker, or runs, or flies:
## a dash through those is as good as one away (Player.NO_DASH_HELPS).
static func _clear(a: Arena, feet: Vector2) -> float:
	var out: float = INF
	for h: HereticSim in a.heretics:
		if h.swell() > 0.0:
			out = minf(out, feet.distance_to(h.pos) - h.num("burst_radius_px"))
	var f: BossFight = a.boss
	if f == null or f.sim == null:
		return out
	for c: BossFight.Circle in f.circles:
		if not c.erupted:
			out = minf(out, feet.distance_to(c.pos) - c.radius)
	var body: Vector2 = Combat.body_point(feet)
	for m: BossFight.Beam in f.beams:
		if not m.struck:
			out = minf(out, body.distance_to(m.from + m.dir * clampf((body - m.from).dot(m.dir), 0.0, m.length)) - m.half_width)
	var b: BossSim = f.sim
	if b.attack == BossSim.Attack.SLAM and b.state == BossSim.State.ATTACK and not b.stunned() and b.state_ticks < BossSim.strike_tick(b.attack):
		out = minf(out, feet.distance_to(b.pos) - BossSim.attack_num(b.attack, "radius_px"))
	return out


## And how far out of what burns or is foul already: nobody is sent into it.
static func _dry(a: Arena, feet: Vector2) -> float:
	var out: float = INF
	for of_them: Array[Arena.Fire] in [a.fires, a.pools] as Array[Array]:
		for f: Arena.Fire in of_them:
			out = minf(out, feet.distance_to(f.pos) - f.radius)
	return out
