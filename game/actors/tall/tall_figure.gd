class_name TallFigure
extends TallView
## View only (● R124): a Character as the turned look shows it (Character.be_tall), out of its class's TallSheet. It draws what the Character says (what it does,
## Character.side: which of the eight ways it looks in the picture); how it goes it is told (went).
## Of what its sheet has no picture of (TallActs) it is seen to do as much as a standing one can: it leans into its blow; struck, it is thrown back, and down, it
## falls over and lies there. Struck from a side it goes the other way, whatever its sheet has.
## In its hand it has what he holds (Character.wields), as far as its sheet has pictures of it.
## ● R128: his hair and clothes have their class's colours; there are none to choose (BodyColors is the small body's).
## PROVISIONAL: what of him stays behind in a dash is still the small body's (ThiefScenes).

## PROVISIONAL (by eye): the ticks it falls over in where its sheet has no picture of that.
const FALL_TICKS: float = 30.0
## PROVISIONAL (by eye): a blow from a side sends it as far as a basic one does a foe (px, of which it goes what Fall.rocked says).
const REELS: float = 10.0
## PROVISIONAL (by eye): how much wider the dark under it is while it is on its knee (TallActs.DOWN), with that and the foot behind on the ground too.
const KNEELS_WIDE: float = 1.3
## PROVISIONAL (by eye): how long its lantern, that flared up as a light left it, takes to burn as before (ticks), and which frame that is if its sheet does not say.
const FLARE_TICKS: float = 12.0
const FLARE_FRAME: int = 3
## The light of its call (calls): ShotArt's "call", so many pictures; over its head by so much (px) if it has no blade to hold up.
const CALL_FRAMES: int = 8
const CALL_OVER: float = 6.0
## PROVISIONAL (by eye), of its whole height: how far before its middle as it looks aside, and how high over its feet, it holds what it eats (before its
## chest: its arms hang, and farther out it would be in the air), and has it at its mouth.
const HOLDS: Vector2 = Vector2(0.09, 0.5)
const BITES: Vector2 = Vector2(0.18, 0.68)
## PROVISIONAL (by eye): how long each of the frames is seen that bring it back from a blow to how it stands (ticks; TallSheet.Move.back): as long as in the blow.
const BACK_TICKS: int = Config.ACTION_FRAME_TICKS
## IMPL: more ticks than anything it does takes.
const LONG_AGO: float = 1e6

var who: Character
var _clock: float = 0.0
var _does: int = -1  # Character.action, and for how long it has been seen to (ticks): who was never seen up lies there
var _since: float = LONG_AGO
var _up: float = LONG_AGO  # for how long it has been getting up from its knee (ticks)
var _struck: StringName = &""  # the blow it has come down with and is not back from
var _leaps: float = -1.0  # for how long it has been in a dash (ticks); less than 0: it is in none
var _was: Vector2 = Vector2.INF
var _kneels: float = 0.0  # how far down on its knee (0 .. 1)
var _in: StringName = TallSheet.IDLE  # the movement it was last drawn in, and which of its frames
var _shows: TallSheet.Move = null
var _shown: int = 0
var cry: Sprite2D = Sprite2D.new()  # calls(), and where that is (px from its feet, in the picture)
var _cry_at: Vector2 = Vector2.ZERO


func _init(p_who: Character) -> void:
	super()
	who = p_who
	_does = who.action
	cry.name = &"Call"
	cry.texture = ShotArt.sheet("call")
	cry.hframes = CALL_FRAMES
	cry.light_mask = Config.LIGHT_LAYER_ACTORS
	cry.material = FixtureView.unshaded_material()
	cry.visible = false
	cry.z_index = 1  # over all it is drawn of, whatever is added later
	add_child(cry)
	wear()


## Its Character has another class. One that has no figure of its own keeps this one till whoever made it tall sees to that (Cards3D).
func wear() -> void:
	var now: TallSheet = TallSheet.of(who.class_id)
	if now == null or now == sheet:
		return
	take(now)
	_struck = &""
	_shows = null  # in the middle of a blow (ClassPeek): it does not come back from one the new sheet may not have
	show_now()


func _process(delta: float) -> void:
	if who.animate:
		_clock += delta * Config.NET_TICK_RATE
		_since += delta * Config.NET_TICK_RATE
		_up += delta * Config.NET_TICK_RATE
		show_now()


