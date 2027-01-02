class_name SwingArc
extends Node2D
## View only (docs/design/combat-motion.md §5): the white band a blow of a class's own weapon leaves in the air, for a tall figure (TallFigure), whose pictures
## have none: the small bodies' have it drawn in. From the tick the blow lands on, for STEPS steps, where the rules strike: a cut goes aslant from over his
## right shoulder down before him to his left, a blow to the side level round him from his left to his right, a thrust leaves the two edges of a lance along its
## blade, a pickaxe comes from over his head down before him; each to where his picture has it stop (TIPS). Its outer edge comes to where the tool's end belongs
## (§8), whatever the tool in his hand is drawn like. Behind him where he strikes away from the picture's eye. Its two tones
## are whole dots: a card has nothing half clear (card.gdshader).
## It goes by the way his picture looks, one of eight, and by the tick that is shown of him, so a hold and a friend's blow need nothing of their own.

## PROVISIONAL (by eye, over the pictures): how many ticks a step stays, and of each step where on its way the band begins and ends (0 .. 1) and how thick it is.
## The whole of it at once: in some ways his picture has the tool on the far side already as it lands.
const STEP_TICKS: int = 3
const STEPS: Array[Vector3] = [Vector3(0.0, 1.0, 1.0), Vector3(0.4, 1.0, 0.7), Vector3(0.74, 1.0, 0.4)]
## By weapon: how far from his feet its end comes (px, §8), how thick the band is at the most (dots).
const REACH: Dictionary[StringName, float] = {&"sword": 20.0, &"sickle": 16.0, &"pickaxe": 16.0, Skills.CRUSHING_BLOW: 22.0, Skills.HEAVY_STRIKE: 18.0}
const THICK: Dictionary[StringName, float] = {&"sword": 20.0, &"sickle": 17.0, &"pickaxe": 14.0, Skills.CRUSHING_BLOW: 26.0, Skills.HEAVY_STRIKE: 20.0}
## What falls straight to the eye or from it is no thicker than this: its way is the shortest in the picture there, and as thick as elsewhere it was a wedge.
const THICK_ON: float = 14.0
## What his picture shows of a weapon's blow: SIDE and THRUST by the movement's own name (Config.WEAPON_STROKES), and what goes by the weapon's: a pickaxe FALLs,
## any other CUTs.
const CUT: StringName = &"cut"
const SIDE: StringName = &"side"
const THRUST: StringName = &"thrust"
const FALL: StringName = &"fall"
## Measured on the pictures of 2027-01-02 (every cut ends at his own left, ●), by weapon and blow, and by the way he looks in the picture (Aim.Sector): where the
## tool's end is as the blow lands (its dot farthest from his CHEST), dots to the right of his feet and up. For other pictures measure them again, and the bands end
## there.
const TIPS: Dictionary[StringName, Dictionary] = {
	&"sword": {
		CUT: [Vector2(60, -1), Vector2(56, 2), Vector2(44, -9), Vector2(52, 3), Vector2(-56, -2), Vector2(-56, 4), Vector2(-47, 4), Vector2(-52, -8)],
		SIDE: [Vector2(-58, 0), Vector2(-62, 7), Vector2(-68, 46), Vector2(-64, 86), Vector2(-42, 108), Vector2(72, 68), Vector2(72, 42), Vector2(57, 6)],
		THRUST: [Vector2(82, 48), Vector2(68, 4), Vector2(-2, -24), Vector2(-66, 6), Vector2(-78, 53), Vector2(-66, 84), Vector2(14, 96), Vector2(60, 102)],
	},
	&"sickle": {
		CUT: [Vector2(36, 6), Vector2(30, 7), Vector2(31, 8), Vector2(26, 3), Vector2(-45, 12), Vector2(-41, 2), Vector2(-48, 3), Vector2(-39, 2)],
		SIDE: [Vector2(-61, 46), Vector2(-58, 39), Vector2(-60, 61), Vector2(-50, 66), Vector2(-48, 68), Vector2(69, 55), Vector2(61, 48), Vector2(49, 32)],
	},
	&"pickaxe": {
		FALL: [Vector2(56, 8), Vector2(50, 2), Vector2(-2, -18), Vector2(-40, -1), Vector2(-54, 11), Vector2(-46, 15), Vector2(-2, 72), Vector2(50, 15)],
	},
}
## Of a thrust, by the same: where its blade points (degrees over the picture's right).
const POINTS: Array[float] = [-2.0, -29.0, -93.0, -147.0, 173.0, 145.0, 90.0, 42.0]
## PROVISIONAL (by eye, over those pictures). Of a cut and of a level blow: how high over his feet the middle of its round is (dots), and from where to about where
## on it they go, before they come to their tip: a cut (● 2027-01-01: from over the right down to the left, his own and not the picture's) so many degrees up from where he strikes, on a
## round that stands SLANT degrees over level; a level blow so many to his right of there. From its edge a cut is seen no thinner than FLAT of itself.
const CHEST: float = 46.0
const SLANT: float = 60.0
const CUTS: Vector2 = Vector2(105.0, -40.0)
const LEVELS: Vector2 = Vector2(-75.0, 90.0)
const FLAT: float = 0.6
## Of a thrust: its steps (with the others' the last of them looked like an arrow's head); and, in dots, how far behind its tip its two edges begin and how far
## before it they meet, how far from the blade they are, nearer as they go, and how thick.
const LUNGE: Array[Vector3] = [Vector3(0.0, 1.0, 1.0), Vector3(0.22, 1.0, 0.65), Vector3(0.45, 1.0, 0.35)]
const LANCE: Vector2 = Vector2(62.0, 7.0)
const LANCE_WIDE: float = 9.0
const LANCE_THICK: float = 5.0
## Of a pickaxe: the height of the shoulder it turns about, how far up from there its end comes and from where to where it turns (degrees over level). On the
## diagonals his pictures hold it so much farther out. Where he looks at the eye or from it, how far to his right it is as it starts and as it lands (straight
## down before his face it was a spear), and from where on it is seen to come down; aslant from the eye his pictures bring it down farther out to that side.
## To the eye it stays out there at first and comes in late (BENDS: 1 is a straight way, and that was a wedge).
const SHOULDER: float = 46.0
const UP: float = 44.0
const FALLS: Vector2 = Vector2(92.0, -44.0)
const ASLANT: float = 1.17
const ASIDE: Dictionary[int, Vector2] = {Aim.Sector.SOUTH: Vector2(26.0, -4.0), Aim.Sector.NORTH: Vector2(4.0, -10.0),
	Aim.Sector.NORTH_WEST: Vector2(0.0, -20.0), Aim.Sector.NORTH_EAST: Vector2(0.0, 22.0)}
