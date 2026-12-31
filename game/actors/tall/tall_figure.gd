class_name TallFigure
extends Node2D
## View only (● R124): a Character as the turned look shows it (Character.be_tall), out of its class's TallSheet. It draws what the Character says (what it does,
## Character.side: which of the eight ways it looks in the picture); how it goes it is told (went). The middle between its feet lies on the node's own place,
## mirrored too, and its soles on the node's row. The figures' board sets every node down on a whole px of the game's (Cards3D), four dots: so whatever moves it by
## less moves its pictures.
## PROVISIONAL: of what it does it has no pictures yet. All of it is done standing; struck, it is thrown back, and down, it falls over and lies there. Nor does it
## take the colours of his hair and clothes (BodyColors), and what of him stays behind in a dash is still the small body's (ThiefScenes).

const DOT: float = TallSheet.DOT
## PROVISIONAL (by eye): how far a blow throws it back (dots), the ticks it falls over in, by how large steps (radians), and half as thick as it lies (dots).
const THROWN: float = 8.0
const FALL_TICKS: float = 30.0
const FALL_STEP: float = PI / 12.0
const LIES: float = 16.0
## IMPL: more ticks than anything it does takes.
const LONG_AGO: float = 1e6

var who: Character
var sheet: TallSheet
var gait: TallGait = TallGait.new()
var parts: Dictionary[StringName, Sprite2D] = {}
var _clock: float = 0.0
var _does: int = -1  # Character.action, and for how long it has been seen to (ticks): who was never seen up lies there
var _since: float = LONG_AGO
var _was: Vector2 = Vector2.INF
var _row: int = 0  # as it was last drawn: the sheet's row, whether mirrored, how far over it lies (0 .. 1)
var _left: bool = false
var _lies: float = 0.0


func _init(p_who: Character) -> void:
	name = &"Tall"
	who = p_who
	_does = who.action
	light_mask = Config.LIGHT_LAYER_ACTORS
	wear()


## Its Character has another class. One that has no figure of its own keeps this one till whoever made it tall sees to that (Cards3D).
func wear() -> void:
	var now: TallSheet = TallSheet.of(who.class_id)
	if now == null or now == sheet:
		return
	sheet = now
	for s: Sprite2D in parts.values():
		remove_child(s)
		s.queue_free()
	parts.clear()
	for l: StringName in sheet.layers:
		var s: Sprite2D = Sprite2D.new()
		s.name = l
		s.centered = false
		s.region_enabled = true
		s.texture = sheet.texture
		s.light_mask = Config.LIGHT_LAYER_ACTORS
		add_child(s)
		parts[l] = s
	show_now()


func _process(delta: float) -> void:
	if who.animate:
		_clock += delta * Config.NET_TICK_RATE
		_since += delta * Config.NET_TICK_RATE
		show_now()


## It is at `to` (px on the map) after `sec`, looking `ahead` there; `leaps`: in a dash.
func went(to: Vector2, sec: float, ahead: Vector2, leaps: bool) -> void:
	if _was != Vector2.INF:
		gait.went(to - _was, sec, ahead, leaps)
	_was = to


## Which of its sheet's movements it is in.
func seen_move() -> StringName:
	return sheet.shows(gait.move if who.action < 0 else TallSheet.IDLE)


func show_now() -> void:
	if who.action != _does:
		_does = who.action
		_since = 0.0
	var m: TallSheet.Move = sheet.moves[seen_move()]
	var own: int = WayShown.OF_FACING[who.direction]
	var side: int = who.side if who.side >= 0 and m.rows > 3 else own
	var left: bool = side > Aim.Sector.SOUTH and side < Aim.Sector.NORTH
	var i: int = TallSheet.ROWS[side] * m.frames + gait.frame(m, _clock)
	for l: StringName in parts:
		var s: Sprite2D = parts[l]
		s.visible = m.src.has(l) and m.src[l][i] != Rect2()
		if s.visible:
			s.region_rect = m.src[l][i]
			s.position = m.at[l][i] - sheet.foot.floor()
	scale = Vector2(-DOT if left else DOT, DOT)
	rotation = 0.0
	_row = TallSheet.ROWS[side]
	_left = left
	_lies = 0.0
	# in dots; mirrored, the middle column would lie on the other side of the node
	var to: Vector2 = Vector2(2.0 * fposmod(sheet.foot.x, 1.0) if left else 0.0, who.rig.position.y / DOT)
	if who.action == RigData.Anim.HURT:
		var back: Vector2 = Vector2.from_angle(side * PI / 4.0) * THROWN * maxf(1.0 - _since / Config.HURT_TICKS, 0.0)
		to -= back.round()
	elif who.action == RigData.Anim.DEATH:  # on its back about its feet, and its middle comes to lie where they were
		var t: float = minf(_since / FALL_TICKS, 1.0)
		var turn: float = snappedf(t * t * PI / 2.0, FALL_STEP) * (-1.0 if left else 1.0)
		rotation = -turn
		_lies = absf(sin(turn))
		to += Vector2(sin(turn) * sheet.top * 0.4, -absf(sin(turn)) * LIES)
	to = (transform.affine_inverse().basis_xform(to) * DOT).round()
	for s: Sprite2D in parts.values():
		s.position += to


## Where it touches the ground, as FootShade3D.under has it: by the feet it stands on, whatever step it shows, or the shade would go in and out with each.
func feet() -> Vector3:
	if sheet.feet.is_empty():
		return FootShade3D.UNKNOWN
	var f: Vector3 = sheet.feet[_row if _row < sheet.feet.size() else 0] * DOT
	return Vector3(-f.x if _left else f.x, f.y, maxf(-who.rig.position.y, 0.0)).lerp(Vector3(0.0, sheet.top * 0.7 * DOT, 0.0), _lies)


## How many px higher than over the tallest of the small bodies' hats what is worn over its head goes (EffectMarks), on the figure's own card.
func over() -> int:
	return ceili(sheet.top * DOT) - EffectMarks.HATS_PX
