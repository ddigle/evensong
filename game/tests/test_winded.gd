extends "res://tests/base_test.gd"
## ○ docs/design/foes.md: a crossbow, a firebomb or a priest that stepped back for a second on end is out of breath and steps back no more for a while
## (Config.HERETIC_BACK_OFF_TICKS, HERETIC_WINDED_TICKS; Arena._winded): only its feet stop. How it shows, alone and to a guest.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const BACK: int = Config.HERETIC_BACK_OFF_TICKS
const REST: int = Config.HERETIC_WINDED_TICKS
const PRESSED: float = 24.0

var _nodes: Array[Node] = []
var _p: Player
var _a: Arena


func run() -> Array[String]:
	check(BACK > 0 and REST > 0, "the rule is on")
	for kind: StringName in HereticSim.BACK_OFF:
		for elite: bool in [false, true]:
			_check_rhythm(kind, elite)
		_check_acts_on(kind)
		_check_gets_it_back(kind)
		_check_not_when(kind)
		_check_seen(kind)
	_check_others()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## One of `kind` in the open that has just struck (`cooldown` ticks to its next), a player beside it.
func _set_up(kind: StringName, elite: bool = false, cooldown: int = 100000) -> HereticSim:
	var d: WorldData = C.open_world(Vector2i(90, 20))
	_a = K.kind_arena(d)
	var h: HereticSim = _a.spawn_heretic(C.feet(Vector2i(10, 10)), kind, elite)
	h.trick = false
	h.cooldown = cooldown
	_p = Player.new()
	_p.setup(d, "paladin", h.pos - Vector2(PRESSED, 0))
	_nodes.append(_p)
	_a.step([_p] as Array[Player])  # it sees him
	h.backed = 0
	h.winded = 0
	return h


## One tick, the player `off` px behind it. Whether it stepped back.
func _press(h: HereticSim, off: float = PRESSED) -> bool:
	_p.teleport(h.pos - Vector2(off, 0))
	_p.vitals.hp = Config.PLAYER_HP_MAX
	var was: float = h.pos.x
	_a.step([_p] as Array[Player])
	return h.pos.x > was


func _steps(h: HereticSim, most: int, back: bool) -> int:
	for i: int in most:
		if _press(h) != back:
			return i
	return most


func _check_rhythm(kind: StringName, elite: bool) -> void:
	var h: HereticSim = _set_up(kind, elite)
	var name: String = "%s%s" % ["elite " if elite else "", kind]
	check_eq(_steps(h, 1000, true), BACK, "%s: so long it steps back" % name)
	check(h.winded > 0 and not h.walking and h.state == HereticSim.State.CHASE, "%s: then it is out of breath and stands" % name)
	check_eq(_steps(h, 1000, false) + 1, REST, "%s: for so long (the first of them ended the steps)" % name)
	check_eq(_steps(h, 1000, true) + 1, BACK, "%s: and again" % name)
	check_eq(K.stat(_a, "winded"), 2, "%s: counted" % name)
	h = _set_up(kind, elite)
	_a.winded_ticks = 0
	check_eq([_steps(h, 3 * BACK, true), K.stat(_a, "winded")], [3 * BACK, 0], "%s: with the rule off it steps back for good" % name)


## Only its feet: ready to strike, it does from where it stands (the priest casts on one of its own), and its breath comes back meanwhile. Nor does a blow
## that meets it then set it running again.
func _check_acts_on(kind: StringName) -> void:
	var h: HereticSim = _set_up(kind)
	if kind == HereticSim.PRIEST:
		var other: HereticSim = _a.spawn_heretic(h.pos + Vector2(70, 40))
		other.hp = 1
		_a.stun_heretic(other, 100000)
	_steps(h, 1000, true)
	h.cooldown = 1
	_press(h)
	check(h.state == HereticSim.State.ATTACK and h.winded > 0, "%s: out of breath it strikes all the same" % kind)
	for i: int in REST:
		_press(h)
	check(h.state == HereticSim.State.ATTACK and h.winded == 0, "%s: the breath is back before the blow is over" % kind)
	h = _set_up(kind)
	_steps(h, 1000, true)
	h.shield = 0
	_a.hit_heretic(h, 1, _p.get_instance_id())
	check(h.alive() and h.winded > 0, "%s: struck, it is still out of breath" % kind)
	var stood: int = 0
	while not _press(h) and stood < 200:
		stood += 1
	check(stood >= REST - 2, "%s: and stays put as long (%d)" % [kind, stood])


