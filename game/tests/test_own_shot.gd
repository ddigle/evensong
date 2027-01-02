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
var _stop_heard: int = -1  # on which tick of _shoot he heard that it was stopped
## For the next _shoot: with which of his frames (he begins with 3 and lets go with 7) he is said to have been struck, how many ticks after the state that has
## handled them the host's word of the shot comes, and how many ticks one picture of his takes.
var _hit: int = -1
var _word_late: int = 0
var _every: int = 1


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
	_check_clock()
	_check_word()
	_check_slow()
	_check_kinds()
	_check_cut()
	_check_friend()
	_check_bottle()
	_check_skills()
	_check_stays()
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
## `off`: by how many ticks it takes the host's time wrong from tick 8 to 30.
## `there`: how far off the one he sees at `foe` stands at the host.
func _shoot(item: StringName, late: int, foe: float = -1.0, cut: bool = false, own: bool = true, off: int = 0, there: float = -1.0) -> Array[Seen]:
	var out: Array[Seen] = []
	var h: HereticSim = _host.spawn_heretic(_p.sim_position + Vector2(foe, 0)) if foe > 0.0 else null
	var told: Array[NetProtocol.ShotEvent] = []
	var by_id: Dictionary[int, Seen] = {}
	_stop_heard = -1
	for i: int in 140:
		var tick: int = T0 + i
		if h != null:
			h.pos = _p.sim_position + Vector2(foe, 0)
			var word: PackedByteArray = NetProtocol.encode_enemies(tick, _host.map_id, 0, _host.enemy_states(tick))
			_nc.on_batch(NetProtocol.decode_enemies(word), word, false)
			h.pos = _p.sim_position + Vector2(there if there > 0.0 else foe, 0)
		if i == 0 and own:
			_nc.sample(float(tick), 6.0, {}, float(tick))
			_p.action_tick = 4
			_nc.let_go(_p, item, 0, 7)
		if i == late:
			_nc.handled(7, tick, _hit)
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
				_stop_heard = i if e.kind == NetProtocol.ShotEvent.Kind.END else _stop_heard
			_host.shot_events.clear()
		if i >= late + _word_late:
			if not told.is_empty():
				var news: NetProtocol.ShotEvents = NetProtocol.ShotEvents.new()
				news.ok = true
				news.map = _host.map_id
				news.events = told.duplicate()
				_nc.on_shots(news)
				told.clear()
		if i % _every > 0:
			continue
		_nc.sample(float(tick + (off if i >= 8 and i < 30 else 0)), 6.0, {}, float(tick))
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
			if one.gone < 0 and one.px.size() <= i and _every == 1:
				one.gone = i
				one.ended = one.last.stopped_by
	_hit = -1
	_word_late = 0
	_every = 1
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


## What this machine takes for the host's time goes back and on again (Interpolation.RemoteClock), and whom he sees is not quite where the host has him: the arrow
## goes on for all that, and makes up what it was behind without a leap.
func _check_clock() -> void:
	var step: float = Combat.attack_for(&"bow").speed / Config.NET_TICK_RATE
	for row: Array in [[-6, -1.0, -1.0], [6, -1.0, -1.0], [0, 60.0, 20.0], [0, 20.0, 60.0], [-6, 60.0, 30.0], [-6, 20.0, 100.0]]:
		var off: int = row[0]
		var foe: float = row[1]
		var there: float = row[2]
		_world()
		var seen: Array[Seen] = _shoot(&"bow", 15, foe, false, true, off, there)
		var what: String = "%d ticks off, he at %.0f seen at %.0f: " % [off, there, foe]
		if not check_eq(seen.size(), 1, what + "one arrow"):
			continue
		var px: Array[float] = seen[0].px
		var least: float = 0.0
		var most: float = 0.0
		for i: int in range(1, px.size()):
			least = minf(least, px[i] - px[i - 1])
			most = maxf(most, px[i] - px[i - 1])
		check(least > -0.01 and most <= step * NetCombat.OWN_HASTE + 0.01, what + "never back, and no leap (%.1f .. %.1f px a tick)" % [least, most])
		check(foe > 0.0 or range(9, 15).all(func(i: int) -> bool: return px[i] > px[i - 1] + 1.0), what + "nor does it stand still")
		check(foe < there or foe < 0.0 or seen[0].gone <= _stop_heard, what + "once it is said to have met him nearer it flies no farther (%d, %d)" % [seen[0].gone, _stop_heard])
		check_eq(seen[0].ended, "spent" if foe < 0.0 else "heretic", what + "it ends as the host's does")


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
	_world()
	for item: StringName in [&"sword", &"pickaxe", &"torch", Skills.TAUNT, Skills.HEAL] as Array[StringName]:
		_nc.let_go(_p, item, 0, 1)
		check(_nc.shots.is_empty() and _nc.flasks.is_empty(), "nothing leaves his hand with %s" % item)


