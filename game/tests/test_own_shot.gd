extends "res://tests/base_test.gd"
## A guest's own shot leaves the bow on his machine as he lets it go and becomes the host's on its way (NetCombat.let_go). A host's arena and a guest's mirror
## of it with so many ticks between them, no wire: what the guest sees of his shot, tick by tick.

const C := preload("res://tests/test_combat.gd")
const FEET: Vector2 = Vector2(168, 170)
const SLOT: int = 1
const T0: int = 100  # the guest lets go then, by his own clock: the last he has heard of the host

var _host: Arena
var _nc: NetCombat
var _p: Player
var _there: Player  # the same one at the host


## What he saw of one shot: where along its way (px), a tick each from the one he let go on; INF: nothing.
class Seen:
	extends RefCounted
	var px: Array[float] = []
	var id: int = 0
	var ended: String = "?"
	var gone: int = -1
	var last: Arena.Shot


func run() -> Array[String]:
	for late: int in [0, 6, 15]:
		_check_far(late)
	_check_met()
	_check_kinds()
	_check_cut()
	_check_friend()
	return failures


func _world(wall_at: Vector2i = Vector2i(-1, -1)) -> void:
	var d: WorldData = C.open_world(Vector2i(50, 24))
	if wall_at.x >= 0:
		C.wall(d, wall_at)
	_host = Arena.new()
	_host.setup(d, 1)
	_host.spawning = false
	_host.logging = true
	_nc = NetCombat.new()
	_nc.reset(d.map_id, d)
	_nc.local_slot = SLOT
	var both: Array[Player] = []
	for i: int in 2:
		var p: Player = Player.new()
		p.setup(d, "archer", FEET)
		add_node(p)
		p.local_input = false
		both.append(p)
	_p = both[0]
	_there = both[1]
	_nc.bodies = {SLOT: _p.get_instance_id()}


## He lets `item` go to the right; the host does it `late` ticks later by his clock, which is as late (cut: it does not at all). `foe`: one stands so far off.
func _shoot(item: StringName, late: int, foe: float = -1.0, cut: bool = false, own: bool = true) -> Array[Seen]:
	var out: Array[Seen] = []
	var h: HereticSim = _host.spawn_heretic(_p.sim_position + Vector2(foe, 0)) if foe > 0.0 else null
	var told: Array[NetProtocol.ShotEvent] = []
	var by_id: Dictionary[int, Seen] = {}
	for i: int in 140:
		var tick: int = T0 + i
		if h != null:
			h.pos = _p.sim_position + Vector2(foe, 0)
			var word: PackedByteArray = NetProtocol.encode_enemies(tick, _host.map_id, 0, _host.enemy_states(tick))
			_nc.on_batch(NetProtocol.decode_enemies(word), word, false)
		if i == 0 and own:
			_nc.sample(float(tick), 6.0)
			_nc.let_go(_p, item, 0, 7)
		if i == late:
			_nc.handled(7, tick)
			if not cut:
				_host.now = tick
				if Skills.ALL.has(item):
					_there.action_aim = 0
					Skills.land(_there, item, _host, [_there], SLOT)
				else:
					_host.player_attack(_there, item, 0, [], SLOT)
		if i >= late:
			_host.now = tick
			for s: Arena.Shot in _host.shots.duplicate():
				_host._step_shot(s, [])
			_host.shots = _host.shots.filter(func(s: Arena.Shot) -> bool: return not s.done)
			for e: NetProtocol.ShotEvent in _host.shot_events:
				e.tick = tick
				told.append(e)
			_host.shot_events.clear()
			if not told.is_empty():
				var news: NetProtocol.ShotEvents = NetProtocol.ShotEvents.new()
				news.ok = true
				news.map = _host.map_id
				news.events = told.duplicate()
				_nc.on_shots(news)
				told.clear()
		_nc.sample(float(tick), 6.0)
		for s: Arena.Shot in _nc.arena.shots:
			if not by_id.has(s.id):
				by_id[s.id] = Seen.new()
				by_id[s.id].px.resize(i)
				by_id[s.id].px.fill(INF)
				out.append(by_id[s.id])
			by_id[s.id].px.append(s.pos.distance_to(s.origin))
			by_id[s.id].id = s.id
			by_id[s.id].last = s
		for one: Seen in out:
			if one.gone < 0 and one.px.size() <= i:
				one.gone = i
				one.ended = one.last.stopped_by
	return out