## Every tick that it does not step back gives one back: after a rest half as long as the run it runs on for as much.
func _check_gets_it_back(kind: StringName) -> void:
	var h: HereticSim = _set_up(kind)
	var far: float = h.num("keep_px" if kind == HereticSim.PRIEST else "keep_min_px") + 8.0
	for i: int in 40:
		_press(h)
	for i: int in 20:
		check(not _press(h, far), "%s: let be it stands" % kind)
	check_eq(_steps(h, 1000, true), BACK - 20, "%s: so long it steps back now" % kind)
	h = _set_up(kind)
	for i: int in 40:
		_press(h)
	_a.on_emptied()
	check_eq([h.backed, h.winded], [0, 0], "%s: nobody there: all of it" % kind)


## A wall behind it costs no breath, nor does the paladin's taunt, which holds it anyway.
func _check_not_when(kind: StringName) -> void:
	var h: HereticSim = _set_up(kind)
	for y: int in range(0, 20):
		C.wall(_a.data, Vector2i(12, y))
	for i: int in 300:
		_press(h)
	var short: int = K.stat(_a, "winded")
	check(short == 0 and h.pos.x < 12 * Config.TILE, "%s: cornered it is not out of breath (%d)" % [kind, short])
	h = _set_up(kind)
	h.taunt_by = _p.get_instance_id()
	h.taunt_ticks = 100000
	check_eq(_steps(h, 2 * BACK, false), 2 * BACK, "%s: taunted it does not step back" % kind)
	check_eq(h.backed, 0, "%s: nor tire" % kind)


## Those that go for him never are.
func _check_others() -> void:
	for kind: StringName in HereticSim.KINDS:
		if kind in HereticSim.BACK_OFF:
			continue
		var h: HereticSim = _set_up(kind)
		for i: int in 200:
			_press(h, 10.0)
		check(h.backed == 0 and h.winded == 0 and K.stat(_a, "winded") == 0, "%s: never out of breath" % kind)


## It pants: the last two pictures of the hurt by turns, without the stun's stars or a blow's flash; walking or striking it shows that. A guest sees the same.
func _check_seen(kind: StringName) -> void:
	var h: HereticSim = _set_up(kind)
	check_eq(HereticArt.pose(h)[0], "walk" if h.walking else "idle", "%s: with its breath" % kind)
	_steps(h, 1000, true)
	var seen: Dictionary[int, int] = {}
	for i: int in REST:
		if h.winded == 0:
			break
		var p: Array = HereticArt.pose(h)
		check_eq(p[0], "hurt", "%s: out of breath" % kind)
		var column: int = p[1]
		seen[column] = seen.get(column, 0) + 1
		_press(h)
	var columns: Array[int] = seen.keys()
	columns.sort()
	check(columns == [4, 5] and seen[4] >= REST / 3 and seen[5] >= REST / 3 and h.flash_ticks == 0 and not h.stunned(), "%s: bent over and half up by turns (%s)" % [kind, seen])
	h.winded = 10
	h.walking = true
	check_eq(HereticArt.pose(h)[0], "walk", "%s: walking it walks" % kind)
	h.walking = false
	var e: NetProtocol.EnemyState = NetProtocol.enemy_of(h, 500)
	check(e.winded and not e.laden, "%s: a guest is told" % kind)
	var track: NetCombat.FoeTrack = NetCombat.FoeTrack.new()
	for i: int in 2:  # out of breath, then with it again
		h.winded = 10 * (1 - i)
		var s: NetCombat.FoeSnap = NetCombat.FoeSnap.new()
		s.tick = 500 + 3 * i
		s.e = NetProtocol.enemy_of(h, s.tick)
		track.add(s)
		var drawn: HereticSim = NetCombat.sample_foe(track, s.tick, s.tick, null, true)
		check_eq(HereticArt.pose(drawn)[0], "idle" if i == 1 else "hurt", "%s: and draws it (%d)" % [kind, i])