## The host had him struck before he let go: there was no arrow.
func _check_cut() -> void:
	_world()
	var one: Seen = _shoot(&"bow", 15, -1.0, true)[0]
	check_eq([one.gone, one.ended], [15 + NetCombat.OWN_WAIT_TICKS - 1, "none"], "it is gone soon after the host's word on that frame, and sticks nowhere")
	check(_nc.shots.is_empty(), "nothing is waited for any more")
	for row: Array in [[2, NetCombat.OWN_WAIT_TICKS - 1], [3, 0], [6, 0], [7, NetCombat.OWN_WAIT_TICKS - 1]]:
		_world()
		_hit = row[0]
		var more: int = row[1]
		one = _shoot(&"bow", 15, -1.0, true)[0]
		check_eq([one.gone, one.ended], [15 + more, "none"], "at once if he was struck between his beginning and his letting go (with frame %d)" % row[0])
	# the next one is none of the one that never was
	_world()
	_p.action_tick = 4
	_nc.sample(100.0, 6.0)
	_nc.let_go(_p, &"bow", 0, 7)
	_nc.sample(110.0, 6.0)
	_nc.handled(7, 108, 6)
	_nc.sample(111.0, 6.0)
	check(_nc.arena.shots.is_empty(), "setup: struck, and none is seen")
	_nc.let_go(_p, &"bow", 0, 47)
	_nc.sample(112.0, 6.0)
	var next: int = _nc.arena.shots[0].id
	_host.now = 113
	_host.player_attack(_there, &"bow", 0, [], SLOT)
	for e: NetProtocol.ShotEvent in _host.shot_events:
		e.tick = 113
	var news: NetProtocol.ShotEvents = NetProtocol.ShotEvents.new()
	news.ok = true
	news.map = _host.map_id
	news.events = _host.shot_events.duplicate()
	_nc.on_shots(news)
	_nc.sample(114.0, 6.0)
	check(_nc.arena.shots.size() == 1 and _nc.arena.shots[0].id == next, "the host's word of the next is of that one")
	_world()
	_nc.sample(100.0, 6.0)
	_nc.let_go(_p, &"bow", 0, 7)
	_nc.reset(_host.map_id, _host.data)
	check(_nc.shots.is_empty(), "nor on another map")


## The word of the shot is resent when it is lost, a state is not: it may come after the state that had handled the frame, even when he is seen to have been
## struck then. It is one arrow all the same: at the most it is not seen for a while.
func _check_word() -> void:
	for hit: int in [-1, 5]:
		for later: int in [1, 3, 8, 20, 40]:
			_world()
			_hit = hit
			_word_late = later
			var seen: Array[Seen] = _shoot(&"bow", 15)
			var what: String = "the word %d ticks after the state%s: " % [later, ", which has him struck" if hit > 0 else ""]
			if not check_eq(seen.size(), 1, what + "one arrow"):
				continue
			var back: bool = false
			for i: int in range(1, seen[0].px.size()):
				back = back or seen[0].px[i] < seen[0].px[i - 1] - 0.01
			check(not back and seen[0].last.stopped_by == "spent", what + "it goes on, and ends as the host's does (%s)" % seen[0].last.stopped_by)


## A machine that shows a picture every third tick or so: the arrow is as far on as on another.
func _check_slow() -> void:
	_world()
	var quick: Array[float] = _shoot(&"bow", 15)[0].px
	_world()
	_every = 4
	var slow: Array[float] = _shoot(&"bow", 15)[0].px
	for i: int in [3, 7, 12]:
		check(absf(slow[i] - quick[i * 4]) < 4.0, "every fourth tick: %.1f px on, not %.1f" % [slow[i], quick[i * 4]])