func _check_far(late: int) -> void:
	var a: Combat.Attack = Combat.attack_for(&"bow")
	var step: float = a.speed / Config.NET_TICK_RATE
	_world()
	var seen: Array[Seen] = _shoot(&"bow", late)
	if not check_eq(seen.size(), 1, "%d late: he sees one arrow, not two" % late):
		return
	var one: Seen = seen[0]
	check(is_equal_approx(one.px[0], step if late == 0 else 0.0), "%d late: it is on the bow as he lets it go (%s)" % [late, one.px[0]])
	var back: int = 0
	var most: float = 0.0
	for i: int in range(1, one.px.size()):
		back += int(one.px[i] < one.px[i - 1] - 0.01)
		most = maxf(most, one.px[i] - one.px[i - 1])
	check(back == 0 and most <= step * 1.01, "%d late: it only goes on, never faster than an arrow goes (%.2f of %.2f px)" % [late, most, step])
	for i: int in range(2 * late + 2, mini(one.px.size(), late + a.life_ticks())):
		if absf(one.px[i] - (i - late + 1) * step) > 0.01:
			check(false, "%d late: from twice that on it is the host's (tick %d: %.1f)" % [late, i, one.px[i]])
			break
	check_eq([one.gone, one.ended], [late + a.life_ticks() - 1, "spent"], "%d late: it is over when the host's is" % late)


## Right before him it waits at what it has met until the host says so; a wall as well.
func _check_met() -> void:
	for foe: float in [30.0, 120.0]:
		_world()
		var one: Seen = _shoot(&"bow", 15, foe)[0]
		var most: float = _most(one)
		check(most < foe and most > foe - 16.0, "%.0f px off: it goes as far as him, no farther (%.1f)" % [foe, most])
		check_eq(one.ended, "heretic", "%.0f px off: and ends there" % foe)
		check(one.gone > 15, "when the host says so (%d)" % one.gone)
	_world(Vector2i(13, 10))
	var at: Seen = _shoot(&"bow", 15)[0]
	check(_most(at) < 13 * Config.TILE - FEET.x + 0.01 and _most(at) > 13 * Config.TILE - FEET.x - 6.0, "it goes into no wall (%.1f)" % _most(at))
	check_eq(at.ended, "wall", "and stops there by the host's word, that it may stick")


static func _most(one: Seen) -> float:
	var out: float = 0.0
	for px: float in one.px:
		out = maxf(out, px)
	return out


func _check_kinds() -> void:
	_world()
	check_eq(_shoot(&"holy_light", 10).size(), 1, "the staff's light")
	_world()
	check_eq(_shoot(Skills.PIERCING_ARROW, 10).size(), 1, "the piercing arrow")
	_world()
	var through: Seen = _shoot(Skills.PIERCING_ARROW, 15, 20.0)[0]
	check(through.px[14] > 20.0, "goes through whom it meets here too, before the host's word (%.1f)" % through.px[14])
	_world()
	var fan: Array[Seen] = _shoot(Skills.FAN_SHOT, 10)
	check_eq(fan.size(), Skills.num_i(Skills.FAN_SHOT, "arrows"), "the fan's, each once")
	for item: StringName in [&"sword", &"pickaxe", &"torch", Skills.TAUNT, Skills.HEAL] as Array[StringName]:
		_nc.own_shots.clear()
		_nc.let_go(_p, item, 0, 1)
		check(_nc.own_shots.is_empty(), "nothing leaves his hand with %s" % item)


## The host had him struck before he let go: there was no arrow.
func _check_cut() -> void:
	_world()
	var one: Seen = _shoot(&"bow", 15, -1.0, true)[0]
	check_eq([one.gone, one.ended], [15 + NetCombat.OWN_SHOT_WAIT, "none"], "it is gone soon after the host's word on that frame, and sticks nowhere")
	check(_nc.own_shots.is_empty(), "nothing is waited for any more")
	_world()
	_nc.sample(100.0, 6.0)
	_nc.let_go(_p, &"bow", 0, 7)
	_nc.reset(_host.map_id, _host.data)
	check(_nc.own_shots.is_empty(), "nor on another map")


## A shot he did not see leave (a friend's, or one his machine did not expect) comes as it did.
func _check_friend() -> void:
	_world()
	var one: Seen = _shoot(&"bow", 15, -1.0, false, false)[0]
	check(one.px[14] == INF and one.px[15] > 0.0, "it is there when the host says so")
	check(one.id > 0, "under the host's number")