const BENDS: float = 2.0
const FOLDS: float = 0.34
## The first of them where the band is new, the second where it goes; silver's are brighter, and the third metal goes in its own colour.
const TONES: Array[Color] = [Color8(0xee, 0xf0, 0xee), Color8(0xb4, 0xbb, 0xc2)]
const SILVER: Array[Color] = [Color8(0xff, 0xff, 0xff), Color8(0xcc, 0xd8, 0xe4)]
const THIRD: Array[Color] = [Color8(0xff, 0xff, 0xff), Feel.THIRD_METAL]
const SILVER_TIER: int = 2
const THIRD_TIER: int = 3
## With an element on the weapon, how much of its colour (Feel.SPARK_ELEMENT) is in the half that goes, by Element.ALL. The newer half stays as it is. PROVISIONAL
## (by eye and by measure, over the day's grass, the night's, stone and a foe's warning): of fire no more, or it nears that scarlet and the crushing blow's gold; of ice no less, or
## it is the pale tail it has without.
const TINTS: Array[float] = [0.5, 0.85, 0.5]
## The crushing blow's, its strip's own (SkillVfx, crush): it is a sword's cut that reaches farther, and the strip went level round him the other way.
## And how much of its newer half, from its edge in, is the brightest of them.
const GOLD: Array[Color] = [Color8(0xfc, 0xd8, 0x76), Color8(0xde, 0xa0, 0x3e), Color8(0xff, 0xfa, 0xe2)]
const EDGE: float = 0.35
const PARTS: int = 24
## The skills that leave a band of their own the way the weapon goes whose blow they are done with (● R134), in place of their strip's blade, which goes level
## round him. What else a miner does with a pickaxe's blow leaves the heavy strike's. A sweep's strip goes as his picture does, and stays.
const LENT: Dictionary[StringName, StringName] = {Skills.CRUSHING_BLOW: &"sword", Skills.HEAVY_STRIKE: &"pickaxe"}

