class_name BladeWall
extends RefCounted
## The local player's basic blow by hand that meets nobody, its blade at a wall or a tree: a few bits come off it there, metal on stone throws a small light, and
## it is heard (docs/design/combat.md, "벽에 닿은 칼", ○). So he hears that the wall was in the way and not the foe. A picture and nothing else: no rule asks,
## no wear, no shake, no hold; it is not sent, and on a session's guest it is the same. One place a swing: the first thing on the line he aims along.
##   not      it met or may have met a foe, a beast, the boss, a pillar, a shrine or the scarecrow; it mines, digs a root or cuts a crop; a skill's blow
##   nor      at what is neither wall nor tree (a table, a house, a fence): nothing here knows what those are made of
## Of the others on his map (a session) he sees the bits and hears it half as loud, while they are in his picture; no light.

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
## ○ another's: half as loud (dB).
const OTHERS_DB: float = -6.0
## A guest is told of another's blow which of the eight ways it goes (WayShown.told): so much wider (degrees, both sides) it may have met somebody.
const EIGHTH_DEG: float = 45.0

## How many it has shown, his own and the others', and where the last was (world px).
var shown: int = 0
var others: int = 0
var at: Vector2 = Vector2.INF

var _seen: Dictionary[int, Seen] = {}  # by the player's instance id


class Seen:
	extends RefCounted
	var struck: bool = false
	## Whether the blow under way was for somebody or something else as it was last seen before it landed: by the first look after it the wall it mined, the crop
	## it cut and the foe it killed or threw are gone.
	var spoken_for: bool = false


## One look at `arena` as the local player `me` sees it (CombatView.sync): his own blow, then those of `folk`, all who are on this map.
func look(arena: Arena, me: Player, folk: Array[Player] = []) -> void:
	_look(arena, me, true)
	for p: Player in folk:
		if p != me and is_instance_valid(p):
			_look(arena, p, false)
	if _seen.size() > folk.size() + 1:  # somebody went
		for id: int in _seen.keys():
			if not is_instance_id_valid(id):
				_seen.erase(id)


func _look(arena: Arena, p: Player, own: bool) -> void:
	if p == null:
		return
	var id: int = p.get_instance_id()
	if p.data == null or p.data.map_id != arena.data.map_id or not own and not p.is_visible_in_tree():
		_seen.erase(id)
		return
	if not _seen.has(id):
		_seen[id] = Seen.new()
	var s: Seen = _seen[id]
	var fresh: bool = p.landed_within(Straw.FRESH_TICKS)
	var lands: bool = fresh and not s.struck
	s.struck = fresh
	if not fresh:
		s.spoken_for = p.action_anim >= 0 and spoken_for(arena, p)
	elif lands and not s.spoken_for and not spoken_for(arena, p):
		_show(arena.data, touches(arena.data, Combat.body_point(p.sim_position), way(p)), way(p), own)


## Which way `p` strikes, as far as this machine knows.
static func way(p: Player) -> Vector2:
	return Vector2.from_angle(p.shown.sector * PI / 4.0) if p.held_from_state else Combat.aim_vector(p.action_aim)


## The tiles his blow may be aimed at: the one, or of another's on a guest's machine, who is not told, the three before him.
static func _marked(p: Player) -> Array[Vector2i]:
	if not p.held_from_state:
		return [p.action_cell]
	var on: Vector2i = Aim.feet_cell(p.sim_position) + Player.FRONT[p.facing]
	var side: Vector2i = Vector2i(Player.FRONT[p.facing].y, Player.FRONT[p.facing].x)
	return [on, on + side, on - side]


## Whether the blow `p` lands is no bare swing of a weapon's by hand, or may meet somebody or something that answers for itself.
static func spoken_for(arena: Arena, p: Player) -> bool:
	var item: StringName = p.heard_item()
	var a: Combat.Attack = Combat.attack_of(p, item)
	if a == null or a.kind != Combat.Kind.MELEE:
		return true
	if p.held_from_state and (ItemDB.get_def(item).action != p.action_anim or _casts(arena, p)):
		return true  # a drink or a skill, his weapon in his hand
	var marked: Array[Vector2i] = _marked(p)
	for c: Vector2i in marked:
		if Farming.is_harvest_swing(arena.data, item, c) or Combat.is_mining_swing(arena.data, item, c):
			return true
	var from: Vector2 = p.sim_position
	var dir: Vector2 = way(p)
	var reach: float = a.reach + SPARE_PX
	var arc: float = a.arc_deg + SPARE_DEG + (EIGHTH_DEG if p.held_from_state else 0.0)
	var digs: bool = BossFight.miner_blow(p, item)
	for h: HereticSim in arena.heretics:
		if h.alive() and (Combat.in_arc(from, dir, h.pos, reach, arc) or digs and h.rooted() and next_to(Aim.feet_cell(h.pos), marked[0])):
			return true
	for c: CreatureSim in arena.hunted():
		if c.alive() and Combat.in_arc(from, dir, c.pos, reach, arc):
			return true
	return stands_in(arena, from, dir, reach, arc, marked[0])


## Whether a blow from feet `from` along `dir`, for tile `cell`, meets what is neither a foe nor an animal: the boss, a pillar, a shrine (not without `shrines`), the scarecrow.
static func stands_in(arena: Arena, from: Vector2, dir: Vector2, reach: float, arc: float, cell: Vector2i, shrines: bool = true) -> bool:
	if arena.boss != null and (arena.boss.in_arc(from, dir, reach, arc) or not arena.boss.pillars_in_arc(from, dir, reach, arc, cell).is_empty()):
		return true
	var shrine: Rect2i = arena.shrine_rect()
	if shrines and shrine.has_area() and Combat.melee_hits_rect(arena.data, from, dir, shrine, reach, arc, cell):
		return true
	if shrines and arena.spreading():
		for i: int in arena.spread.standing_shrines():
			if Combat.melee_hits_rect(arena.data, from, dir, arena.spread.sources[i].rect, reach, arc, cell):
				return true
	var straw: Vector2 = Straw.foot(arena.data)
	return straw != Vector2.INF and Combat.in_arc(from, dir, straw, reach, arc)


## Whether a skill of `p`'s has just come down.
static func _casts(arena: Arena, p: Player) -> bool:
	return arena.bursts.any(func(b: Arena.Burst) -> bool: return b.owner_id == p.get_instance_id() and not b.blow and not b.walled and b.age <= Straw.FRESH_TICKS)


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


static func next_to(a: Vector2i, b: Vector2i) -> bool:
	return maxi(absi(a.x - b.x), absi(a.y - b.y)) <= 1


func _show(data: WorldData, place: Vector2, dir: Vector2, own: bool) -> void:
	if place == Vector2.INF or not own and not View3D.pictured(place):
		return
	if own:
		shown += 1
	else:
		others += 1
	at = place
	var c: Vector2i = Aim.cell_of(place)
	var wood: bool = is_wood(data, c)
	if wood:
		Sfx.play(&"shot_wall", place, WOOD_LOWER, 0.0 if own else OTHERS_DB)
	else:
		Sfx.play(&"blade_stone", place, 0.0, 0.0 if own else OTHERS_DB)
	if View3D.live == null or View3D.live.debris == null:
		return
	View3D.live.debris.chips(data, c, place, Config.SHOT_DRAW_LIFT_PX, dir)
	if own and not wood and View3D.live.glints != null:
		View3D.live.glints.glimmer(place - dir, Config.SHOT_DRAW_LIFT_PX, SPARK, SPARK_SIZE, SPARK_SEC)
