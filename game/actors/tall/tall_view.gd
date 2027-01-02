class_name TallView
extends Node2D
## View only (● R124): somebody as the turned look shows him, out of a TallSheet, in his small body's place: a player (TallFigure), a foe (TallFoe), a boss (TallBoss), one
## of the village or the merchant (TallFolk). The middle between his feet lies on the node's own place, mirrored too, and his soles on the node's row. The figures' board
## sets every node down on a whole px of the game's (Cards3D), four dots: so whatever moves him by less moves his pictures.
## Who has one and when is Cards3D's to see to; everybody without a sheet keeps his small body.

const DOT: float = TallSheet.DOT
## PROVISIONAL (by eye), of what his sheet has no picture of: how far he leans into his own blow and is thrown back by another's (dots), by how large steps he
## falls over (radians), and half as thick as he lies (dots).
const LEANS: float = 6.0
const THROWN: float = 8.0
const FALL_STEP: float = PI / 12.0
const LIES: float = 16.0
## PROVISIONAL (by eye): the middle of the dark under who lies there, in parts of what is drawn of him from its top left, and how much of its breadth and height that has.
const LAIN_MIDDLE: Vector2 = Vector2(0.5, 0.7)
const LAIN: float = 1.0
## PROVISIONAL (by eye): how thick he is who lies there (dots), and in so many pieces lain() tells of him.
const THICK: float = 12.0
const PIECES: int = 8

var sheet: TallSheet
var gait: TallGait = TallGait.new()
var parts: Dictionary[StringName, Sprite2D] = {}
var _row: int = 0  # as he was last drawn: the sheet's row, whether mirrored, how far over he lies (0 .. 1), how high over the ground (px)
var _mirrored: bool = false
var _side: int = Aim.Sector.SOUTH
var _lies: float = 0.0
var _high: float = 0.0
var _aside: float = 0.0  # how far to the right of its node its feet are (px), where that stands elsewhere (Heretic.root_down)
var _off: Vector2 = Vector2.ZERO  # how far his pictures are from where they are in the cell, its foot on his own place (dots)
## Nothing of him shines: his coal is out.
var _dark: bool = false
var _body: Sprite2D  # body()
var _on: Array[StringName] = []  # the layers there are of what he does and holds
var _put: Array = []  # what put() was last asked for: mostly the same again
var _seen: PackedVector2Array = []  # seen(), till he is seen otherwise


func _init() -> void:
	name = &"Tall"
	light_mask = Config.LIGHT_LAYER_ACTORS


## The sheet that would show `n` now; null: none, or he is no figure.
static func sheet_of(n: Node2D) -> TallSheet:
	if n is Player:
		return TallSheet.of((n as Player).character.class_id)
	if n is Heretic:
		return TallFoe.sheet_for(n as Heretic)
	if n is BossView:
		return TallBoss.sheet_for((n as BossView).who())
	if n is VillagerView:
		return TallFolk.sheet_for((n as VillagerView).face, (n as VillagerView).id)
	return TallFolk.sheet_for((n as MerchantView).face, &"merchant") if n is MerchantView else null


## The one he has; null: he is in his small body.
static func of(n: Node2D) -> TallView:
	if n is Player:
		return (n as Player).character.tall
	if n is Heretic:
		return (n as Heretic).tall
	if n is BossView:
		return (n as BossView).tall
	if n is VillagerView:
		return (n as VillagerView).tall
	return (n as MerchantView).tall if n is MerchantView else null


static func give(n: Node2D, on: bool) -> void:
	if n is Player:
		(n as Player).character.be_tall(on)
	elif n is Heretic:
		(n as Heretic).be_tall(on)
	elif n is BossView:
		(n as BossView).be_tall(on)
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
	_put.clear()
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
	_body = parts[TallSheet.BODY]