## What is shown (tests read it): the weapon (&"": nothing), which of its blows, the way, the step.
var weapon: StringName = &""
var blow: StringName = &""
var side: int = 0
var step: int = -1
var _tier: int = 0
var _element: StringName = &""


func _init() -> void:
	name = &"SwingArc"
	light_mask = Config.LIGHT_LAYER_ACTORS
	visible = false


## `p`, whose blow it is, is shown as he is now (Player._sync_view).
func follow(p: Player) -> void:
	show_of(p.character, swung(p), Gear.tier(Element.plain(p.heard_item())), Element.of(p.heard_item()))


## Figure `c` is shown as it is now, in a blow of `with` (left_by; &"": of nothing) of tier `tier`, with `element` on it (&"": none).
func show_of(c: Character, with: StringName, tier: int = 0, element: StringName = &"") -> void:
	var age: int = c.tick - c.land
	var now: int = age / STEP_TICKS if not with.is_empty() and age >= 0 else STEPS.size()
	if now >= STEPS.size():
		if visible:
			visible = false
			weapon = &""
			blow = &""
			step = -1
		return
	var does: StringName = blow_of(c, with)
	var way: int = c.side if c.side >= 0 else WayShown.OF_FACING[c.direction]
	if visible and with == weapon and does == blow and way == side and now == step and tier == _tier and element == _element:
		return
	weapon = with
	blow = does
	side = way
	step = now
	_tier = tier
	_element = element
	show_behind_parent = way > Aim.Sector.WEST
	visible = true
	queue_redraw()


## The weapon that `p` swings, whoever he is (● of 2027-01-01: how one strikes is his weapon's, not his class's), by his pictures of that or, if he
## has none of any blow, as he leans into it. With another tool's in its place there is none (&""), as for nothing swung, for what shows itself and for a small body.
## For a skill that is done as a weapon's blow, what it leaves (LENT): which a friend does is not told, but his class has one such.
static func swung(p: Player) -> StringName:
	if p.action_anim != p.character.action:
		return &""
	return left_by(p.character, Gear.base(Element.plain(p.heard_item())), p.class_id() if not p.action_skill.is_empty() or p.shown_casts else "")


## What figure `c` leaves in the blow it shows: of weapon `item`, or of a skill of class `casts` ("": it is no skill).
static func left_by(c: Character, item: StringName, casts: String = "") -> StringName:
	if c.tall == null or c.action < 0 or c.land < 0:
		return &""
	if not casts.is_empty():
		var his: StringName = Skills.kit_skill(casts, Skills.Slot.WEAPON)
		return his if LENT.has(his) and Skills.anim(his) == c.action and blow_of(c, his) in [CUT, FALL] else &""
	return item if TIPS.has(item) and TIPS[item].has(blow_of(c, item)) else &""


## Which blow of `with` the pictures of `c`, a tall one, show; of what stands in for it, that movement's name.
static func blow_of(c: Character, with: StringName) -> StringName:
	var seen: StringName = c.tall.seen_move()
	var of: StringName = LENT.get(with, with)
	return (FALL if of == &"pickaxe" else CUT) if seen in [of, TallSheet.IDLE] else seen


func _draw() -> void:
	if weapon.is_empty():
		return
	var tones: Array[Color] = tones_of(weapon, _tier, _element)
	for hue: int in tones.size():
		var at: PackedVector2Array = band(weapon, blow, side, step, hue % 2)
		if at.is_empty():
			continue
		if hue > 1:
			for i: int in range(0, at.size(), 2):
				at[i + 1] = at[i].lerp(at[i + 1], EDGE)
		var all: PackedInt32Array = []
		for i: int in range(0, at.size() - 2, 2):
			all.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
		var hues: PackedColorArray = []
		hues.resize(at.size())
		hues.fill(tones[hue])
		for i: int in at.size():
			at[i] *= TallSheet.DOT
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), all, at, hues)


