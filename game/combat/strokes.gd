class_name Strokes
extends RefCounted
## docs/design/combat.md "공격 동작의 차례" (● 2027-01-01): a blade's plain blows are not all the same movement, they go in turn (Config.WEAPON_STROKES), whether they
## meet anybody or not. View only: each is as strong, far, wide and long as the others, so every machine counts the blows it sees, of everybody's, and nothing is
## sent. Who comes late or looked elsewhere may see another of them than his friend does. (ThirdHit is another thing: that counts those that met a foe.)

## The movement of its sheet (TallSheet) that shows the blow under way; &"": its action's own (TallActs.SHOWN), as of whatever else one does.
var shows: StringName = &""
var _turn: int = 0  # the blow under way is that one of them
var _next: int = 0  # and the one after the last that landed, which was so long ago, with that
var _landed_at: int = -1000000
var _with: StringName = &""
var _works: bool = false
var _anim: int = -1
var _tick: int = 0


## The one that is to be seen of `c`, whose strokes these are: his sheet may have but the cut (&""), and a small body has no other.
func seen_on(c: Character) -> StringName:
	return shows if c.tall != null and c.tall.sheet.moves.has(shows) else &""


## `p` is seen as he is now, `now` by a clock of game ticks.
func see(p: Player, now: int) -> void:
	shows = &""
	var from: int = _tick if p.action_anim == _anim and p.action_tick >= _tick else -1
	_anim = p.action_anim
	_tick = p.action_tick
	if _anim < 0:
		return
	var with: StringName = Gear.base(Element.plain(p.heard_item()))
	var all: Array = Config.WEAPON_STROKES.get(with, [])
	if from < 0:
		_turn = _next if with == _with and now - _landed_at <= Config.THIRD_GAP_TICKS else 0
	if from < 0 or p.held_from_state and _tick <= Player.SHOWN_LATE_TICKS:  # the picture has a friend's action before the way he faces
		_works = p.reaps()
	if p.shown_casts or not p.action_skill.is_empty():
		shows = Config.CAST_STROKES.get(_anim, &"")  # a skill is none of them, nor does one break the turn
		return
	if all.is_empty() or ItemDB.get_def(with).action != _anim:
		return
	var turn: int = 0 if _works else _turn % all.size()
	shows = all[turn]
	var land: int = p.landing_tick()
	if from < land and land <= _tick and not _works:
		_with = with
		_next = (turn + 1) % all.size()
		_landed_at = now
