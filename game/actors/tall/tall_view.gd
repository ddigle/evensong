class_name TallView
extends Node2D
## View only (● R124): somebody as the turned look shows him, out of a TallSheet, in his small body's place: a player (TallFigure), a foe (TallFoe), one of the
## village or the merchant (TallFolk). The middle between his feet lies on the node's own place, mirrored too, and his soles on the node's row. The figures' board
## sets every node down on a whole px of the game's (Cards3D), four dots: so whatever moves him by less moves his pictures.
## Who has one and when is Cards3D's to see to; everybody without a sheet keeps his small body.

const DOT: float = TallSheet.DOT
## PROVISIONAL (by eye), of what his sheet has no picture of: how far he leans into his own blow and is thrown back by another's (dots), by how large steps he
## falls over (radians), and half as thick as he lies (dots).
const LEANS: float = 6.0
const THROWN: float = 8.0
const FALL_STEP: float = PI / 12.0
const LIES: float = 16.0

var sheet: TallSheet
var gait: TallGait = TallGait.new()
var parts: Dictionary[StringName, Sprite2D] = {}
var _row: int = 0  # as he was last drawn: the sheet's row, whether mirrored, how far over he lies (0 .. 1), how high over the ground (px)
var _mirrored: bool = false
var _side: int = Aim.Sector.SOUTH
var _lies: float = 0.0
var _high: float = 0.0


func _init() -> void:
	name = &"Tall"
	light_mask = Config.LIGHT_LAYER_ACTORS


## The sheet that would show `n` now; null: none, or he is no figure.
static func sheet_of(n: Node2D) -> TallSheet:
	if n is Player:
		return TallSheet.of((n as Player).character.class_id)
	if n is Heretic:
		return TallFoe.sheet_for(n as Heretic)
	if n is VillagerView:
		return TallSheet.named("folk_%s" % (n as VillagerView).id, true)
	return TallSheet.named("merchant", true) if n is MerchantView else null


## The one he has; null: he is in his small body.
static func of(n: Node2D) -> TallView:
	if n is Player:
		return (n as Player).character.tall
	if n is Heretic:
		return (n as Heretic).tall
	if n is VillagerView:
		return (n as VillagerView).tall
	return (n as MerchantView).tall if n is MerchantView else null


static func give(n: Node2D, on: bool) -> void:
	if n is Player:
		(n as Player).character.be_tall(on)
	elif n is Heretic:
		(n as Heretic).be_tall(on)
	elif n is VillagerView:
		(n as VillagerView).be_tall(on)
	elif n is MerchantView:
		(n as MerchantView).be_tall(on)


## His pictures from now on are `now`'s.
func take(now: TallSheet) -> void:
	sheet = now
	for s: Sprite2D in parts.values():
		remove_child(s)
		s.queue_free()
	parts.clear()
	for l: StringName in sheet.layers:
		var s: Sprite2D = Sprite2D.new()
		s.name = String(l).replace(":", "_")
		s.centered = false
		s.region_enabled = true
		s.texture = sheet.texture
		s.light_mask = Config.LIGHT_LAYER_ACTORS
		if TallSheet.shines(l):
			s.material = FixtureView.unshaded_material()
		add_child(s)
		parts[l] = s


## He is seen in frame `frame` of `m`, looking to `side` (Aim.Sector), with `holds` in his hand (TallActs.held), `to` (dots, in the picture) from his place, of
## which the part over his place is `up` (below 0: under it, as a root's). `falls` (radians, 0 to a quarter): so far over he is; a picture that does not show it is turned.
func put(m: TallSheet.Move, frame: int, side: int, holds: StringName, to: Vector2, falls: float = 0.0, up: float = 0.0) -> void:
	_row = sheet.row_in(m, side)
	_mirrored = sheet.mirrors(m, side)
	_side = side
	_high = up * DOT
	_lies = sin(falls)
	var i: int = _row * m.frames + frame
	var kind: StringName = m.shows(holds)
	var bodied: StringName = m.body(holds)
	for l: StringName in parts:
		var s: Sprite2D = parts[l]
		s.visible = m.src.has(l) and m.src[l][i] != Rect2() and (l == bodied if l in [TallSheet.BODY, TallSheet.ARMED] else TallSheet.kind_of(l) in [&"", kind])
		if s.visible:
			s.region_rect = m.src[l][i]
			s.position = m.at[l][i] - sheet.foot.floor()
	scale = Vector2(-DOT if _mirrored else DOT, DOT)
	rotation = 0.0
	to += Vector2(2.0 * fposmod(sheet.foot.x, 1.0) if _mirrored else 0.0, -up)  # mirrored, the middle column would lie on the other side of the node
	if falls != 0.0 and m == sheet.moves[TallSheet.IDLE]:  # on his back about his feet, and his middle comes to lie where they were
		var turn: float = falls * (-1.0 if TallSheet.looks_left(side) else 1.0)
		rotation = -turn
		to += Vector2(sin(turn) * sheet.top * 0.4, -_lies * LIES)
	to = (transform.affine_inverse().basis_xform(to) * DOT).round()
	for s: Sprite2D in parts.values():
		s.position += to


## How far over he is, `t` (0 .. 1) of the time he falls in.
static func falling(t: float) -> float:
	return snappedf(minf(t, 1.0) * minf(t, 1.0) * PI / 2.0, FALL_STEP)


## How far (dots) he is from his place where his sheet has no picture of it: thrown back from where he looks, `t` (0 .. 1) of the time ago; and into his blow.
static func thrown(side: int, t: float) -> Vector2:
	return -(Vector2.from_angle(side * PI / 4.0) * THROWN * maxf(1.0 - t, 0.0)).round()


static func leaning(side: int) -> Vector2:
	return (Vector2.from_angle(side * PI / 4.0) * LEANS).round()


## Whether he looks to the picture's left.
func left() -> bool:
	return TallSheet.looks_left(_side)


## The picture of his body, the one that is seen.
func body() -> Sprite2D:
	return parts[TallSheet.ARMED] if parts.has(TallSheet.ARMED) and parts[TallSheet.ARMED].visible else parts[TallSheet.BODY]


## Where he touches the ground, as FootShade3D.under has it: by the feet he stands on, whatever step he shows, or the shade would go in and out with each.
func feet() -> Vector3:
	if sheet.feet.is_empty():
		return FootShade3D.UNKNOWN
	var f: Vector3 = sheet.feet[_row if _row < sheet.feet.size() else 0] * DOT
	return Vector3(-f.x if _mirrored else f.x, f.y, _high).lerp(Vector3(0.0, sheet.top * 0.7 * DOT, 0.0), _lies)
