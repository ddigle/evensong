class_name TallFigure
extends Node2D
## View only (● R124): a Character as the turned look shows it (Character.be_tall), out of its class's TallSheet. It draws what the Character says (what it does,
## Character.side: which of the eight ways it looks in the picture); how it goes it is told (went). The middle between its feet lies on the node's own place,
## mirrored too, and its soles on the node's row. The figures' board sets every node down on a whole px of the game's (Cards3D), four dots: so whatever moves it by
## less moves its pictures.
## Of what its sheet has no picture of (TallActs) it is seen to do as much as a standing one can: it leans into its blow; struck, it is thrown back, and down, it
## falls over and lies there.
## In its hand it has what he holds (Character.wields), as far as its sheet has pictures of it.
## PROVISIONAL: it does not take the colours of his hair and clothes (BodyColors), and what of him stays behind in
## a dash is still the small body's (ThiefScenes).

const DOT: float = TallSheet.DOT
## PROVISIONAL (by eye): how far it leans into its own blow and is thrown back by another's (dots), the ticks it falls over in, by how large steps (radians), and
## half as thick as it lies (dots).
const LEANS: float = 6.0
const THROWN: float = 8.0
const FALL_TICKS: float = 30.0
const FALL_STEP: float = PI / 12.0
const LIES: float = 16.0
## PROVISIONAL (by eye): how much wider the dark under it is while it is on its knee (TallActs.DOWN), with that and the foot behind on the ground too.
const KNEELS_WIDE: float = 1.3
## PROVISIONAL (by eye): how long its lantern, that flared up as a light left it, takes to burn as before (ticks), and which frame that is if its sheet does not say.
const FLARE_TICKS: float = 12.0
const FLARE_FRAME: int = 3
## IMPL: more ticks than anything it does takes.
const LONG_AGO: float = 1e6

var who: Character
var sheet: TallSheet
var gait: TallGait = TallGait.new()
var parts: Dictionary[StringName, Sprite2D] = {}
var _clock: float = 0.0
var _does: int = -1  # Character.action, and for how long it has been seen to (ticks): who was never seen up lies there
var _since: float = LONG_AGO
var _up: float = LONG_AGO  # for how long it has been getting up from its knee (ticks)
var _leaps: float = -1.0  # for how long it has been in a dash (ticks); less than 0: it is in none
var _was: Vector2 = Vector2.INF
var _row: int = 0  # as it was last drawn: the sheet's row, whether mirrored, how far over it lies (0 .. 1)
var _mirrored: bool = false
var _lies: float = 0.0
var _kneels: float = 0.0  # how far down on its knee (0 .. 1)
var _shows: TallSheet.Move = null  # the movement it was last drawn in, which of its pictures, and how far from where they are in the cell (dots)
var _cell: int = 0
var _off: Vector2 = Vector2.ZERO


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
		s.name = String(l).replace(":", "_")
		s.centered = false
		s.region_enabled = true
		s.texture = sheet.texture
		s.light_mask = Config.LIGHT_LAYER_ACTORS
		if TallSheet.shines(l):
			s.material = FixtureView.unshaded_material()
		add_child(s)
		parts[l] = s
	show_now()


func _process(delta: float) -> void:
	if who.animate:
		_clock += delta * Config.NET_TICK_RATE
		_since += delta * Config.NET_TICK_RATE
		_up += delta * Config.NET_TICK_RATE
		show_now()


## It is at `to` (px on the map) after `sec`, looking `ahead` there; `leaps`: in a dash.
func went(to: Vector2, sec: float, ahead: Vector2, leaps: bool) -> void:
	if _was != Vector2.INF:
		gait.went(to - _was, sec, ahead, leaps)
	_was = to
	_leaps = maxf(_leaps, 0.0) + sec * Config.NET_TICK_RATE if leaps else -1.0


## Which of its sheet's movements it is in.
func seen_move() -> StringName:
	if who.action >= 0:
		return TallActs.of(sheet, who.action, who.action == Config.DRINK_ANIM and who.drinks)
	if _rises():
		return TallActs.DOWN
	return TallActs.DASH if _leaps >= 0.0 and sheet.moves.has(TallActs.DASH) else sheet.shows(gait.move)


