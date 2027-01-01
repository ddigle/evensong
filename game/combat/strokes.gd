class_name Strokes
extends RefCounted
## docs/design/combat.md "공격 동작의 차례" and "기본 공격의 셋째 타" (● 2027-01-01): a player's plain blows go in turn. Which one a blow is, is settled as he begins it,
## and whatever comes down is one of them, whether it met anybody or not. Two things are read off it: the movement it is seen in (Config.WEAPON_STROKES), and
## whether it is the third of three, which does something if it meets somebody (ThirdHit). None of them: a skill, which does not break the turn either; what was
## broken off before it came down; a swing that reaps or mines. The first again with another weapon, on another map, and THIRD_GAP_TICKS after the last came down.
## Every machine counts the blows it sees, of everybody's, and nothing is sent: what the rules do is as the host counted, and who comes late or looked elsewhere
## may see another movement than his friend does.

## So many blows till both begin anew: the three, and the movements of any weapon (1, 2 or 3).
const ROUND: int = 6

## The movement of its sheet (TallSheet) that shows the blow under way; &"": its action's own (TallActs.SHOWN), as of whatever else one does.
var shows: StringName = &""
var _turn: int = 0  # the blow under way is that one of them
var _next: int = 0  # and the one after the last that came down, which was so long ago, with that
var _landed_at: int = -1000000
var _with: StringName = &""
var _works: bool = false
var _anim: int = -1
var _tick: int = 0


## Which of the three the blow under way is, or the last one was: 0, 1, 2.
func of_three() -> int:
	return _turn % 3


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
	if from < 0:
		begins(with, now)
	if from < 0 or p.held_from_state and _tick <= Player.SHOWN_LATE_TICKS:  # the picture has a friend's action before the way he faces
		_works = p.works()
	if p.shown_casts or not p.action_skill.is_empty():
		shows = Config.CAST_STROKES.get(_anim, &"")
		return
	if not ThirdHit.does(with) or ItemDB.get_def(with).action != _anim:
		return
	var all: Array = Config.WEAPON_STROKES.get(with, [&""])
	shows = all[0 if _works else _turn % all.size()]
	var land: int = p.landing_tick()
	if from < land and land <= _tick and not _works:
		lands(with, now)


func begins(with: StringName, now: int) -> void:
	_turn = _next if with == _with and now - _landed_at <= Config.THIRD_GAP_TICKS else 0


func lands(with: StringName, now: int) -> void:
	_with = with
	_next = (_turn + 1) % ROUND
	_landed_at = now


## What was taken for a swing at a wall or a crop strikes after all, for it points at somebody (Arena.pick_points_at): it is one of them.
func strikes(with: StringName, now: int) -> void:
	if _works:
		_works = false
		lands(Gear.base(with), now)
