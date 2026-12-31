class_name SwingArc
extends Node2D
## View only (docs/design/combat-motion.md §5): the white band a blow of a class's own weapon leaves in the air, for a tall figure (TallFigure), whose pictures
## have none: the small bodies' have it drawn in. From the tick the blow lands on, for STEPS steps, round him where the rules strike: a sword and a sickle go
## from over the hand's side aslant to the other, a pickaxe from over his head down before him, each to where his picture has it stop. Its outer edge comes to where the tool's end belongs (§8), whatever the tool
## in his hand is drawn like. Behind him where he strikes away from the picture's eye. Its two tones are whole dots: a card has nothing half clear (card.gdshader).
## It goes by the way his picture looks, one of eight, and by the tick that is shown of him, so a hold and a friend's blow need nothing of their own.

## PROVISIONAL (by eye, over the pictures): how many ticks a step stays, and of each step where on its way the band begins and ends (0 .. 1) and how thick it is.
## The whole of it at once: in some ways his picture has the tool on the far side already as it lands.
const STEP_TICKS: int = 3
const STEPS: Array[Vector3] = [Vector3(0.0, 1.0, 1.0), Vector3(0.4, 1.0, 0.7), Vector3(0.74, 1.0, 0.4)]
## The ways his picture looks (Aim.Sector) in which he strikes with his left; in the others with his right. By which side of him
## his pictures bring it from: of some of them the hand they have it in says the other.
const LEFT: Dictionary[StringName, Array] = {&"sword": [Aim.Sector.NORTH_EAST], &"pickaxe": [], &"sickle": [Aim.Sector.EAST, Aim.Sector.SOUTH, Aim.Sector.SOUTH_WEST,
	Aim.Sector.NORTH, Aim.Sector.NORTH_EAST]}
## By weapon: how far from his feet its end comes (px, §8), how thick the band is at the most (dots).
const REACH: Dictionary[StringName, float] = {&"sword": 20.0, &"sickle": 16.0, &"pickaxe": 16.0}
const THICK: Dictionary[StringName, float] = {&"sword": 20.0, &"sickle": 17.0, &"pickaxe": 14.0}
## PROVISIONAL (by eye, over the pictures of 2027-01-01: the tool's end as the blow lands and in the picture before it). A sword's and a sickle's, by the way his
## picture looks: how high over the ground he holds it (dots) and how far its way leans (0: level, 90: straight down, under 0: up; where it would be seen on its
## edge, a thread, more or less than his picture has it), and for all of them from where to where it goes (degrees from where he strikes, toward the hand's side).
## The pickaxe's: the height of the shoulder it turns about, how far up from there its end comes and from where to where it turns (degrees over level). On the
## diagonals his pictures hold it so much farther out. Where he looks at the eye or from it, how far to his right it is as it starts and as it lands (straight
## down before his face it was a spear), and from where on it is seen to come down; aslant from the eye his pictures bring it down farther out to that side.
const HIGH: Dictionary[StringName, Array] = {&"sword": [54.0, 54.0, 54.0, 54.0, 54.0, 54.0, 54.0, 54.0],
	&"sickle": [38.0, 58.0, 60.0, 38.0, 38.0, 48.0, 60.0, 57.0]}
const LEAN: Dictionary[StringName, Array] = {&"sword": [70.0, 72.0, 32.0, 40.0, 40.0, 28.0, 12.0, -12.0],
	&"sickle": [35.0, 72.0, 28.0, 8.0, 25.0, 5.0, -30.0, -14.0]}
const SWEEP: Vector2 = Vector2(100.0, -40.0)
const SHOULDER: float = 46.0
const UP: float = 44.0
const FALLS: Vector2 = Vector2(92.0, -44.0)
const ASLANT: float = 1.17
const ASIDE: Dictionary[int, Vector2] = {Aim.Sector.SOUTH: Vector2(26.0, -4.0), Aim.Sector.NORTH: Vector2(4.0, -10.0),
	Aim.Sector.NORTH_WEST: Vector2(0.0, -20.0), Aim.Sector.NORTH_EAST: Vector2(0.0, 22.0)}
const FOLDS: float = 0.34
## The first of them where the band is new, the second where it goes; silver's are brighter.
const TONES: Array[Color] = [Color8(0xee, 0xf0, 0xee), Color8(0xb4, 0xbb, 0xc2)]
const SILVER: Array[Color] = [Color8(0xff, 0xff, 0xff), Color8(0xcc, 0xd8, 0xe4)]
const SILVER_TIER: int = 2
const PARTS: int = 24
## The skills whose own picture is the blade on its way (SkillVfx.BLADES).
const OWN: Array[StringName] = [&"crushing_blow", &"heavy_strike", &"sweep"]

## What is shown (tests read it): the weapon (&"": nothing), the way, the step.
var weapon: StringName = &""
var side: int = 0
var step: int = -1
var _left: bool = false
var _bright: bool = false


func _init() -> void:
	name = &"SwingArc"
	light_mask = Config.LIGHT_LAYER_ACTORS
	visible = false