## It is at `to` (px on the map) after `sec`, looking `ahead` there; `leaps`: in a dash; `strolls`: known to walk.
func went(to: Vector2, sec: float, ahead: Vector2, leaps: bool, strolls: bool = false) -> void:
	gait.strolls = strolls
	if _was != Vector2.INF:
		gait.went(to - _was, sec, ahead, leaps)
	_was = to
	_leaps = maxf(_leaps, 0.0) + sec * Config.NET_TICK_RATE if leaps else -1.0


## Which of its sheet's movements it is in.
func seen_move() -> StringName:
	if who.action >= 0:
		var drinks: bool = who.action == Config.DRINK_ANIM and who.drinks
		return TallSheet.IDLE if drinks and who.eats else TallActs.of(sheet, who.action, drinks, who.stroke)  # a bottle is drawn in the one, and no bread in any
	if _rises():
		return TallActs.DOWN
	if _comes_back():
		return _struck
	return TallActs.DASH if _leaps >= 0.0 and sheet.moves.has(TallActs.DASH) else sheet.shows(gait.move)


## Whether it is still getting up: he is on his feet, but has not gone or done anything since.
func _rises() -> bool:
	var m: TallSheet.Move = sheet.moves.get(TallActs.DOWN)
	return m != null and m.enter > 0 and _up < m.enter_ticks and who.action < 0 and _leaps < 0.0 and gait.move == TallSheet.IDLE


## Whether it is on its way back from a blow to how it stands: that is over, and he has not gone or done anything since. So blows that follow each other each begin where the
## one before ended, on every machine alike: whether one more comes is not known there, of a friend, till it does.
func _comes_back() -> bool:
	return not _struck.is_empty() and who.action < 0 and _since < sheet.moves[_struck].back * BACK_TICKS and _leaps < 0.0 and gait.move == TallSheet.IDLE


func _frame(m: TallSheet.Move) -> int:
	if _comes_back():
		return m.frames - m.back + clampi(floori(_since / BACK_TICKS), 0, m.back - 1)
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
	return leaves(sheet.moves[seen_move()])


## It calls its foes (a taunt), `t` (0 .. 1) of the time that is seen for; below 0: no more. A star opens at the end of the blade it holds up, and stays where it
## opened as the blade comes down.
func calls(t: float) -> void:
	if t >= 0.0 and not cry.visible:
		_cry_at = weapon(true)
		if _cry_at == Vector2.INF and not sheet.reads:  # while it does, some frames, nobody knows where his blade ends
			_cry_at = Vector2(0.0, -sheet.top * DOT - CALL_OVER)
	cry.visible = t >= 0.0 and _cry_at != Vector2.INF
	if cry.visible:
		cry.frame = clampi(int(t * CALL_FRAMES), 0, CALL_FRAMES - 1)
		_place_cry()


func _place_cry() -> void:
	cry.position = (transform.affine_inverse().basis_xform(_cry_at)).round()


func show_now() -> void:
	if who.action != _does:
		var knee: TallSheet.Move = sheet.moves.get(TallActs.DOWN)
		_up = maxf(knee.enter_ticks - _since, 0.0) if knee != null and _does == RigData.Anim.DEATH else LONG_AGO  # helped up at once: from as far as he had come
		_struck = _in if _does >= 0 and _shows != null and _shows.back > 0 and _row < _shows.lands.size() and _shown >= _shows.lands[_row] else &""
		_does = who.action
		_since = 0.0
	if not _rises():  # and once he has gone he does not begin again
		_up = LONG_AGO
	if not _comes_back():
		_struck = &""
	_in = seen_move()
	var m: TallSheet.Move = sheet.moves[_in]
	var own: int = WayShown.OF_FACING[who.direction]
	var side: int = who.side if who.side >= 0 and m.rows != 3 else own
	_row = sheet.row_in(m, side)  # _frame's
	_kneels = 0.0
	if m == sheet.moves.get(TallActs.DOWN):
		_kneels = 1.0 if m.enter == 0 else minf(_since / m.enter_ticks, 1.0) if who.action >= 0 else 1.0 - minf(_up / m.enter_ticks, 1.0)
	var stands: bool = m == sheet.moves[TallSheet.IDLE]
	var to: Vector2 = Vector2.ZERO
	var falls: float = 0.0
	if who.action == RigData.Anim.DEATH:
		falls = falling(_since / FALL_TICKS) if m != sheet.moves.get(TallActs.DOWN) else 0.0
	elif who.action == RigData.Anim.HURT and who.shoved != Vector2.ZERO:  # as a foe does, whatever his sheet has of it: that goes by the way he looks
		to = (Ground3D.on_screen(Fall.rocked(who.shoved * REELS, Fall.ROCK_TICKS - maxi(who.tick, 0))) / DOT).round()
	elif who.action == RigData.Anim.HURT and stands:
		to = thrown(side, float(who.tick) / Config.HURT_TICKS)
	elif who.action >= 0 and stands and who.land > 0 and who.tick >= who.land and who.tick * 2 < who.land + _lasts():
		to = leaning(side)
	_shows = m
	_shown = _frame(m)
	put(m, _shown, side, TallActs.with_own(who, _in, m), to, falls, -who.rig.position.y / DOT)
	if cry.visible:
		_place_cry()  # it may look the other way now


