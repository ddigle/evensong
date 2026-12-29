class_name FirstKeys
extends RefCounted
## What a character made just now is told of the controls: a line each for walking, striking and dodging, under the bars, until he has done it once
## (PROVISIONAL: only the settings' list of keys told of the dash). The world's own keys (F, the bag, the skills) stand where they are used.
## The screen's only: looked at from the player as he is, on this machine; nothing is saved, so the next start says none of it again.

enum { WALK, STRIKE, DODGE }

const WORDS: Dictionary[int, String] = {WALK: NamesKo.KEYS_WALK, STRIKE: NamesKo.KEYS_STRIKE, DODGE: NamesKo.KEYS_DODGE}
const WALKS: Array[StringName] = [&"move_up", &"move_left", &"move_down", &"move_right"]
## IMPL: the pixels of a walk that show he found the keys, and how long a line stays, gold, once it is done (ms).
const WALK_PX: float = 40.0
const DONE_MS: int = 700

var _left: Array[int] = [WALK, STRIKE, DODGE]
var _done_at: Dictionary[int, int] = {}
var _walked: float = 0.0
var _at: Vector2 = Vector2.INF


## One look at `p` at `now` (ms).
func look(p: Player, now: int) -> void:
	var step: float = p.sim_position.distance_to(_at) if _at.is_finite() else 0.0
	_at = p.sim_position
	if p.vitals.dashing():
		_did(DODGE, now)
	elif p.walking and step <= Player.MAX_DRAWN_STEP_PX:  # not a way down or a respawn
		_walked += step
		if _walked >= WALK_PX:
			_did(WALK, now)
	if p.action_anim >= 0 and Combat.attack_of(p, p.action_item) != null:
		_did(STRIKE, now)
	for what: int in _done_at:
		if now - _done_at[what] >= DONE_MS:
			_left.erase(what)


func _did(what: int, now: int) -> void:
	if not _done_at.has(what):
		_done_at[what] = now


func over() -> bool:
	return _left.is_empty()


## The lines still shown: the key as this machine has it, the words, and whether it was just done.
func lines() -> Array[Array]:
	var out: Array[Array] = []
	for what: int in _left:
		out.append([key_of(what), WORDS[what], _done_at.has(what)])
	return out


static func key_of(what: int) -> String:
	match what:
		STRIKE:
			return GameSettings.action_label(&"use_item")
		DODGE:
			return GameSettings.action_label(&"dash")
	if Pad.on:
		return Pad.label_of(WALKS[0])
	var names: PackedStringArray = []
	for a: StringName in WALKS:
		names.append(GameSettings.action_label(a))
	return ("" if Array(names).all(func(n: String) -> bool: return n.length() == 1) else " ").join(names)