## Whether it is still getting up: he is on his feet, but has not gone or done anything since.
func _rises() -> bool:
	var m: TallSheet.Move = sheet.moves.get(TallActs.DOWN)
	return m != null and m.enter > 0 and _up < m.enter_ticks and who.action < 0 and _leaps < 0.0 and gait.move == TallSheet.IDLE


func _frame(m: TallSheet.Move) -> int:
	if m == sheet.moves.get(TallActs.DOWN):
		return TallActs.down(m, _since) if who.action >= 0 else TallActs.up(m, _up)
	if m == sheet.moves.get(TallActs.DASH):
		return TallActs.frame(m, _leaps, Config.DASH_TICKS)
	if who.action < 0 or m == sheet.moves[TallSheet.IDLE]:
		return gait.frame(m, _clock)
	if who.action == RigData.Anim.DEATH:  # by its own time: of his wait to get up 20 s may go at once
		return TallActs.frame(m, _since, FALL_TICKS)
	if who.action == RigData.Anim.HURT:
		return TallActs.frame(m, who.tick, Config.HURT_TICKS)
	return TallActs.frame(m, who.tick, _lasts(), who.land, _row)


## The ticks what it does takes.
func _lasts() -> int:
	return RigData.frame_count(who.action) * Config.ACTION_FRAME_TICKS


## Where what it lets go is seen to leave it (px from its feet, in the picture); INF: its sheet does not tell.
func muzzle() -> Vector2:
	var m: TallSheet.Move = sheet.moves[seen_move()]
	return m.muzzle[_row] * DOT * Vector2(-1.0 if _mirrored else 1.0, 1.0) if _row < m.muzzle.size() else Vector2.INF


func show_now() -> void:
	if who.action != _does:
		var knee: TallSheet.Move = sheet.moves.get(TallActs.DOWN)
		_up = maxf(knee.enter_ticks - _since, 0.0) if knee != null and _does == RigData.Anim.DEATH else LONG_AGO  # helped up at once: from as far as he had come
		_does = who.action
		_since = 0.0
	if not _rises():  # and once he has gone he does not begin again
		_up = LONG_AGO
	var m: TallSheet.Move = sheet.moves[seen_move()]
	var own: int = WayShown.OF_FACING[who.direction]
	var side: int = who.side if who.side >= 0 and m.rows > 3 else own
	_row = sheet.row_of(side)
	_mirrored = sheet.mirrors(side)
	var i: int = _row * m.frames + _frame(m)
	_shows = m
	_cell = i
	var kind: StringName = m.shows(who.wields)
	var bodied: StringName = m.body(who.wields)
	for l: StringName in parts:
		var s: Sprite2D = parts[l]
		s.visible = m.src.has(l) and m.src[l][i] != Rect2() and (l == bodied if l in [TallSheet.BODY, TallSheet.ARMED] else TallSheet.kind_of(l) in [&"", kind])
		if s.visible:
			s.region_rect = m.src[l][i]
			s.position = m.at[l][i] - sheet.foot.floor()
	scale = Vector2(-DOT if _mirrored else DOT, DOT)
	rotation = 0.0
	_lies = 0.0
	_kneels = 0.0
	if m == sheet.moves.get(TallActs.DOWN):
		_kneels = 1.0 if m.enter == 0 else minf(_since / m.enter_ticks, 1.0) if who.action >= 0 else 1.0 - minf(_up / m.enter_ticks, 1.0)
	# in dots; mirrored, the middle column would lie on the other side of the node
	var to: Vector2 = Vector2(2.0 * fposmod(sheet.foot.x, 1.0) if _mirrored else 0.0, who.rig.position.y / DOT)
	var ahead: Vector2 = Vector2.from_angle(side * PI / 4.0)
	var stands: bool = m == sheet.moves[TallSheet.IDLE]
	if who.action == RigData.Anim.DEATH and m != sheet.moves.get(TallActs.DOWN):  # on its back about its feet, and its middle comes to lie where they were
		var t: float = minf(_since / FALL_TICKS, 1.0)
		var turn: float = snappedf(t * t * PI / 2.0, FALL_STEP) * (-1.0 if TallSheet.looks_left(side) else 1.0)
		_lies = absf(sin(turn))
		if stands:
			rotation = -turn
			to += Vector2(sin(turn) * sheet.top * 0.4, -_lies * LIES)
	elif who.action == RigData.Anim.HURT and stands:
		to -= (ahead * THROWN * maxf(1.0 - float(who.tick) / Config.HURT_TICKS, 0.0)).round()
	elif who.action >= 0 and stands and who.land > 0 and who.tick >= who.land and who.tick * 2 < who.land + _lasts():
		to += (ahead * LEANS).round()
	to = (transform.affine_inverse().basis_xform(to) * DOT).round()
	for s: Sprite2D in parts.values():
		s.position += to
	_off = to