## `p`, whose blow it is, is shown as he is now (Player._sync_view).
func follow(p: Player) -> void:
	var with: StringName = swung(p)
	var c: Character = p.character
	var age: int = c.tick - c.land
	var now: int = age / STEP_TICKS if not with.is_empty() and age >= 0 else STEPS.size()
	if now >= STEPS.size():
		if visible:
			visible = false
			weapon = &""
			step = -1
		return
	var way: int = c.side if c.side >= 0 else WayShown.OF_FACING[c.direction]
	var silver: bool = Gear.tier(Element.plain(p.heard_item())) >= SILVER_TIER
	if visible and with == weapon and way == side and now == step and silver == _bright:
		return
	weapon = with
	side = way
	step = now
	_bright = silver
	_left = way in LEFT[with]
	show_behind_parent = way > Aim.Sector.WEST
	visible = true
	queue_redraw()


## The weapon that `p` swings, whoever he is (● of 2027-01-01: how one strikes is his weapon's, not his class's), by his pictures of that or, if he
## has none of any blow, as he leans into it. With another tool's in its place there is none (&""), as for nothing swung, for what shows itself and for a small body.
static func swung(p: Player) -> StringName:
	var c: Character = p.character
	if c.tall == null or c.action < 0 or c.land < 0 or p.action_anim != c.action or p.shown_casts or p.action_skill in OWN:
		return &""
	var item: StringName = Gear.base(Element.plain(p.heard_item()))
	return item if REACH.has(item) and c.tall.seen_move() in [item, TallSheet.IDLE] else &""


## Whether a blow of `p` toward `aim` (Combat.aim_code) goes from his right hand, as his tall figure is drawn (a small one says nothing: false).
static func from_right(p: Player, aim: int) -> bool:
	var with: StringName = Combat.class_weapon(p.class_id()) if p != null and p.character.tall != null else &""
	return LEFT.has(with) and not MapCam.now.side(Aim.sector(Combat.aim_vector(aim))) in LEFT[with]


func _draw() -> void:
	if weapon.is_empty():
		return
	var tones: Array[Color] = SILVER if _bright else TONES
	for tone: int in tones.size():
		var at: PackedVector2Array = band(weapon, side, _left, step, tone)
		if at.is_empty():
			continue
		var all: PackedInt32Array = []
		for i: int in range(0, at.size() - 2, 2):
			all.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
		var hues: PackedColorArray = []
		hues.resize(at.size())
		hues.fill(tones[tone])
		for i: int in at.size():
			at[i] *= TallSheet.DOT
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), all, at, hues)


## The part of the band in tone `tone` (0: its newer half) at step `n`: its outer and its inner edge by turns, in dots from his feet as the picture has them.
static func band(with: StringName, way: int, left: bool, n: int, tone: int) -> PackedVector2Array:
	var s: Vector3 = STEPS[n]
	if with == &"pickaxe" and way == Aim.Sector.NORTH:
		s.x = maxf(s.x, FOLDS)  # till there it is seen to rise, the way it comes down
	var turn: float = lerpf(s.x, s.y, 0.5) if n + 1 < STEPS.size() else s.y  # the last of it is all going
	var from: float = turn if tone == 0 else s.x
	var to: float = s.y if tone == 0 else turn
	var out: PackedVector2Array = []
	if from >= to:
		return out
	for i: int in PARTS + 1:
		var t: float = lerpf(from, to, float(i) / PARTS)
		var k: float = (t - s.x) / (s.y - s.x)
		var thick: float = THICK[with] * s.z * sin(PI * pow(k, 1.7))  # from nothing at its tail, soon to nothing again at its head
		out.append_array(_across(with, way, left, t, thick))
	return out


## Where `t` of the way the outer and the inner edge are, `thick` dots from each other.
static func _across(with: StringName, way: int, left: bool, t: float, thick: float) -> PackedVector2Array:
	var reach: float = REACH[with] / TallSheet.DOT
	if with != &"pickaxe":
		var at: float = deg_to_rad(lerpf(SWEEP.x, SWEEP.y, t))
		var leans: float = LEAN[with][way]
		var high: float = HIGH[with][way]
		var lean: float = deg_to_rad(leans)
		var to: Vector2 = Vector2(cos(at), sin(at) * cos(lean) * (-1.0 if left else 1.0)).rotated(way * PI / 4.0)
		var up: float = sin(at) * sin(lean)
		return [_seen(to * reach, high + up * reach), _seen(to * (reach - thick), high + up * (reach - thick))]
	var end: Vector2 = _falling(way, reach, t)
	var goes: Vector2 = (_falling(way, reach, t + 0.01) - end).normalized()
	return [end, end + goes.orthogonal() * thick * (1.0 if way in [Aim.Sector.SOUTH_WEST, Aim.Sector.WEST, Aim.Sector.NORTH_WEST] else -1.0)]


static func _falling(way: int, reach: float, t: float) -> Vector2:
	var over: float = deg_to_rad(lerpf(FALLS.x, FALLS.y, t))
	var aside: Vector2 = ASIDE.get(way, Vector2.ZERO)
	return _seen(Vector2(reach * (ASLANT if way % 2 == 1 else 1.0) * cos(over), lerpf(aside.x, aside.y, t)).rotated(way * PI / 4.0), SHOULDER + UP * sin(over))


## A place `on` the ground (dots from his feet, as the picture's right and its near side have it), `high` over it.
static func _seen(on: Vector2, high: float) -> Vector2:
	return Vector2(on.x, on.y * MapCam.MA.sine - high)
