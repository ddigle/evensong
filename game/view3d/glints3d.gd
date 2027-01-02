class_name Glints3D
extends Node3D
## View only: the light a hit spark (Feel.Spark) throws on the ground and on whoever stands round it. A few lamps that take turns. And one more for the lantern
## of a guide who casts (cast): in the turned look he hardly moves for it. And one for what is hot at the station whose window is open (heat), with a few for
## what the others of a session have hot at theirs (heated).

## PROVISIONAL (by eye): how many at once, how long (s), how wide (units), how bright at night and by day.
const MOST: int = 4
const SEC: float = 0.22
const REACH: float = 3.4
const NIGHT: float = 5.0
const DAY: float = 1.6
const SEEN: float = 340.0  # px from the player: a fight out of the picture takes no lamp
const WARM: Color = Color(1.0, 0.74, 0.4)  # a white spark's own picture is gold

## PROVISIONAL (by eye): which skill bursts light the ground, how much (by Arena.BurstKind; in their own colour, CombatView.BURST_COLOURS), a
## potion's splash (by Potions.Effect), and how long (s). The heal has its motes' light (Debris3D.mend).
const BURSTS: Dictionary[int, float] = {Arena.BurstKind.TAUNT: 0.6, Arena.BurstKind.OATH: 0.8, Arena.BurstKind.HOLY: 1.1, Arena.BurstKind.SLAM: 0.5,
	Arena.BurstKind.SHIELD_BREAK: 0.5, Arena.BurstKind.POOL_CLEAN: 0.7}
const SPLASHES: Array[Color] = [Color(1.0, 0.6, 0.45), Color(1.0, 0.55, 0.18), Color(0.9, 0.82, 0.28)]
const SPLASH: float = 0.7
const BURST_SEC: float = 0.45
## PROVISIONAL (by eye): a basic blow's burst (Arena.Burst.blow) lights at most this part of what the skill's whose picture it borrows does.
const BLOW_MOST: float = 0.4

## PROVISIONAL: what a lantern that flares adds (TallFigure.flares), by day, at night and below ground, and how far it reaches (units). Measured in the
## picture (2026-12-31): where it is brightest the ground is 1.27, 1.30 and 1.27 times as bright as without it.
const CAST: Vector3 = Vector3(2.0, 0.5, 2.0)
const CAST_REACH: float = 5.0
const CAST_HUE: Color = Color(1.0, 0.85, 0.66)

## PROVISIONAL: what the metal on the anvil or the pot that simmers gives at its brightest, by day and at night, how far (units), and how fast it goes out when
## the window is closed on it (of its most, a second). Measured in the picture (2027-01-02): the ground round it is 1.05 times as bright by day, 1.10 at night.
const HEAT: Vector2 = Vector2(2.4, 1.2)
const HEAT_REACH: float = 2.8
const HEAT_PACE: float = 6.0
## PROVISIONAL: of the others' so many at once; one more is not lit.
const HEAT_OTHERS: int = 3

var lantern: OmniLight3D
var ember: OmniLight3D
var _heat: float = 0.0
var others: Array[Hot] = []
var _embers: Array[OmniLight3D] = []  # those nobody has
var _lamps: Array[OmniLight3D] = []
var _left: PackedFloat32Array = []  # 1 .. 0
var _most: PackedFloat32Array = []
var _sec: PackedFloat32Array = []
var _weak: int = -1  # the glimmer's lamp, till a flash takes it
var _ground: Ground3D
var _hour: Callable


## What another has hot at the station with its foot at `foot` (world px): `metal` goes as his own does in his window (Hammer: its recipe and piece are not known
## here), in `tint` over the pot or over the anvil.
class Hot:
	extends RefCounted
	var lamp: OmniLight3D
	var foot: Vector2
	var pot: bool
	var tint: Color
	var metal: Hammer = Hammer.new(null, null)
	var left: float = 0.0  # of a tick


func setup(ground: Ground3D, hour: Callable) -> void:
	_ground = ground
	_hour = hour
	for i: int in MOST:
		var l: OmniLight3D = OmniLight3D.new()
		l.omni_attenuation = 1.2
		l.shadow_enabled = false
		l.visible = false
		l.add_to_group(View3D.DEEDS)
		add_child(l)
		_lamps.append(l)
		_left.append(0.0)
		_most.append(0.0)
		_sec.append(SEC)
	lantern = OmniLight3D.new()
	lantern.omni_attenuation = 1.2
	lantern.omni_range = CAST_REACH
	lantern.light_color = CAST_HUE
	lantern.shadow_enabled = false
	lantern.visible = false
	lantern.add_to_group(View3D.DEEDS)
	add_child(lantern)
	ember = _ember()
	for i: int in HEAT_OTHERS:
		_embers.append(_ember())


