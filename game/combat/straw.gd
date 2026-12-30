class_name Straw
extends RefCounted
## The farmer's scarecrow (VillageTales.foot, the old one and the new) as something to try a weapon on (docs/design/gear.md "시험 베기", ○): the local
## player's basic blow that reaches it, or his arrow or holy light that flies by it, shows over it what it would take from a foe that has no defence, with a soft
## sound. A picture and nothing else: the weapon wears as with any swing, the shot flies on, nobody else sees it, and on a session's guest it is the same.
##   where     from as far as the weapon reaches and GIRTH_PX more: the river village's stands in its wheat, tiles that shut, 30 px from the nearest place to stand
##             (the north edge, measured) where a sword reaches 26. A shot that the wheat stops right before it (AHEAD_PX) counts as one that flew by
##   told      the weapon's own damage with its tier, the prayer's zeal and the archer's benefit; without its element and the third blow (they are a foe's)
##   not told  a living foe is near (FOES_TILES: he fights), the sickle cuts a crop, the pickaxe digs, a skill's blow or shot
## Trees and stumps give no answer: of the six who saw a number over one, all took it to fall if he went on; of the two who saw it here, none.

## PROVISIONAL: a living foe within this many tiles of him: not a moment to try a weapon.
const FOES_TILES: int = Config.MEAL_FOE_TILES
## IMPL: he has just struck: no landing is that near to the one before.
const FRESH_TICKS: int = 6
## PROVISIONAL (see "where" above): how much wider than a foe it is to a blade, and how far on a stopped shot is followed (px).
const GIRTH_PX: float = 10.0
const AHEAD_PX: float = 24.0
## IMPL: a shot last seen this near to a tile that stops it was stopped by it (px: more than one flies between two looks).
const STOPS_PX: float = 8.0
## By eye: the middle of its body and where its number starts, over its foot (px).
const MIDDLE_UP: int = 14
const HEAD_UP: int = 32

## How many numbers it has shown, and the last one's weapon and amount (Main._step_straw: what the farmer says of it).
var shown: int = 0
var shown_item: StringName = &""
var shown_amount: int = 0

var _struck: bool = false
## His shots as they were at the last look, and those that have been told of (by id: a guest's are new objects every frame).
var _flown: Dictionary[int, Arena.Shot] = {}
var _told: Dictionary[int, bool] = {}


## Its foot in `data` (world px); INF: none there, or none to see: the river village's old one is in its scene, which a build may be without (Town3D.is_drawn).
static func foot(data: WorldData) -> Vector2:
	if data == null or data.map_id != Config.MAP_SURFACE or VillageTales.tiles(data, &"farmer").is_empty():
		return Vector2.INF
	if Village.kind_of(data) == Village.Kind.RIVER and not Town3D.is_drawn(Village.Kind.RIVER) and not VillageTales.stands(data.progress, &"farmer"):
		return Vector2.INF
	return VillageTales.foot(data, &"farmer")


## What a basic attack of `p` with `item` takes from a foe with no defence, its element and the third blow left out (0: `item` attacks nobody).
static func worth(p: Player, item: StringName) -> int:
	var a: Combat.Attack = Combat.attack_of(p, item)
	if a == null:
		return 0
	var stack: ItemStack = p.inventory.selected_stack()
	var held: ItemStack = stack if p.gear_on and stack != null and stack.id == item else null
	var amount: int = Thief.damage(held, p.skills.resource) if Thief.blades(p, item) else Gear.attack_damage(held, a.damage)
	if a.kind == Combat.Kind.ARROW:
		amount = Collection.arrow_damage(amount, p)
	return Prayer.zeal_damage(amount, p)


