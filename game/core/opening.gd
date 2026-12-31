class_name Opening
extends RefCounted
## What the time goes to from the press to a world's first picture: the places passed (at) and when. Off but for a script that measures
## (tools/desk-check/opening): begin, open a world, told.

static var on: bool = false
static var _marks: Array[String] = []
static var _at: PackedInt64Array = []


static func begin() -> void:
	on = true
	_marks.clear()
	_at.clear()
	at("begin")


## `what` is done now, of map `map` (-1: of none).
static func at(what: String, map: int = -1) -> void:
	if on:
		_marks.append(what if map < 0 else "%s, map %d" % [what, map])
		_at.append(Time.get_ticks_usec())


## "<ms since the mark before> <ms since begin> <what>" each, and none after.
static func told() -> PackedStringArray:
	on = false
	var out: PackedStringArray = []
	for i: int in range(1, _marks.size()):
		out.append("%7.1f %7.1f %s" % [(_at[i] - _at[i - 1]) / 1000.0, (_at[i] - _at[0]) / 1000.0, _marks[i]])
	return out