## The tones of what `with` of tier `tier` leaves, with `element` on it (&"": none; of the third metal it goes as off silver). A skill's (LENT) are its own,
## whatever the weapon.
static func tones_of(with: StringName, tier: int, element: StringName) -> Array[Color]:
	if with == Skills.CRUSHING_BLOW:
		return GOLD
	if LENT.has(with):
		return SILVER
	var tones: Array[Color] = SILVER if tier >= SILVER_TIER else TONES
	var of: int = Element.ALL.find(element)
	if of < 0:
		return THIRD if tier >= THIRD_TIER else tones
	return [tones[0], tones[1].lerp(Feel.SPARK_ELEMENT[of], TINTS[of])]


## The part of the band in tone `tone` (0: its newer half) at step `n`: its outer and its inner edge by turns, in dots from his feet as the picture has them.
static func band(with: StringName, does: StringName, way: int, n: int, tone: int) -> PackedVector2Array:
	var s: Vector3 = LUNGE[n] if does == THRUST else STEPS[n]
	if does == FALL and way == Aim.Sector.NORTH:
		s.x = maxf(s.x, FOLDS)  # till there it is seen to rise, the way it comes down
	var turn: float = lerpf(s.x, s.y, 0.5) if n + 1 < STEPS.size() else s.y  # the last of it is all going
	var from: float = turn if tone == 0 else s.x
	var to: float = s.y if tone == 0 else turn
	var thick: float = s.z * (minf(THICK[with], THICK_ON) if does == FALL and way in [Aim.Sector.SOUTH, Aim.Sector.NORTH] else THICK[with])
	var out: PackedVector2Array = []
	if from >= to:
		return out
	for i: int in PARTS + 1:
		var t: float = lerpf(from, to, float(i) / PARTS)
		var k: float = (t - s.x) / (s.y - s.x)
		if does == THRUST:
			out.append_array(_edge(with, way, t, s.z, sin(PI * k), 1.0))
		else:
			out.append_array(_across(with, does, way, t, thick * sin(PI * pow(k, 1.7))))  # from nothing at its tail, soon to nothing again at its head
	if does == THRUST:  # and back along the other edge
		for i: int in PARTS + 1:
			var t: float = lerpf(to, from, float(i) / PARTS)
			out.append_array(_edge(with, way, t, s.z, sin(PI * (t - s.x) / (s.y - s.x)), -1.0))
	return out


## Where `t` of the way the outer and the inner edge are, `thick` dots from each other.
static func _across(with: StringName, does: StringName, way: int, t: float, thick: float) -> PackedVector2Array:
	var reach: float = REACH[with] / TallSheet.DOT
	if does == FALL:
		var end: Vector2 = _falling(way, reach, t)
		var goes: Vector2 = (_falling(way, reach, t + 0.01) - end).normalized()
		return [end, end + goes.orthogonal() * thick * (1.0 if way in [Aim.Sector.SOUTH_WEST, Aim.Sector.WEST, Aim.Sector.NORTH_WEST] else -1.0)]
	var end: Vector3 = end_of(with, does, way)
	var on: Vector3 = _going(does, way, end, t)
	var at: Vector2 = _about(on * reach)
	if does == SIDE:
		return [at, _about(on * (reach - thick))]
	var inward: Vector2 = (_about(_going(does, way, end, t + 0.01) * reach) - at).normalized().orthogonal()
	var flat: float = absf(round_at(CUT, way, 0.0).cross(round_at(CUT, way, 90.0)).dot(Vector3(0.0, sqrt(1.0 - MapCam.MA.sine * MapCam.MA.sine), MapCam.MA.sine)))
	return [at, at + inward * signf(inward.dot(Vector2(0.0, -CHEST) - at)) * thick * maxf(flat, FLAT)]