## Where the middle of what shines in its hand is (px from its feet, in the picture); INF: nothing does.
func lantern() -> Vector2:
	for l: StringName in parts:
		if TallSheet.shines(l) and parts[l].visible:
			return transform.basis_xform(parts[l].position + parts[l].region_rect.size / 2.0)
	return Vector2.INF


## Where the weapon of its class in its hand is (px from its feet, in the picture): the end of it if `by_end`, else the middle of what the smith gave it
## (TallSheet.spot), and of what shines that (lantern). In a step that hides it (a herbalist's sickle) it is where the next one that does not has it. INF: none of
## them shows any of it.
func weapon(by_end: bool) -> Vector2:
	if lantern() != Vector2.INF:
		return lantern()
	var kind: StringName = _shows.shows(who.wields)
	for n: int in _shows.frames:
		var i: int = _row * _shows.frames + (_cell + n) % _shows.frames
		for l: StringName in [StringName("front:%s" % kind), StringName("back:%s" % kind)] as Array[StringName]:
			if _shows.src.has(l) and _shows.src[l][i] != Rect2():
				var src: Rect2 = _shows.src[l][i]
				var to: Vector2 = sheet.spot(src, _shows.at[l][i], by_end)
				if to != Vector2.INF:
					return transform.basis_xform(_shows.at[l][i] - sheet.foot.floor() + _off + to)
	return Vector2.INF


## How far up its lantern flares (0 .. 1) as a light leaves it: it rises through the frame before, is brightest on that tick, and goes back in FLARE_TICKS.
func flares() -> float:
	if who.action != RigData.Anim.MAGIC or who.drinks or who.land <= 0 or lantern() == Vector2.INF:
		return 0.0
	if who.tick >= who.land:
		return maxf(1.0 - (who.tick - who.land) / FLARE_TICKS, 0.0)
	var m: TallSheet.Move = sheet.moves[seen_move()]
	var rises: float = float(who.land) / maxi(m.lands[_row] if _row < m.lands.size() else FLARE_FRAME, 1)
	return maxf(1.0 - (who.land - who.tick) / rises, 0.0)


## The picture of its body, the one that is seen.
func body() -> Sprite2D:
	return parts[TallSheet.ARMED] if parts.has(TallSheet.ARMED) and parts[TallSheet.ARMED].visible else parts[TallSheet.BODY]


## Where it touches the ground, as FootShade3D.under has it: by the feet it stands on, whatever step it shows, or the shade would go in and out with each.
func feet() -> Vector3:
	if sheet.feet.is_empty():
		return FootShade3D.UNKNOWN
	var f: Vector3 = sheet.feet[_row if _row < sheet.feet.size() else 0] * DOT
	return Vector3(-f.x if _mirrored else f.x, f.y * lerpf(1.0, KNEELS_WIDE, _kneels), maxf(-who.rig.position.y, 0.0)).lerp(Vector3(0.0, sheet.top * 0.7 * DOT, 0.0), _lies)


## How many px higher than over the tallest of the small bodies' hats what is worn over its head goes (EffectMarks), on the figure's own card.
func over() -> int:
	return ceili(sheet.top * DOT) - EffectMarks.HATS_PX
