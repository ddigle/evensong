class_name AmbushRing
extends RefCounted
## The ring an ambush won leaves (Ambush.Ring), as this machine was told of it (NetProtocol.Note.AMBUSH_MORE): alone, hosting and as a guest alike. Main keeps it, MoreRing3D draws it.
## Who comes to the map later is not told and sees none.

## Ticks past its time at which one whose end was not heard is gone here too.
const LATE_TICKS: int = 60

var state: int = Ambush.Ring.NONE
var map: int = -1
var at: Vector2i = Vector2i.ZERO
var since: int = 0


## `n` of the note, on tick `tick` of this machine's.
func hear(n: int, cell: Vector2i, on: int, tick: int) -> void:
	var now: int = Ambush.ring_of(n)
	if now == Ambush.Ring.APART:
		return
	state = now
	map = on
	at = cell
	since = tick


## What is to be seen on map `on`; who is on another has left it behind.
func shown(on: int, tick: int) -> int:
	if on != map or state == Ambush.Ring.OPEN and tick - since > Config.AMBUSH_MORE_TICKS + LATE_TICKS:
		state = Ambush.Ring.NONE
	return state


## How much of its time it has still (1 .. 0).
func left(tick: int) -> float:
	return clampf(1.0 - float(tick - since) / Config.AMBUSH_MORE_TICKS, 0.0, 1.0)