## Where the middle of what shines in its hand is (px from its feet, in the picture); INF: nothing does.
func lantern() -> Vector2:
	for l: StringName in parts:
		if TallSheet.shines(l) and parts[l].visible:
			return transform.basis_xform(parts[l].position + parts[l].region_rect.size / 2.0)
	return Vector2.INF


## Where the weapon of its class in its hand is (px from its feet, in the picture): the end of it if `by_end`, else the middle of what the smith gave it
## (TallSheet.spot), and of what shines that (lantern). In a step that hides it (a herbalist's sickle) it is where the next one that does not has it. Where
## none of them shows any of it (a staff, drawn with its body) it is where the sheet says its end is (muzzle), or is as he stands; INF: it does not say.
## The first blade a class has is drawn with the arm that holds it, and has no picture of its own: it lies where a better one would.
func weapon(by_end: bool) -> Vector2:
	if lantern() != Vector2.INF:
		return lantern()
	var kinds: Array[StringName] = [_shows.shows(who.wields)]
	if kinds[0] == TallSheet.NONE and TallSheet.KINDS.has(who.wields):
		kinds = TallSheet.KINDS
	for n: int in _shows.frames:
		var i: int = _row * _shows.frames + (_shown + n) % _shows.frames
		for k: int in kinds.size() * 2:
			var l: StringName = StringName(("back:%s" if k % 2 == 1 else "front:%s") % kinds[k / 2])
			if _shows.src.has(l) and _shows.src[l][i] != Rect2():
				var src: Rect2 = _shows.src[l][i]
				var to: Vector2 = sheet.spot(src, _shows.at[l][i], by_end)
				if to != Vector2.INF:
					return transform.basis_xform(_shows.at[l][i] - sheet.foot.floor() + _off + to)
	if not TallSheet.KINDS.has(who.wields):
		return Vector2.INF
	var end: Vector2 = leaves(_shows)
	return end if end != Vector2.INF else leaves(sheet.moves[TallSheet.IDLE])


## Where what it has to its mouth is, `lift` (0 .. 1) of the way there from its chest (px from its feet, in the picture); INF: that is not to be shown: it is seen
## from behind, or its sheet has the bottle drawn in.
func to_mouth(lift: float) -> Vector2:
	if seen_move() == TallActs.DRINK or _side in [Aim.Sector.NORTH_WEST, Aim.Sector.NORTH, Aim.Sector.NORTH_EAST]:
		return Vector2.INF
	return (Vector2(cos(_side * PI / 4.0) * lerpf(HOLDS.x, BITES.x, lift), -lerpf(HOLDS.y, BITES.y, lift)) * sheet.top).round() * DOT


## How far up its lantern flares (0 .. 1) as a light leaves it: it rises through the frame before, is brightest on that tick, and goes back in FLARE_TICKS.
func flares() -> float:
	if who.action != RigData.Anim.MAGIC or who.drinks or who.land <= 0 or lantern() == Vector2.INF:
		return 0.0
	if who.tick >= who.land:
		return maxf(1.0 - (who.tick - who.land) / FLARE_TICKS, 0.0)
	var m: TallSheet.Move = sheet.moves[seen_move()]
	var rises: float = float(who.land) / maxi(m.lands[_row] if _row < m.lands.size() else FLARE_FRAME, 1)
	return maxf(1.0 - (who.land - who.tick) / rises, 0.0)


## By the feet, and on its knee as much wider.
func feet() -> Vector3:
	var f: Vector3 = super()
	return f if f == FootShade3D.UNKNOWN else f * Vector3(1.0, lerpf(1.0, KNEELS_WIDE, _kneels), 1.0)


## Whether it goes down on its knee, and does not lie there.
func kneels() -> bool:
	return sheet.moves.has(TallActs.DOWN)


## How many px higher than over the tallest of the small bodies' hats what is worn over its head goes (the carried altar), on the figure's own card.
func over() -> int:
	return ceili(sheet.top * DOT) - EffectMarks.HATS_PX