func _ember() -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.omni_attenuation = 1.2
	l.omni_range = HEAT_REACH
	l.shadow_enabled = false
	l.visible = false
	l.add_to_group(View3D.DEEDS)
	add_child(l)
	return l


## A skill's burst of `kind`, `radius` px wide, that begins at `feet` on the map `host` draws. `blow`: a basic blow's.
static func burst(host: CanvasItem, feet: Vector2, kind: int, radius: float, blow: bool = false) -> void:
	if BURSTS.has(kind) and _seen(host):
		var c: Color = CombatView.BURST_COLOURS[kind][0]
		View3D.live.glints.flash(feet, 8.0, c, BURSTS[kind] * share(kind, radius, blow), BURST_SEC)


## How much of its light a burst has: one drawn smaller than its strip has as much less, a skill's too (a small pool cleansed: 16 of 20 px, 0.8).
static func share(kind: int, radius: float, blow: bool) -> float:
	var sheet: StringName = SkillVfx.burst_sheet(kind, radius)
	return minf(SkillVfx.scale_for(sheet, radius) if sheet != &"" else 1.0, BLOW_MOST if blow else 1.0)


## A thrown potion with effect `effect` breaks at `feet`.
static func splash(host: CanvasItem, feet: Vector2, effect: int) -> void:
	if effect >= 0 and effect < SPLASHES.size() and _seen(host):
		View3D.live.glints.flash(feet, 8.0, SPLASHES[effect], SPLASH, BURST_SEC)


static func _seen(host: CanvasItem) -> bool:
	return View3D.live != null and View3D.live.glints != null and Feel.shown(host)


func flash(feet: Vector2, up: float, tint: Color, size: float, sec: float = SEC, most: float = INF) -> void:
	if _far(feet):
		return
	_light(_place(), feet, up, tint, size, sec, most)


static func _far(feet: Vector2) -> bool:
	return View3D.live != null and View3D.live.main.player != null and Ground3D.on_screen(MapCam.now.in_picture(View3D.live.main.player.position - feet)).length() > SEEN


## The same for what is worth less than any of those (a light that broke on a wall): one at a time, only by a lamp nobody has, and a flash takes it first.
func glimmer(feet: Vector2, up: float, tint: Color, size: float, sec: float) -> void:
	var i: int = _weak if _weak >= 0 else _left.find(0.0)
	if i >= 0:
		_light(i, feet, up, tint, size, sec)
		_weak = i


## The lamp the next flash gets: one that is out, else the glimmer's, else the one that is nearest to it.
func _place() -> int:
	var i: int = 0
	for k: int in MOST:
		i = k if _left[k] < _left[i] else i
	if _left[i] > 0.0 and _weak >= 0:
		i = _weak
	if i == _weak:
		_weak = -1
	return i


func _light(i: int, feet: Vector2, up: float, tint: Color, size: float, sec: float, most: float = INF) -> void:
	var l: OmniLight3D = _lamps[i]
	var h: float = _hour.call()
	l.position = _ground.at(feet, maxf(up, 6.0)) + MapCam.now.turned(Vector3(0.0, 0.0, 0.4))  # before the body, or its card would stay dark
	l.light_color = tint * WARM if tint.get_luminance() > 0.95 else tint
	l.omni_range = REACH * lerpf(0.7, 1.0, clampf(size, 0.0, 1.0))
	_most[i] = minf(lerpf(DAY, NIGHT, h) * size, most)
	_left[i] = 1.0
	_sec[i] = sec


## The lantern of whoever of `folk` lets a light go; of more than one, that of who has just done it. A skill lights the ground itself (CastScenes).
func cast(folk: Array[Player], below: bool) -> void:
	var most: float = 0.0
	var by: Player = null
	for p: Player in folk:
		var much: float = p.character.tall.flares() if p.character.tall != null and p.action_skill.is_empty() else 0.0
		if much > most:
			most = much
			by = p
	lantern.visible = by != null
	if by == null:
		return
	var off: Vector2 = by.character.tall.lantern()
	var h: float = _hour.call()
	var full: float = CAST.z if below else lerpf(CAST.x, CAST.y, h)
	lantern.position = _ground.at(Cards3D.between(by), maxf(-off.y, 6.0) / MapCam.now.rise) + MapCam.now.turned(Vector3(off.x * Ground3D.PX, 0.0, 0.5))
	lantern.light_energy = full * most