## A shot he did not see leave (a friend's, or one his machine did not expect) comes as it did.
func _check_friend() -> void:
	_world()
	var one: Seen = _shoot(&"bow", 15, -1.0, false, false)[0]
	check(one.px[14] == INF and one.px[15] > 0.0, "it is there when the host says so")
	check(one.id > 0, "under the host's number")


## The herbalist's bottle leaves his hand the same way, and breaks when and where the host's does.
func _check_bottle() -> void:
	for row: Array in [[0, false], [6, false], [15, false], [15, true]]:
		var late: int = row[0]
		var cut: bool = row[1]
		_world()
		var what: String = "a bottle %d late%s: " % [late, ", cut" if cut else ""]
		var at: Vector2 = Combat.body_point(FEET) + Vector2(70, 0)
		_p.action_anim = RigData.Anim.THROW
		_nc.sample(float(T0), 6.0)
		_nc.let_go(_p, &"potion_poison", 0, 7, at)
		_p.action_anim = -1
		var px: Array[float] = []
		var ids: Dictionary[int, bool] = {}
		var broke: int = -1
		var splash: int = -1
		for i: int in 80:
			_host.now = T0 + i
			if i == late:
				_nc.handled(7, T0 + i, -1)
				if not cut:
					_host.throw_potion(_there, &"potion_poison", ItemDB.Grade.COMMON, at, SLOT)
			if i >= late:
				for f: Arena.Flask in _host.flasks:
					_host._step_flask(f, [])
			for e: NetProtocol.ShotEvent in _host.shot_events:
				broke = i if e.kind == NetProtocol.ShotEvent.Kind.SPLASH else broke
				_nc._on_flask(e)
			_host.shot_events.clear()
			_nc.sample(float(T0 + i), 6.0)
			check(_nc.arena.flasks.size() <= 1, what + "one at a time")
			for f: Arena.Flask in _nc.arena.flasks:
				ids[f.id] = true
				px.append(f.pos.distance_to(f.origin))
			splash = i if splash < 0 and not _nc.arena.splashes.is_empty() else splash
		check(ids.size() == 1 and px[0] < Config.THROW_SPEED / Config.NET_TICK_RATE + 0.01, what + "in his hand as he lets it go, and the same one all the way (%s)" % ids)
		var back: int = 0
		for i: int in range(1, px.size()):
			back += int(px[i] < px[i - 1] - 0.01)
		check_eq(back, 0, what + "it never goes back")
		var step: float = Config.THROW_SPEED / Config.NET_TICK_RATE
		check(late == 0 or absf(px[late - 1] - ((late - 1) * NetCombat.OWN_PACE + 1.0) * step) < step, what + "on its way before the host's word (%.1f px)" % px[late - 1])
		if not cut and late < 15:
			check(absf(px[2 * late + 2] - (late + 3) * step) < 0.01, what + "and then the host's (%.1f px)" % px[2 * late + 2])
		if cut:
			check_eq([px.size(), splash], [late + NetCombat.OWN_WAIT_TICKS - 1, -1], what + "gone soon after the host's word, and nothing breaks")
		else:
			check(broke > late and splash == broke and px.size() == broke, what + "it breaks when the host's does (%s)" % [[broke, splash, px.size()]])
		_nc.sample(T0 + NetCombat.OWN_KEEP_AT_MOST + 1.0, 6.0)
		check(_nc.flasks.is_empty(), what + "nothing is left of it")


## What a skill of his shows as it lands is there as his hand comes down, the same as the host's; the host's word of it begins no second one, however late.
func _check_skills() -> void:
	for id: StringName in NetCombat.OWN_SHOWS:
		for row: Array in [[0, 0, -1], [6, 0, -1], [15, 0, -1], [25, 0, -1], [6, 12, -1], [15, 0, 5], [15, 4, 5], [6, 4, 5], [15, -1, 5], [15, -1, -1]] as Array[Array]:
			var late: int = row[0]
			var word: int = row[1]
			var hit: int = row[2]
			_check_skill(id, late, word, hit)
	_world()
	_p.action_skill_target = _friend(100).get_instance_id()
	_nc.sample(T0, 6.0, {}, T0)
	_nc.let_go(_p, Skills.HEAL, 0, 7)
	check(_nc.bursts.is_empty(), "a heal on one who is whole: nothing is shown")
	_p.action_skill_target = _friend(50).get_instance_id()
	_nc.bodies.erase(2)
	_nc.let_go(_p, Skills.HEAL, 0, 9)
	check(_nc.bursts.is_empty(), "nor on one who has gone from this map as it was said")