## He is seen in frame `frame` of `m`, looking to `side` (Aim.Sector), with `holds` in his hand (TallActs.held), `to` (dots, in the picture) from his place, of
## which the part over his place is `up` (below 0: under it, as a root's). `falls` (radians, 0 to a quarter): so far over he is; a picture that does not show it is turned.
## `under`: so many dots of him are still in the ground.
func put(m: TallSheet.Move, frame: int, side: int, holds: StringName, to: Vector2, falls: float = 0.0, up: float = 0.0, under: int = 0) -> void:
	var now: Array = [m, holds, _dark, frame, side, to, falls, up, under]
	if now == _put:
		return
	if _put.is_empty() or now.slice(0, 3) != _put.slice(0, 3):
		_choose(m, holds)
	_put = now
	_seen.clear()
	_row = sheet.row_in(m, side)
	_mirrored = sheet.mirrors(m, side)
	_side = side
	_high = up * DOT
	_lies = sin(falls)
	var i: int = _row * m.frames + frame
	scale = Vector2(-DOT if _mirrored else DOT, DOT)
	rotation = 0.0
	to += Vector2(2.0 * fposmod(sheet.foot.x, 1.0) if _mirrored else 0.0, -up)  # mirrored, the middle column would lie on the other side of the node
	if falls != 0.0 and m == sheet.moves[TallSheet.IDLE]:  # on his back about his feet, and his middle comes to lie where they were
		var turn: float = falls * (-1.0 if TallSheet.looks_left(side) else 1.0)
		rotation = -turn
		to += Vector2(sin(turn) * sheet.top * 0.4, -_lies * LIES)
	_off = (transform.affine_inverse().basis_xform(to) * DOT).round()
	for l: StringName in _on:
		var s: Sprite2D = parts[l]
		var src: Rect2 = m.src[l][i]
		s.visible = src.has_area()
		if s.visible:
			s.region_rect = src
			s.position = m.at[l][i] - sheet.foot.floor() + _off + Vector2(0.0, under)
			if under > 0:  # the ground is before it
				s.region_rect.size.y = minf(src.size.y, _off.y - s.position.y)
				s.visible = s.region_rect.size.y > 0.0


## Where what he lets go in `m` is seen to leave him as he looks now (px from his feet, in the picture); INF: his sheet does not tell.
func leaves(m: TallSheet.Move) -> Vector2:
	var row: int = sheet.row_in(m, _side)
	return m.muzzle[row] * DOT * Vector2(-1.0 if sheet.mirrors(m, _side) else 1.0, 1.0) if row < m.muzzle.size() else Vector2.INF


## Of what there is to draw of him, that which is seen in `m` with `holds` in his hand; the rest is hidden.
func _choose(m: TallSheet.Move, holds: StringName) -> void:
	var kind: StringName = m.shows(holds)
	var bodied: StringName = m.body(holds)
	_body = parts[bodied]
	_on.clear()
	for l: StringName in parts:
		parts[l].visible = false
		if m.src.has(l) and not TallSheet.is_worn(l) and (l == bodied if TallSheet.is_body(l) else TallSheet.kind_of(l) in [&"", kind]) and not (_dark and TallSheet.shines(l)):
			_on.append(l)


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


## Whether he is seen from the side.
func aside() -> bool:
	return _side == Aim.Sector.EAST or _side == Aim.Sector.WEST


## Whether he is seen from behind.
func away() -> bool:
	return _side == Aim.Sector.NORTH or _side == Aim.Sector.NORTH_EAST or _side == Aim.Sector.NORTH_WEST


## Whether what is seen is another way's picture turned round.
func mirrored() -> bool:
	return _mirrored


## The middle of what shines of him in the frame that is seen (px from his feet, in the picture, wherever `put` has shifted him to); INF: nothing does.
func shining() -> Vector2:
	for l: StringName in _on:
		if TallSheet.shines(l) and parts[l].visible:
			return transform * (parts[l].position - _off + parts[l].region_rect.size / 2.0)
	return Vector2.INF


## Whether anything of him shines in what he does now.
func glows() -> bool:
	return _on.any(TallSheet.shines)


## The picture of his body, the one that is seen.
func body() -> Sprite2D:
	return _body


## Where in the picture his body is (px from his place), a point for each SIEVE x SIEVE of its dots; empty: his sheet is still looked at.
func seen() -> PackedVector2Array:
	if _seen.is_empty() and sheet.solid != null and _body.visible:
		_seen = transform * Transform2D(0.0, _body.position) * _dots(Rect2i(_body.region_rect))
	return _seen