## Whether the blow `p` lands now is a weapon's by hand and reaches `at` (its foot). No line to it is asked for: its own wheat would be in the way.
static func reaches(data: WorldData, p: Player, at: Vector2) -> bool:
	var a: Combat.Attack = Combat.attack_of(p, p.action_item)
	return a != null and a.kind == Combat.Kind.MELEE and not Farming.is_harvest_swing(data, p.action_item, p.action_cell) \
		and not Combat.is_mining_swing(data, p.action_item, p.action_cell) \
		and Combat.in_arc(p.sim_position, Combat.aim_vector(p.action_aim), at, a.reach + GIRTH_PX, a.arc_deg)


## Whether a shot that went from `from` to `to` (Arena.Shot.pos) met what stands at `at`.
static func passes(from: Vector2, to: Vector2, at: Vector2) -> bool:
	var n: int = maxi(ceili(from.distance_to(to) / Config.SHOT_STEP_PX), 1)
	for i: int in n + 1:
		if Combat.shot_hits_body(from.lerp(to, float(i) / n), at):
			return true
	return false


## Whether a shot at `pos` along `dir` is about to end at a tile, and right before what stands at `at`, on its way there.
static func stopped_before(data: WorldData, pos: Vector2, dir: Vector2, at: Vector2) -> bool:
	return _walled(data, pos, dir) and passes(pos, pos + dir * AHEAD_PX, at)


static func _walled(data: WorldData, pos: Vector2, dir: Vector2) -> bool:
	for px: int in range(1, int(STOPS_PX) + 1):
		var there: Vector2 = pos + dir * px
		if Combat.stops(data, Aim.cell_of(there), there, there):
			return true
	return false


## One look at `arena` as the local player `me` sees it (CombatView.sync).
func look(arena: Arena, me: Player) -> void:
	var fresh: bool = me != null and me.landed_within(FRESH_TICKS)
	var lands: bool = fresh and not _struck
	_struck = fresh
	var now: Dictionary[int, Arena.Shot] = {}
	for s: Arena.Shot in (arena.shots if me != null else []):
		if s.owner_id == me.get_instance_id():
			now[s.id] = s
	if lands or not now.is_empty() or not _flown.is_empty():
		var at: Vector2 = foot(arena.data)
		if at != Vector2.INF:
			_meet(arena, me, at, lands, now)
	_flown = now


## A shot let go with the wheat right before him ends in the step it began in: no look ever sees it, so it is told as it is let go, and never after (a guest sees
## his own a moment later). From where Arena lets it go.
static func _lets_go_at_it(data: WorldData, p: Player, at: Vector2) -> bool:
	var a: Combat.Attack = Combat.attack_of(p, p.action_item)
	return a != null and a.kind != Combat.Kind.MELEE and stopped_before(data, Combat.body_point(p.sim_position), Combat.aim_vector(p.action_aim), at)


func _meet(arena: Arena, me: Player, at: Vector2, lands: bool, now: Dictionary[int, Arena.Shot]) -> void:
	var met: Array[StringName] = []
	if lands and (reaches(arena.data, me, at) or _lets_go_at_it(arena.data, me, at)):
		met.append(me.action_item)
	for id: int in now:
		var s: Arena.Shot = now[id]
		if not _told.has(id) and not _walled(arena.data, s.origin, s.dir) and passes(_flown[id].pos if _flown.has(id) else s.origin, s.pos, at):
			_told[id] = true
			met.append(s.item)
	for id: int in _flown:
		if not now.has(id):
			var s: Arena.Shot = _flown[id]
			if not _told.erase(id) and me != null and not _walled(arena.data, s.origin, s.dir) and stopped_before(arena.data, s.pos, s.dir, at):
				met.append(s.item)
	if met.is_empty() or arena.heretics.any(func(h: HereticSim) -> bool: return h.alive() and h.pos.distance_to(me.sim_position) <= FOES_TILES * Config.TILE):
		return
	for id: StringName in met:  # a skill's shot has its skill's name, which is worth nothing
		var told: int = worth(me, id)
		Feel.straw_hit(me, at, told, Feel.metal_of(id, me.inventory.selected_stack()))
		if told > 0:
			shown += 1
			shown_item = id
			shown_amount = told
