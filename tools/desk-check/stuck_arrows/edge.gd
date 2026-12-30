extends "stops.gd"
## What is seen where the altar's light stops a crossbow's bolt, at night: three of them shoot at the player who stands in it. For edge.txt; OUT/stuck_<map>_<what>.png:
##   edge_one: seven moments of one place in a row, 3 ticks apart (the shards go along the light's edge, to both sides, not back)
##   edge_all: the whole picture a few ticks after the bolts of all three got there at once: the most there can be
##   edge_charge: seven moments of a flagellant whose charge the light ends
##   edge_night_1 .. 6: the whole picture every 10 ticks while each shoots as often as in play
## In play they aim at nobody who stands in it (Arena.can_target): there it is a bolt let go at one who then steps in, or at a friend behind him.
const BACK: float = 44.0  # px: so far within the edge he stands, and so far beyond it they do
const BEYOND: float = 52.0
const APARTS: PackedFloat32Array = [0.42, 0.34, 0.27]  # radians between them, the widest that has room

var _apart: float = 0.0


func _course(_f: BossFight) -> void:
	var a: Arena = _main.arena_here()
	var d: WorldData = _main.current_world().data
	var best: float = -1.0
	for i: int in 96 * APARTS.size():
		_apart = APARTS[i / 96]
		if _clear_way(d, a.safe, TAU * i / 96.0):
			best = TAU * (i % 96) / 96.0
			break
	if best < 0.0:
		_say("no open way out of the light")
		return
	_main.player.vitals.invuln_ticks = 100000
	_main.player.teleport(_round(a.safe, best, -BACK))
	var foes: Array[HereticSim] = []
	for i: int in 3:
		foes.append(a.spawn_heretic(_round(a.safe, best + (i - 1) * _apart, BEYOND), HereticSim.CROSSBOW))
	await _wait(500)
	var me: Vector2 = Combat.body_point(_main.player.sim_position)
	for all: bool in [false, true]:
		var b: BossFight.Bolt = null
		for h: HereticSim in foes:
			if all or h == foes[1]:
				a._shoot_bolt(h, (me - Combat.body_point(h.pos)).normalized())
				b = a.bolts[-1]
		while not b.done and a.safe.center.distance_to(b.pos) - a.safe.radius > b.speed / 60.0 * STEP * 2:
			await physics_frame
		var at: Vector2 = a.safe.center + (Combat.body_point(foes[1].pos) - a.safe.center).normalized() * a.safe.radius
		var rows: Dictionary[String, Image] = {}
		var bits: int = 0
		for i: int in MOMENTS:
			var whole: Image = await _look()
			if all and i == 4 and whole != null:
				whole.save_png("%s/stuck_%s_edge_all.png" % [OS.get_environment("OUT"), _tag])
			_put(rows, "one", whole, at, i)
			bits = maxi(bits, View3D.live.debris.get_child_count())
			await _wait(STEP)
		_say("%s: %d bolts still fly, %d burst at once, stopped by %s" % ["all" if all else "one", a.bolts.size(), bits, b.stopped_by])
		if not all and rows.has("one"):
			rows["one"].save_png("%s/stuck_%s_edge_one.png" % [OS.get_environment("OUT"), _tag])
		await _wait(60)
	await _charge(a, foes[1])
	var every: int = roundi(HereticSim.kind_num(HereticSim.CROSSBOW, "telegraph") + HereticSim.kind_num(HereticSim.CROSSBOW, "cooldown") + HereticSim.kind_num(HereticSim.CROSSBOW, "recover"))
	for t: int in every * 2 + 60:
		for i: int in 3:
			if t % every == i * every / 3:
				a._shoot_bolt(foes[i], (me - Combat.body_point(foes[i].pos)).normalized())
		await physics_frame
		if t >= every * 2 and (t - every * 2) % 10 == 0:
			var n: int = (t - every * 2) / 10 + 1
			_say("night_%d: %d bolts fly, %d bits" % [n, a.bolts.size(), View3D.live.debris.get_child_count()])
			var whole: Image = await _look()
			if whole != null:
				whole.save_png("%s/stuck_%s_edge_night_%d.png" % [OS.get_environment("OUT"), _tag, n])


func _charge(a: Arena, from: HereticSim) -> void:
	var h: HereticSim = a.spawn_heretic(from.pos, HereticSim.FLAGELLANT)
	from.pos += (from.pos - a.safe.center).normalized() * 40.0
	h.attack_dir = (a.safe.center - h.pos).normalized()
	h.facing = RigData.facing_toward(h.pos, a.safe.center)
	h.state = HereticSim.State.ATTACK
	h.state_ticks = h.telegraph()
	for t: int in 60:
		await physics_frame
		if h.state_ticks > h.telegraph() and a.safe.center.distance_to(h.pos) - a.safe.radius < 14.0:
			break
	var rows: Dictionary[String, Image] = {}
	var bits: int = 0
	var at: Vector2 = a.safe.center + (h.pos - a.safe.center).normalized() * a.safe.radius
	for i: int in MOMENTS:
		_put(rows, "charge", await _look(), at, i)
		bits = maxi(bits, View3D.live.debris.get_child_count())
		await _wait(STEP)
	_say("charge: %d burst, it stands %.0f px from the light" % [bits, a.safe.center.distance_to(h.pos) - a.safe.radius])
	if rows.has("charge"):
		rows["charge"].save_png("%s/stuck_%s_edge_charge.png" % [OS.get_environment("OUT"), _tag])
	a.heretics.erase(h)
	await _wait(60)


func _round(light: SafeZone, angle: float, out: float) -> Vector2:
	return light.center + Vector2.from_angle(angle) * (light.radius + out)


func _clear_way(d: WorldData, light: SafeZone, angle: float) -> bool:
	var me: Vector2 = _round(light, angle, -BACK)
	if not Movement.can_stand(d, me):
		return false
	for i: int in 3:
		var foe: Vector2 = _round(light, angle + (i - 1) * _apart, BEYOND)
		if not Movement.can_stand(d, foe) or not Combat.line_clear(d, Combat.body_point(me), Combat.body_point(foe)):
			return false
	return true