## Those of his dots that are a body's in `src` of his sheet, from its top left.
func _dots(src: Rect2i) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for y: int in range(posmod(-src.position.y, TallSheet.SIEVE), src.size.y, TallSheet.SIEVE):
		for x: int in range(posmod(-src.position.x, TallSheet.SIEVE), src.size.x, TallSheet.SIEVE):
			var dot: Vector2 = Vector2(x + 0.5, y + 0.5)
			if sheet.solid.get_bitv(Vector2i(sheet.in_solid * (Vector2(src.position) + dot))):
				out.append(dot)
	return out


## The ground he will lie on once he is down, looking as he does now (px of the map, from his place): the far and the near edge of PIECES of him, from one end to the
## other. Empty: there is no picture of it, or his sheet is still looked at.
func lain() -> PackedVector2Array:
	var out: PackedVector2Array = []
	if sheet.solid == null or not sheet.moves.has(TallActs.DEATH):
		return out
	var m: TallSheet.Move = sheet.moves[TallActs.DEATH]
	var i: int = sheet.row_in(m, _side) * m.frames + m.frames - 1
	var l: StringName = m.body(TallSheet.NONE)
	var src: Rect2 = m.src[l][i]
	var from: Vector2 = m.at[l][i] - sheet.foot
	var far: PackedFloat32Array = []
	far.resize(PIECES)
	far.fill(INF)
	var near: PackedFloat32Array = []
	near.resize(PIECES)
	for d: Vector2 in _dots(Rect2i(src)):
		var k: int = mini(int(d.x * PIECES / src.size.x), PIECES - 1)
		near[k] = maxf(near[k], d.y) if far[k] != INF else d.y
		far[k] = minf(far[k], d.y)
	for k: int in PIECES:
		if far[k] == INF:
			continue
		var x: float = (from.x + (k + 0.5) * src.size.x / PIECES) * (-1.0 if sheet.mirrors(m, _side) else 1.0)
		for y: float in [minf(far[k] + THICK, near[k]), near[k]] as Array[float]:
			out.append(MapCam.now.on_map(Vector2(x, (from.y + y) / MapCam.now.sine)) * DOT)
	return out


## How much (0 .. 1) of the body of `other` his own hides who stands before him, `by` (px, in the picture) from his place.
func hides(other: TallView, by: Vector2) -> float:
	var all: PackedVector2Array = other.seen()
	if all.is_empty() or sheet.solid == null or not _body.visible:
		return 0.0
	var src: Rect2 = sheet.in_solid * _body.region_rect
	var first: Vector2i = Vector2i((src.position - Vector2(0.01, 0.01)).ceil())  # of his own dots, not of the picture beside it
	var last: Vector2i = Vector2i(src.end - Vector2(0.99, 0.99))
	var n: int = 0
	for p: Vector2 in sheet.in_solid * Transform2D(0.0, _body.region_rect.position) \
			* (Transform2D(0.0, by) * transform * Transform2D(0.0, _body.position)).affine_inverse() * all:
		if src.has_point(p) and sheet.solid.get_bitv(Vector2i(p).clamp(first, last)):
			n += 1
	return float(n) / all.size()


## Where he touches the ground, as FootShade3D.under has it: by the feet he stands on, whatever step he shows, or the shade would go in and out with each.
func feet() -> Vector3:
	if sheet.feet.is_empty():
		return FootShade3D.UNKNOWN
	var idle: TallSheet.Move = sheet.moves[TallSheet.IDLE]  # whatever rows the one he shows has
	var f: Vector3 = sheet.feet[sheet.row_in(idle, _side)] * DOT
	var stands: Vector3 = Vector3((-f.x if sheet.mirrors(idle, _side) else f.x) + _aside, f.y, _high)
	if _lies == 0.0:
		return stands
	var him: Rect2 = transform * Rect2(_body.position, _body.region_rect.size)
	var middle: Vector2 = him.position + him.size * LAIN_MIDDLE
	return stands.lerp(Vector3(middle.x, him.size.x * LAIN, -middle.y / MapCam.now.sine), _lies)


## How far over he lies (0 .. 1).
func lies() -> float:
	return _lies


## How deep the ground is that he lies on, as feet() has its breadth (px of the ground); 0: he stands.
func deep() -> float:
	return (transform * Rect2(_body.position, _body.region_rect.size)).size.y * LAIN / MapCam.now.sine * _lies if _lies > 0.0 else 0.0
