class_name BladeWall
extends RefCounted
## The local player's basic blow by hand that meets nobody, its blade at a wall or a tree: a few bits come off it there, metal on stone throws a small light, and
## it is heard (docs/design/combat.md, "벽에 닿은 칼", ○). So he hears that the wall was in the way and not the foe. A picture and nothing else: no rule asks,
## no wear, no shake, no hold; it is not sent, and on a session's guest it is the same. One place a swing: the first thing on the line he aims along.
##   not      it met or may have met a foe, a beast, the boss, a pillar, a shrine or the scarecrow; it mines, digs a root or cuts a crop; a skill's blow
##   nor      at what is neither wall nor tree (a table, a house, a fence): nothing here knows what those are made of

## PROVISIONAL (measured on the sheets: a sword's point is drawn 19 px from the feet as it lands, a sickle's too, a pickaxe's 18): how far along the aim the blade
## comes (px). Less than any weapon reaches: bits off a wall that the picture does not touch look like a mistake.
const TIP_PX: int = 20
## PROVISIONAL: a foe so much farther off (px) and to the side (degrees, both sides together) than the blow reaches counts as met: a guest sees them where they
## were a moment ago, and hears only later whom he hit. Silence is the safe mistake.
const SPARE_PX: float = 16.0
const SPARE_DEG: float = 40.0
## PROVISIONAL (nobody has listened): in wood it sounds as an arrow does, so much lower (semitones).
const WOOD_LOWER: float = -3.0
## PROVISIONAL (by eye): the light metal throws on stone: its colour, size and time (s).
const SPARK: Color = Color(1.0, 0.8, 0.5)
const SPARK_SIZE: float = 0.14
const SPARK_SEC: float = 0.14

## How many it has shown, and where the last was (world px).
var shown: int = 0
var at: Vector2 = Vector2.INF

var _struck: bool = false
## Whether the blow under way was for somebody or something else as it was last seen before it landed: by the first look after it the wall it mined, the crop it
## cut and the foe it killed or threw are gone.
var _spoken_for: bool = false


## One look at `arena` as the local player `me` sees it (CombatView.sync).
func look(arena: Arena, me: Player) -> void:
	if me == null or me.data == null or me.data.map_id != arena.data.map_id:
		_struck = false
		_spoken_for = false
		return
	var fresh: bool = me.landed_within(Straw.FRESH_TICKS)
	var lands: bool = fresh and not _struck
	_struck = fresh
	if not fresh:
		_spoken_for = me.action_anim >= 0 and spoken_for(arena, me)
	elif lands and not _spoken_for and not spoken_for(arena, me):
		_show(arena.data, touches(arena.data, Combat.body_point(me.sim_position), Combat.aim_vector(me.action_aim)), Combat.aim_vector(me.action_aim))


## Whether the blow `p` lands is no bare swing of a weapon's by hand, or may meet somebody or something that answers for itself.
static func spoken_for(arena: Arena, p: Player) -> bool:
	var a: Combat.Attack = Combat.attack_of(p, p.action_item)
	if a == null or a.kind != Combat.Kind.MELEE or Farming.is_harvest_swing(arena.data, p.action_item, p.action_cell) \
			or Combat.is_mining_swing(arena.data, p.action_item, p.action_cell):
		return true
	var from: Vector2 = p.sim_position
	var dir: Vector2 = Combat.aim_vector(p.action_aim)
	var reach: float = a.reach + SPARE_PX
	var arc: float = a.arc_deg + SPARE_DEG
	for h: HereticSim in arena.heretics:
		if h.alive() and (Combat.in_arc(from, dir, h.pos, reach, arc) or h.rooted() and _next_to(Aim.feet_cell(h.pos), p.action_cell)):
			return true
	for c: CreatureSim in arena.hunted():
		if c.alive() and Combat.in_arc(from, dir, c.pos, reach, arc):
			return true
	if arena.boss != null and (arena.boss.in_arc(from, dir, reach, arc) or not arena.boss.pillars_in_arc(from, dir, reach, arc, p.action_cell).is_empty()):
		return true
	var shrine: Rect2i = arena.shrine_rect()
	if shrine.has_area() and Combat.melee_hits_rect(arena.data, from, dir, shrine, reach, arc, p.action_cell):
		return true
	if arena.spreading():
		for i: int in arena.spread.standing_shrines():
			if Combat.melee_hits_rect(arena.data, from, dir, arena.spread.sources[i].rect, reach, arc, p.action_cell):
				return true
	var straw: Vector2 = Straw.foot(arena.data)
	return straw != Vector2.INF and Straw.reaches(arena.data, p, straw)


## Where a blade swung from ground point `from` along `dir` comes to a wall or a tree (world px, inside its tile); INF: to neither, or to something else first.
static func touches(data: WorldData, from: Vector2, dir: Vector2) -> Vector2:
	for px: int in TIP_PX + 1:
		var on: Vector2 = from + dir * px
		var c: Vector2i = Aim.cell_of(on)
		if not Combat.stops(data, c, on, on):
			continue
		if not data.in_bounds(c):
			return Vector2.INF
		if data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE:
			var trunk: Vector2 = (Vector2(c) + Vector2(0.5, 0.75)) * Config.TILE - dir * Stuck3D.TRUNK  # thinner than its tile
			return trunk if from.distance_to(trunk) <= TIP_PX else Vector2.INF
		return on if Walls.blocks(data, c) else Vector2.INF
	return Vector2.INF


## Whether what stands in `c` is wood: a tree or a door.
static func is_wood(data: WorldData, c: Vector2i) -> bool:
	return Debris3D.made_of(data, c) == Debris3D.WOOD


static func _next_to(a: Vector2i, b: Vector2i) -> bool:
	return maxi(absi(a.x - b.x), absi(a.y - b.y)) <= 1


func _show(data: WorldData, place: Vector2, dir: Vector2) -> void:
	if place == Vector2.INF:
		return
	shown += 1
	at = place
	var c: Vector2i = Aim.cell_of(place)
	var wood: bool = is_wood(data, c)
	if wood:
		Sfx.play(&"shot_wall", place, WOOD_LOWER)
	else:
		Sfx.play(&"blade_stone", place)
	if View3D.live == null or View3D.live.debris == null:
		return
	View3D.live.debris.chips(data, c, place, Config.SHOT_DRAW_LIFT_PX, dir)
	if not wood and View3D.live.glints != null:
		View3D.live.glints.glimmer(place - dir, Config.SHOT_DRAW_LIFT_PX, SPARK, SPARK_SIZE, SPARK_SEC)
