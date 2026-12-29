class_name Slow
extends RefCounted
## How slows on one foe go together (PROVISIONAL, Config.EFFECT_REFRESH_KEEPS_STRONGER): the strongest holds it for its own time and no longer;
## a weaker one that outlasts it takes over for what is left of its time. Of several weaker ones the longest is kept. A slow is Vector2i(percent,
## ticks left); a foe has the one that holds it (`slow_pct`, `slow_ticks`) and the one that waits (`slow_next`, its ticks running too).


## The slow that holds and the one that waits, [now, next], once `more` lands on them.
static func add(now: Vector2i, next: Vector2i, more: Vector2i) -> Array[Vector2i]:
	more.x = clampi(more.x, 0, 100)
	if now.y <= 0 or not Config.EFFECT_REFRESH_KEEPS_STRONGER:
		return [more, Vector2i.ZERO]
	var first: Vector2i = now
	var other: Vector2i = more
	if more.x > now.x or more.x == now.x and more.y > now.y:
		first = more
		other = now
	var after: Vector2i = Vector2i.ZERO
	for s: Vector2i in [next, other] as Array[Vector2i]:
		if s.x < first.x and s.y > first.y and (s.y > after.y or s.y == after.y and s.x > after.x):
			after = s
	return [first, after]


## The same a tick later.
static func tick(now: Vector2i, next: Vector2i) -> Array[Vector2i]:
	next.y -= 1
	if now.y > 1:
		return [Vector2i(now.x, now.y - 1), next if next.y > 0 else Vector2i.ZERO]
	return [next if next.y > 0 else Vector2i.ZERO, Vector2i.ZERO]