## docs/design/gear.md "세계의 모루와 솥도": the station of the window `panel` lights up with the row in it: the metal, or the pot in its potion's colour, as
## bright as the row is (Hammer.glow). Struck or stirred in time it fades with it, missed it goes out.
func heat(panel: CraftingPanel, delta: float) -> void:
	var much: float = warmth(panel.hammer) if panel.station != null else 0.0
	_heat = much if much > 0.0 else move_toward(_heat, 0.0, HEAT_PACE * delta)
	ember.visible = _heat > 0.0
	if not ember.visible:
		return
	var h: float = _hour.call()
	ember.light_energy = lerpf(HEAT.x, HEAT.y, h) * _heat
	if much > 0.0:
		var pot: bool = panel.hammer is Brew
		_over(ember, Crafting.foot_of(panel.station), pot, CraftingPanel.pot_ink(panel.hammer) if pot else Feel.SPARK_BURN)


## Puts `lamp` over the anvil or the pot of the station with its foot at `foot`.
func _over(lamp: OmniLight3D, foot: Vector2, pot: bool, tint: Color) -> void:
	var top: Vector2i = FixtureView.ALCHEMY_TOP if pot else FixtureView.anvil_top()
	lamp.light_color = tint
	lamp.position = _ground.at(foot - Vector2(0, top.x), maxf(top.y, 6.0)) + MapCam.now.turned(Vector3(0.0, 0.0, 0.4))


## Another has something hot at the station with its foot at `foot` (BenchWork): the metal, or a pot with a potion of `effect` (Potions.Effect; -1: metal).
## `host`: of the map that is on the screen.
static func heated(host: CanvasItem, foot: Vector2, effect: int) -> void:
	if _seen(host):
		View3D.live.glints.light_up(foot, effect)


## It was struck or stirred in time: it fades, as in his window.
static func cooled(host: CanvasItem, foot: Vector2) -> void:
	if _seen(host):
		for o: Hot in View3D.live.glints.others:
			if o.foot == foot and o.metal.blow == Hammer.Blow.NONE:
				o.metal.blow = Hammer.Blow.HIT


func light_up(foot: Vector2, effect: int) -> void:
	if _far(foot):
		return
	var at: int = others.find_custom(func(o: Hot) -> bool: return o.foot == foot)
	if at < 0 and others.size() >= HEAT_OTHERS:
		return
	var hot: Hot = Hot.new()
	hot.foot = foot
	hot.pot = effect >= 0
	hot.tint = SPLASHES[clampi(effect, 0, SPLASHES.size() - 1)] if hot.pot else Feel.SPARK_BURN
	if at >= 0:
		hot.lamp = others[at].lamp  # one more into the same pot
		others[at] = hot
	else:
		hot.lamp = _embers.pop_back()
		others.append(hot)
	_over(hot.lamp, foot, hot.pot, hot.tint)


## `own`: the foot of the station whose window is open with something hot of his own: that has its light (heat), and two would be too much.
func cool(delta: float, own: Vector2 = Vector2.INF) -> void:
	var h: float = _hour.call()
	for o: Hot in others.duplicate():
		o.left += delta * Config.NET_TICK_RATE
		var on: bool = true
		while o.left >= 1.0 and on:
			o.left -= 1.0
			on = o.metal.step()
		o.lamp.light_energy = lerpf(HEAT.x, HEAT.y, h) * warmth(o.metal)
		o.lamp.visible = o.lamp.light_energy > 0.0 and o.foot != own
		if not on or o.metal.blow == Hammer.Blow.LATE:
			o.lamp.visible = false
			_embers.append(o.lamp)
			others.erase(o)


## How much of its light `h` gives now: 0 with nothing hot, or after a blow that missed.
static func warmth(h: Hammer) -> float:
	if h == null or h.blow == Hammer.Blow.EARLY or h.blow == Hammer.Blow.LATE:
		return 0.0
	return h.glow() * (1.0 - float(h.since) / Config.HAMMER_REST_TICKS)


func follow(delta: float) -> void:
	for i: int in MOST:
		if _left[i] > 0.0:
			_lamps[i].light_energy = _most[i] * _left[i] * _left[i]
			_left[i] = maxf(_left[i] - delta / _sec[i], 0.0)
			_lamps[i].visible = _left[i] > 0.0


func lit() -> int:
	var n: int = 0
	for l: OmniLight3D in _lamps:
		n += int(l.visible)
	return n
