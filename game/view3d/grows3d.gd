class_name Grows3D
extends RefCounted
## View only: a crop springs up as it comes to its next stage (or the wind has sown it: WildGrowth), and leaves fly off it as it ripens; where a seed
## goes into the ground some earth does, and where a mushroom comes up before his eyes (FireflyNight), which springs too. Told by the edits alone
## (Debris3D.edited), so every player sees it and nothing is sent or kept. A whole field may grow in one tick: each plot
## waits a little of its own, only what the window shows does it, and no more at once than MOST and MOST_BITS.

## PROVISIONAL (by eye): how long the spring is, the longest a plot waits for it (s), how high the crop is before it (of itself), and how it swings
## (how fast it dies down, how fast it goes).
const SEC: float = 0.6
const WAIT: float = 0.5
const LOW: float = 0.6
const DIES: float = 4.0
const SWINGS: float = 11.0
## PROVISIONAL: the most plots that spring at once (the nearest to the player), the most that throw leaves then, how many bits each, and a seed's earth.
const MOST: int = 40
const MOST_BITS: int = 12
const RIPE_BITS: int = 7
const SOWN_BITS: int = 5
## IMPL: nothing springs or is sown to see in the first of this (ms) that a world is shown. A world opened again, come back to or joined needs it not: it
## comes whole, no edits. All it does is hide what truly grows and is sown in that time. How far out of the window a plot still counts as shown (px).
const FRESH_MSEC: int = 1000
const RIM: float = 24.0

## The plots that spring: how long yet until it begins (s; below 0: since it began).
var plots: Dictionary[Vector2i, float] = {}
var since: int = Time.get_ticks_msec()
var _leaves: Dictionary[Vector2i, bool] = {}  # those of them that ripen


## Whether edit `e` of a cell that was `was` lets a crop grow: its next stage, or one that came up by itself.
static func grew(e: EditLog.WorldEdit, was: int) -> bool:
	var after: Farming.Field = _crop(e)
	if after == null or after.withered or after.stage == 0:
		return false
	var before: Farming.Field = Farming.Field.of(was)
	return before == null or before.kind == Farming.KIND_NONE or before.kind == after.kind and before.stage < after.stage


## Whether a mushroom came up on a free tile by it. Only where the picture is in whole dots: elsewhere it is a solid, and Cards3D.stretch is for cards.
static func came_up(e: EditLog.WorldEdit, was: int) -> bool:
	return MapCam.now.dotted and e.layer == WorldData.Layer.VEGETATION and was == 0 and e.value > 0 and e.value <= WorldItems.GATHERABLES.size() \
		and WildGrowth.family(WorldItems.gatherable_for(e.value)) == &"mushroom"


## Whether it puts a seed into the ground.
static func sown(e: EditLog.WorldEdit, was: int) -> bool:
	var after: Farming.Field = _crop(e)
	var before: Farming.Field = Farming.Field.of(was)
	return after != null and after.stage == 0 and (before == null or before.kind == Farming.KIND_NONE)


## The crop on its tile after edit `e` (null: none, or another layer's edit).
static func _crop(e: EditLog.WorldEdit) -> Farming.Field:
	var f: Farming.Field = Farming.Field.of(e.value) if e.layer == WorldData.Layer.VEGETATION else null
	return f if f != null and f.kind != Farming.KIND_NONE else null


## How high a crop stands `t` (0..1) into its spring, of its own height.
static func height(t: float) -> float:
	return 1.0 - (1.0 - LOW) * exp(-DIES * t) * cos(SWINGS * t) if t < 1.0 else 1.0


## World `view` shows took edit `e`; the cell was `was` before.
func edited(view: View3D, e: EditLog.WorldEdit, was: int) -> void:
	if Time.get_ticks_msec() - since < FRESH_MSEC:
		return
	if grew(e, was):
		if _shown(view, e.cell):
			plots[e.cell] = fposmod(e.cell.x * 0.37 + e.cell.y * 0.61, 1.0) * WAIT
			if Farming.Field.of(e.value).ripe():
				_leaves[e.cell] = true
	elif (sown(e, was) or came_up(e, was)) and _shown(view, e.cell):
		if not sown(e, was):
			plots[e.cell] = 0.0
		view.debris.burst(Debris3D.on_tile(e.cell), SOWN_BITS, Debris3D.lit(Debris3D.EARTH), false, Debris3D.FIELD_UP, true)


static func _shown(view: View3D, c: Vector2i) -> bool:
	return Rect2(Vector2.ZERO, view.get_viewport().get_visible_rect().size).grow(RIM).has_point(view.on_screen(Debris3D.on_tile(c)))


## What springs on tile `c`: its crop, else what is to be gathered there.
static func _on(view: View3D, c: Vector2i) -> Sprite2D:
	var crop: Sprite2D = view.world.fields.crops.get(c)
	return crop if crop != null else view.world.items.plants.get(c)


## One frame, after the cards'.
func follow(view: View3D, delta: float) -> void:
	if plots.is_empty():
		return
	if plots.size() > MOST or _leaves.size() > MOST_BITS:
		_leave_the_far(view)
	for c: Vector2i in plots.keys():
		var before: float = plots[c]
		var left: float = before - delta
		var crop: Sprite2D = _on(view, c)
		if crop == null or left <= -SEC:  # cut, or done
			view.cards.stretch(crop, 1.0)
			plots.erase(c)
			_leaves.erase(c)
			continue
		plots[c] = left
		view.cards.stretch(crop, height(maxf(-left, 0.0) / SEC))
		if left < 0.0 and before >= 0.0 and _leaves.has(c):
			view.debris.burst(Debris3D.on_tile(c), RIPE_BITS, Debris3D.lit(Debris3D.LEAF), false, Debris3D.TAKEN_UP, true)


## No more than MOST spring and MOST_BITS of them throw leaves: the nearest to the player.
func _leave_the_far(view: View3D) -> void:
	var feet: Vector2 = view.main.player.position
	var near: Array[Vector2i] = plots.keys()
	near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Debris3D.on_tile(a).distance_squared_to(feet) < Debris3D.on_tile(b).distance_squared_to(feet))
	var ripe: int = 0
	for i: int in near.size():
		var c: Vector2i = near[i]
		if i >= MOST:
			view.cards.stretch(_on(view, c), 1.0)
			plots.erase(c)
		if _leaves.has(c):
			ripe += 1
			if i >= MOST or ripe > MOST_BITS:
				_leaves.erase(c)