## Skill `id`, the host `late` ticks later, its word of it another `word` after that (-1: it never lands there); `hit`: with which of his frames he was struck.
func _check_skill(id: StringName, late: int, word: int, hit: int) -> void:
	_world()
	var class_id: String = ""
	for c: String in Config.CLASSES:
		class_id = c if Skills.slot_of(c, id) >= 0 else class_id
	var friend: Player = _friend(50)
	for p: Player in [_p, _there] as Array[Player]:
		p.character.class_id = class_id
		p.skills.resource = 100
		p.action_tick = 4
		p.action_aim = 9
		p.action_skill = id
		p.action_target = _p.sim_position + Vector2(40, 12)
		p.action_skill_target = friend.get_instance_id()
	_host.kinds_on = true
	_host.slots = {_there.get_instance_id(): SLOT, friend.get_instance_id(): 2}
	_nc.bodies[2] = friend.get_instance_id()
	var what: String = "%s, %d late, its word %d after%s: " % [id, late, word, ", struck" if hit > 0 else ""]
	var ids: Dictionary[int, bool] = {}
	var ages: Array[int] = []
	var most: int = 0
	var his: Arena.Burst = null
	var word_of: Array[NetProtocol.ShotEvent] = []
	for i: int in 80:
		if i == 0:
			_nc.sample(T0, 6.0, {}, T0)
			_nc.let_go(_p, id, _p.action_aim, 7)
		if i == late:
			_nc.handled(7, T0 + i, hit)
			if word >= 0:
				_host.now = T0 + i
				check(Skills.land(_there, id, _host, [_there, friend], SLOT).ok(), what + "setup: it lands")
				_host.announce_skill_events()
				word_of = _host.shot_events.filter(func(e: NetProtocol.ShotEvent) -> bool: return e.kind == NetProtocol.ShotEvent.Kind.BURST)
		if i == late + word and word >= 0:
			var news: NetProtocol.ShotEvents = NetProtocol.ShotEvents.new()
			news.ok = true
			news.map = _host.map_id
			news.events = word_of
			_nc.on_shots(news)
		_nc.sample(T0 + i, 6.0, {}, T0 + i)
		most = maxi(most, _nc.arena.bursts.size())
		for b: Arena.Burst in _nc.arena.bursts:
			ids[b.id] = true
			his = b
		ages.append(_nc.arena.bursts[0].age if not _nc.arena.bursts.is_empty() else -1)
	check(ids.size() == 1 and most == 1 and ages[0] == 0, what + "one, as his hand comes down (%d, %d at once)" % [ids.size(), most])
	var seen: int = ages.filter(func(a: int) -> bool: return a >= 0).size()
	var cut: bool = hit > 0  # out of sight from the state on that has him struck, and it stays so though the host tells of it after all
	var begins: int = 0
	for i: int in ages.size():
		begins += int(ages[i] >= 0 and (i == 0 or ages[i - 1] < 0))
	check_eq(begins, 1, what + "it is begun once: one sound, one light")
	check_eq(seen, late if cut else Config.SKILL_BURST_TICKS, what + "for so many ticks")
	if word >= 0:
		var e: NetProtocol.ShotEvent = word_of[0]
		check(his.kind == e.sub and his.pos == e.pos and his.radius == e.radius and his.aim == e.aim and his.arc_deg == e.arc_deg and his.owner_id == _p.get_instance_id(),
			what + "the same as there (%s %s %.0f %d %.0f)" % [his.kind, his.pos, his.radius, his.aim, his.arc_deg])
	_nc.sample(T0 + NetCombat.OWN_KEEP_AT_MOST + 1, 6.0, {}, T0 + NetCombat.OWN_KEEP_AT_MOST + 1)
	check(_nc.bursts.is_empty(), what + "nothing is left of it")


