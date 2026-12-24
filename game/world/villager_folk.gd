class_name VillagerFolk
extends RefCounted
## R92: the oak village's people on one machine: a plan, a hold and a view for each entry of the layout's `villagers`. The caller (Main) makes
## one when the surface's picture is set up, steps it once a tick and asks who stands in F's reach. Pictures only: no save, no wire.

var plans: Array[Villagers.Plan] = []
var views: Array[VillagerView] = []
var holds: Array[Villagers.Hold] = []
## The village's cell (0, 0) in world px.
var origin: Vector2 = Vector2.ZERO


## Puts the villagers of `entries` (the layout's) under `parent` (the y-sorted entities) for a village whose cell (0, 0) lies on map cell
## `at` and whose altar place is village cell `altar`.
func setup(parent: Node2D, entries: Array, at: Vector2i, altar: Vector2i) -> void:
	clear()
	origin = Vector2(at * Config.TILE)
	for e: Variant in entries:
		var entry: Dictionary = e
		var p: Villagers.Plan = Villagers.plan(entry, altar)
		if not VillagerTalk.knows(p.id):
			push_error("VillagerFolk: no villager '%s'" % p.id)
			continue
		var v: VillagerView = VillagerView.new(p.id)
		parent.add_child(v)
		plans.append(p)
		views.append(v)
		holds.append(Villagers.Hold.new())


func clear() -> void:
	for v: VillagerView in views:
		if is_instance_valid(v):
			v.queue_free()
	plans.clear()
	views.clear()
	holds.clear()


## Once a tick: everyone where the clock's `ticks` puts them. `raised`: the ids of the groups that stand (a villager of another is not here
## yet). `player_feet`: this machine's player on the surface (world px), Vector2.INF when it is not there, down or busy.
func step(ticks: int, raised: Array[StringName], player_feet: Vector2 = Vector2.INF) -> void:
	for i: int in views.size():
		if not is_instance_valid(views[i]):
			continue
		var here: bool = plans[i].group.is_empty() or raised.has(plans[i].group)
		var s: Villagers.Spot = holds[i].step(plans[i], ticks, player_feet - origin if here else Vector2.INF)
		if not here:
			s.outdoors = false
		views[i].show_spot(s, origin, player_feet.distance_to(origin + s.pos) <= Config.HEAD_NAME_RANGE_PX)


## Who can be talked to from feet `player_feet` (world px): the nearest one shown within Config.VILLAGER_TALK_PX, &"" = nobody. `toward`: only those in
## the half that way (ZERO: all round).
func near(player_feet: Vector2, toward: Vector2 = Vector2.ZERO) -> StringName:
	var best: StringName = &""
	var least: float = Config.VILLAGER_TALK_PX
	for v: VillagerView in views:
		if is_instance_valid(v) and v.visible and v.position.distance_to(player_feet) <= least \
				and (v.position - player_feet).dot(toward) >= 0.0:
			least = v.position.distance_to(player_feet)
			best = v.id
	return best


## Villager `id` says `text` (nothing when it is not shown).
func say(id: StringName, text: String) -> void:
	for v: VillagerView in views:
		if is_instance_valid(v) and v.id == id and v.visible:
			v.say(text)