## A way from the chest of one that strikes `way` (length 1: the picture's right, its near side, up): on the round of a cut, or of a level blow, so many degrees
## from where he strikes, up or to his right.
static func round_at(does: StringName, way: int, degrees: float) -> Vector3:
	var ahead: Vector2 = Vector2.from_angle(way * PI / 4.0) * cos(deg_to_rad(degrees))
	var leans: float = deg_to_rad(SLANT) if does == CUT else 0.0
	var right: Vector2 = Vector2.from_angle(way * PI / 4.0 + PI / 2.0) * sin(deg_to_rad(degrees)) * cos(leans)
	return Vector3(ahead.x + right.x, ahead.y + right.y, sin(deg_to_rad(degrees)) * sin(leans))


## The same where such a blow is that ends at `end`, at `t` of its way: on that round, and the nearer its end the more of what is between the two is made up.
static func _going(does: StringName, way: int, end: Vector3, t: float) -> Vector3:
	var goes: Vector2 = CUTS if does == CUT else LEVELS
	return Quaternion.IDENTITY.slerp(Quaternion(round_at(does, way, goes.y), end), clampf(t * t, 0.0, 1.0)) * round_at(does, way, lerpf(goes.x, goes.y, t))


## The same of where a cut or a level blow ends: there its picture has its tip. Two places about him are seen there, one nearer than the other: the one more where
## such a blow goes.
static func end_of(with: StringName, does: StringName, way: int) -> Vector3:
	var s: float = MapCam.MA.sine
	var tip: Vector2 = (tip_of(with, does, way) - Vector2(0.0, CHEST)) * TallSheet.DOT / REACH[with]
	var a: float = 1.0 + s * s
	var left: float = s * s * tip.y * tip.y - a * (tip.length_squared() - 1.0)
	var out: Array[Vector3] = []
	for side: float in [1.0, -1.0] as Array[float]:
		var near: float = (-s * tip.y + side * sqrt(maxf(left, 0.0))) / a
		out.append(Vector3(tip.x, near, tip.y + near * s).normalized())
	var meant: Vector3 = round_at(does, way, CUTS.y if does == CUT else LEVELS.y)
	return out[0] if out[0].dot(meant) > out[1].dot(meant) else out[1]


## The same as _across() of an edge of the lance a thrust leaves (`hand`: 1 or -1), of which so much is left and which is there so thick (0 .. 1).
static func _edge(with: StringName, way: int, t: float, left: float, thick: float, hand: float) -> PackedVector2Array:
	var points: Vector2 = Vector2.from_angle(-deg_to_rad(POINTS[way]))
	var at: Vector2 = tip_of(with, THRUST, way) * Vector2(1.0, -1.0) + points * lerpf(-LANCE.x, LANCE.y, t)
	var aside: Vector2 = points.orthogonal() * hand
	var wide: float = LANCE_WIDE * lerpf(0.5, 1.0, left) * sqrt(1.0 - t * t)
	return [at + aside * wide, at + aside * maxf(wide - LANCE_THICK * left * thick, 0.0)]


static func tip_of(with: StringName, does: StringName, way: int) -> Vector2:
	var all: Array = TIPS[LENT.get(with, with)][does]
	return all[way]


static func _falling(way: int, reach: float, t: float) -> Vector2:
	var over: float = deg_to_rad(lerpf(FALLS.x, FALLS.y, t))
	var aside: Vector2 = ASIDE.get(way, Vector2.ZERO)
	return _seen(Vector2(reach * (ASLANT if way % 2 == 1 else 1.0) * cos(over), lerpf(aside.x, aside.y, pow(t, BENDS) if way == Aim.Sector.SOUTH else t)).rotated(way * PI / 4.0), SHOULDER + UP * sin(over))


## A place so far from his chest (round_at's).
static func _about(at: Vector3) -> Vector2:
	return _seen(Vector2(at.x, at.y), CHEST + at.z)


## A place `on` the ground (dots from his feet, as the picture's right and its near side have it), `high` over it.
static func _seen(on: Vector2, high: float) -> Vector2:
	return Vector2(on.x, on.y * MapCam.MA.sine - high)