## And what stays on the ground: it is there as his hand comes down, one from first to last, never gets younger, comes down and ends when the host's does, and where
## the host never had it goes out as it came.
func _check_stays() -> void:
	var all: Array[StringName] = []
	all.append_array(NetCombat.OWN_STRIKES.keys())
	all.append_array(NetCombat.OWN_ZONES.keys())
	all.append_array(Config.CHOICE_ROWS.keys())
	for id: StringName in all:
		for row: Array in [[0, 0, -1], [6, 0, -1], [12, 0, -1], [15, 3, -1], [12, 20, -1], [12, 6, 5], [12, -1, 5], [12, -1, -1]] as Array[Array]:
			var late: int = row[0]
			var word: int = row[1]
			var hit: int = row[2]
			_check_stay(id, late, word, hit)
	_world()
	_ready_for(Skills.ARROW_RAIN, null)
	_p.skills.resource = 0
	_nc.sample(T0, 6.0, {}, T0)
	_nc.let_go(_p, Skills.ARROW_RAIN, 0, 7)
	_ready_for(Skills.STAR_RAIN, null)
	_nc.let_go(_p, Skills.STAR_RAIN, 0, 7)
	check(_nc.strikes.is_empty() and _nc.casts_on.is_empty(), "nor what he has too little for, nor stars with nobody to fall on")
	_check_stars_grow()


## Both of him stand ready for `id`; `foe`: he has hit that one.
func _ready_for(id: StringName, foe: HereticSim) -> void:
	for p: Player in [_p, _there] as Array[Player]:
		for c: String in Config.CLASSES:
			if Skills.slot_of(c, id) >= 0 or Skills.choices(c).has(id):
				p.character.class_id = c
		p.skills.resource = 100
		p.skills.choice = id if Skills.is_choice(id) else &""
		p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 20)
		p.action_tick = 4
		p.action_aim = 9
		p.action_skill = id
		p.action_target = _p.sim_position + Vector2(60, 12)
	_host.slots = {_there.get_instance_id(): SLOT}
	if foe != null:
		var word: PackedByteArray = NetProtocol.encode_enemies(T0 - 10, _host.map_id, 0, _host.enemy_states(T0 - 10))
		_nc.on_batch(NetProtocol.decode_enemies(word), word, false)
		_host.casts.note(_there.get_instance_id(), foe)
		_nc.marks[ChoiceCasts.name_of(foe)] = T0 - 10


## The host has `id` come down and tells of it.
func _host_lands(id: StringName, tick: int, what: String) -> Array[NetProtocol.ShotEvent]:
	_host.now = tick
	_host.shot_events.clear()
	check(Skills.land(_there, id, _host, [_there], SLOT).ok(), what + "setup: it lands")
	_host.announce_skill_events()
	return _host.shot_events.filter(func(e: NetProtocol.ShotEvent) -> bool:
		return e.kind in [NetProtocol.ShotEvent.Kind.STRIKE, NetProtocol.ShotEvent.Kind.ZONE, NetProtocol.ShotEvent.Kind.CAST])


func _told(events: Array[NetProtocol.ShotEvent]) -> void:
	var news: NetProtocol.ShotEvents = NetProtocol.ShotEvents.new()
	news.ok = true
	news.map = _host.map_id
	news.events = events
	_nc.on_shots(news)


## Skill `id` as _check_skill's.
func _check_stay(id: StringName, late: int, word: int, hit: int) -> void:
	_world()
	_ready_for(id, _host.spawn_heretic(FEET + Vector2(40, 0)))
	var what: String = "%s, %d late, its word %d after%s: " % [id, late, word, ", struck" if hit > 0 else ""]
	var ids: Dictionary[int, bool] = {}
	var ages: Array[int] = []
	var downs: Array[int] = []  # when each blow of a cast came down
	var most: int = 0
	var events: Array[NetProtocol.ShotEvent] = []
	var place: Vector2 = Vector2.INF
	for i: int in 420:
		if i == 0:
			_nc.sample(T0, 6.0, {}, T0)
			_nc.let_go(_p, id, _p.action_aim, 7)
		if i == late:
			_nc.handled(7, T0 + i, hit)
			if word >= 0:
				events = _host_lands(id, T0 + i, what)
		if i == late + word and word >= 0:
			_told(events)
		_nc.sample(T0 + i, 6.0, {}, T0 + i)
		var age: int = -1
		var n: int = 0
		for s: Arena.Strike in _nc.arena.strikes:
			ids[s.id] = true
			n += 1
			age = s.age
			place = s.pos
		for z: Arena.Zone in _nc.arena.zones:
			ids[z.id] = true
			n += 1
			age = z.age
			place = z.pos
		for c: ChoiceCasts.Cast in _nc.arena.casts.list:
			ids[c.id] = true
			n += 1
			age = c.age
			place = c.spots[0]
			while downs.size() < c.done:
				downs.append(i)
		most = maxi(most, n)
		ages.append(age)
	check(ids.size() == 1 and most == 1 and ages[0] == 0, what + "one, as his hand comes down (%d, %d at once, %d old)" % [ids.size(), most, ages[0]])
	var back: int = 0
	var last: int = -1
	var till: int = 0
	for i: int in ages.size():
		if ages[i] >= 0:
			back += int(ages[i] < last)
			last = ages[i]
			till = i
	if word < 0:
		var gone: int = late + (0 if hit > 0 else NetCombat.OWN_WAIT_TICKS)
		check(till >= gone - 2 and till <= gone + 8, what + "it is gone by itself soon after (%d, %d)" % [till, gone])
		check(_nc.strikes.is_empty() and _nc.zones.is_empty() and _nc.casts_on.is_empty(), what + "nothing is left of it")
		return
	var e: NetProtocol.ShotEvent = events[0]
	check(place.distance_to(e.spots[0] if e.kind == NetProtocol.ShotEvent.Kind.CAST else e.pos) < 1.0, what + "where the host has it (%s)" % place)
	var ends: int = e.ticks
	if e.kind == NetProtocol.ShotEvent.Kind.CAST:
		var c: ChoiceCasts.Cast = ChoiceCasts.shown(e)
		ends = c.over_at()
		check_eq(downs.size(), c.spots.size(), what + "every blow comes down")
		for k: int in downs.size():
			var there: int = late + c.lands_at(k)
			check(downs[k] == there or 2 * c.lands_at(k) < there and downs[k] < there or downs[k] <= late + word, what + "blow %d with the host's (%d, %d)" % [k, downs[k], there])
	if word < ends:
		check_eq(till, late + ends - 1, what + "it ends when the host's does")
	if late + word < late + NetCombat.OWN_WAIT_TICKS and hit < 0:
		check_eq(back, 0, what + "it never gets younger")


## He hit one more before the host had him loose the stars: they are as many as the host says, and it is the same rain.
func _check_stars_grow() -> void:
	_world()
	var first: HereticSim = _host.spawn_heretic(FEET + Vector2(40, 0))
	var other: HereticSim = _host.spawn_heretic(FEET + Vector2(0, 40))
	_ready_for(Skills.STAR_RAIN, first)
	_nc.sample(T0, 6.0, {}, T0)
	_nc.let_go(_p, Skills.STAR_RAIN, 0, 7)
	_nc.sample(T0, 6.0, {}, T0)
	var one: ChoiceCasts.Cast = _nc.arena.casts.list[0]
	check(one.spots.size() == 1 and one.guess, "one star, over the one he knows he hit")
	_host.casts.note(_there.get_instance_id(), other)
	_nc.handled(7, T0 + 6, -1)
	_told(_host_lands(Skills.STAR_RAIN, T0 + 6, "stars: "))
	_nc.sample(T0 + 6, 6.0, {}, T0 + 6)
	check(_nc.arena.casts.list.size() == 1 and _nc.arena.casts.list[0] == one and one.spots.size() == 2 and one.foes.size() == 2 and not one.guess, "two as the host has two, in the same rain")


func _friend(hp: int) -> Player:
	var q: Player = Player.new()
	q.setup(_p.data, "archer", FEET + Vector2(30, 0))
	add_node(q)
	q.local_input = false
	q.vitals.hp = hp
	_nc.bodies[2] = q.get_instance_id()
	return q
