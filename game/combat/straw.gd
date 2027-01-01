class_name Straw
extends RefCounted
## The farmer's scarecrow (VillageTales.foot, the old one and the new) as something to try a weapon on (docs/design/gear.md "시험 베기", ○): the local
## player's basic blow that reaches it, or his arrow or holy light that flies by it, shows over it what it would take from a foe that has no defence, with a soft
## sound. And a skill (docs/design/combat.md "허수아비에게 스킬", ○): its arc, its circle, its arrows, each blow of it: he learns what the one in slot 3 is worth, and
## how far it comes, before he takes it down. A picture and nothing else: the weapon wears as with any swing, the shot flies on, nobody else sees it, and on a session's guest it is the same.
##   where     from as far as the weapon reaches and GIRTH_PX more: the river village's stands in its wheat, tiles that shut, 30 px from the nearest place to stand
##             (the north edge, measured) where a sword reaches 26. A shot that the wheat stops right before it (AHEAD_PX) counts as one that flew by
##   told      the weapon's own damage with its tier, the prayer's zeal and the archer's benefit; without its element and the third blow (they are a foe's)
##   not told  a living foe is near (FOES_TILES: he fights), the sickle cuts a crop, the pickaxe digs; of the skills what does no damage at once (a poison: a
##             little of it a tick) and the star rain (it falls on those he has just hit)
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

## The skills whose blow is seen as a burst (Arena.bursts), by its kind. A blow of the third hit's or one against a wall looks like some of them and is none.
const BLOWS: Dictionary[int, StringName] = {Arena.BurstKind.CRUSH: Skills.CRUSHING_BLOW, Arena.BurstKind.HEAVY: Skills.HEAVY_STRIKE, Arena.BurstKind.SWEEP: Skills.SWEEP,
	Arena.BurstKind.SLAM: Skills.GROUND_SLAM, Arena.BurstKind.HOLY: Skills.HOLY_BURST, Arena.BurstKind.RAIN: Skills.ARROW_RAIN, Arena.BurstKind.ROCKS: Skills.ROCKFALL}
## Those his own hands do (Arena: HereticSim.Struck.HAND_SKILL).
const BY_HAND: Array[StringName] = [Skills.CRUSHING_BLOW, Skills.HEAVY_STRIKE, Skills.SWEEP, Skills.GROUND_SLAM]

const ARROWS: Array[StringName] = [Skills.PIERCING_ARROW, Skills.FAN_SHOT, Skills.ARROW_RAIN]

## How many numbers it has shown for a weapon, and the last one's weapon and amount (Main._step_straw: what the farmer says of it; of a skill he says nothing).
var shown: int = 0
var shown_item: StringName = &""
var shown_amount: int = 0

## One blow of a skill's: where it came down and what it reaches (an arc from there toward `dir`, or all round), and of which cast it is (null: of none).
class Blow:
	extends RefCounted
	var skill: StringName
	var pos: Vector2
	var radius: float
	var dir: Vector2
	var arc_deg: float
	var cast: ChoiceCasts.Cast = null

	func _init(p_skill: StringName, p_pos: Vector2, p_radius: float, p_dir: Vector2 = Vector2.RIGHT, p_arc_deg: float = 360.0) -> void:
		skill = p_skill
		pos = p_pos
		radius = p_radius
		dir = p_dir
		arc_deg = p_arc_deg


var _struck: bool = false
## His shots as they were at the last look, and those that have been told of (by id: a guest's are new objects every frame).
var _flown: Dictionary[int, Arena.Shot] = {}
var _told: Dictionary[int, bool] = {}
## His skills' bursts at the last look (by id), how many blows of each of his casts have come down, those of them that have met it, and the focus he had as he
## drew for the arrow rain, which takes it all and is as strong as that.
var _bursts: Dictionary[int, bool] = {}
var _casts: Dictionary[int, int] = {}
var _met: Dictionary[int, bool] = {}
var _focus: int = 0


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


## The same of one blow of skill `id` (Skills.land's own sums), with `focus` spent on it; 0: it strikes nobody, or not at once.
static func skill_worth(p: Player, id: StringName, focus: int = 0) -> int:
	if not Skills.is_skill(id) or Skills.num_i(id, "damage") <= 0 or Skills.num_i(id, "poison_ticks") > 0:
		return 0
	var amount: int = Skills.focus_damage(focus) if id == Skills.ARROW_RAIN else Skills.num_i(id, "damage")
	var best: bool = Skills.is_choice(id) or id in Skills.CLASS_GEAR_SKILLS
	amount = Skills.class_damage(p, amount) if best else Skills.weapon_damage(p, amount)
	if id in ARROWS:
		amount = Collection.arrow_damage(amount, p)
	return Prayer.zeal_damage(amount, p)


## How `p` strikes with `id`, as far as his own pose goes: by hand, by a skill of the hand, or from afar.
static func struck(p: Player, id: StringName) -> HereticSim.Struck:
	if id in BY_HAND:
		return HereticSim.Struck.HAND_SKILL
	var a: Combat.Attack = Combat.attack_of(p, id)
	return HereticSim.Struck.BY_HAND if a != null and a.kind == Combat.Kind.MELEE else HereticSim.Struck.AFAR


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
	if me != null and me.action_item == Skills.ARROW_RAIN and me.action_anim >= 0 and me.action_tick < Player.impact_tick_of(me.action_item, me.action_anim):
		_focus = me.skills.resource
	var blows: Array[Blow] = _blows(arena, me)
	var now: Dictionary[int, Arena.Shot] = {}
	for s: Arena.Shot in (arena.shots if me != null else []):
		if s.owner_id == me.get_instance_id():
			now[s.id] = s
	if lands or not now.is_empty() or not _flown.is_empty() or not blows.is_empty():
		var at: Vector2 = foot(arena.data)
		if at != Vector2.INF:
			_meet(arena, me, at, lands, now, blows)
	_flown = now


## A shot let go with the wheat right before him ends in the step it began in: no look ever sees it, so it is told as it is let go, and never after (a guest sees
## his own a moment later). From where Arena lets it go. How many such
## there are: a fan's are three.
static func _lets_go_at_it(data: WorldData, p: Player, at: Vector2) -> int:
	var id: StringName = p.action_item
	var a: Combat.Attack = Combat.attack_of(p, id)
	if a != null and a.kind == Combat.Kind.MELEE or a == null and id != Skills.PIERCING_ARROW and id != Skills.FAN_SHOT:
		return 0
	var arrows: int = Skills.num_i(id, "arrows") if id == Skills.FAN_SHOT else 1
	var n: int = 0
	for i: int in arrows:
		var turn: int = (2 * i - (arrows - 1)) * Skills.num_i(id, "spread_aim") / 2 if arrows > 1 else 0  # as Arena.fan_shot has them
		n += int(stopped_before(data, Combat.body_point(p.sim_position), Combat.aim_vector(p.action_aim + turn), at))
	return n


## What of his skills has come down since the last look.
func _blows(arena: Arena, me: Player) -> Array[Blow]:
	var out: Array[Blow] = []
	var bursts: Dictionary[int, bool] = {}
	var casts: Dictionary[int, int] = {}
	for b: Arena.Burst in (arena.bursts if me != null else []):
		if b.owner_id != me.get_instance_id() or b.blow or b.walled or not BLOWS.has(b.kind):
			continue
		bursts[b.id] = true
		if not _bursts.has(b.id):
			var arc: bool = b.arc_deg < 360.0
			out.append(Blow.new(BLOWS[b.kind], b.pos, b.radius + (GIRTH_PX if arc else 0.0), Combat.aim_vector(b.aim), b.arc_deg))
	for c: ChoiceCasts.Cast in (arena.casts.list if me != null else []):
		if c.owner_id != me.get_instance_id() or not c.marks.is_empty():
			continue
		casts[c.id] = c.done
		for i: int in range(_casts.get(c.id, 0), mini(c.done, c.spots.size())):
			var one: Blow = Blow.new(c.skill, c.spots[i], c.radius)
			one.cast = c
			out.append(one)
	_bursts = bursts
	_casts = casts
	for id: int in _met.keys():
		if not casts.has(id):
			_met.erase(id)
	return out


## Whether `b` came down on what stands at `at`: of a cast that meets each foe but once, the first of its blows alone. `shut`: in tiles where nothing can come
## down: what is aimed there falls at their edge, what runs there ends there, and it counts as an arrow does (GIRTH_PX, AHEAD_PX).
func _falls_on(b: Blow, at: Vector2, shut: bool) -> bool:
	var from: Vector2 = b.pos
	var wide: float = b.radius
	if shut and (Skills.at_point(b.skill) or b.cast != null and ChoiceCasts.runs(b.skill)):
		wide += GIRTH_PX
		if b.cast != null and b.cast.dir != Vector2.ZERO:
			from = Geometry2D.get_closest_point_to_segment(at, from, from + b.cast.dir * AHEAD_PX)
	if not Combat.in_arc(from, b.dir, at, wide, b.arc_deg):
		return false
	if b.cast == null:
		return true
	if b.cast.past(at) or _met.has(b.cast.id):
		return false
	if Skills.num_i(b.skill, "tolls") == 0:
		_met[b.cast.id] = true
	return true


func _meet(arena: Arena, me: Player, at: Vector2, lands: bool, now: Dictionary[int, Arena.Shot], blows: Array[Blow]) -> void:
	var met: Array[StringName] = []
	if lands:
		for i: int in int(reaches(arena.data, me, at)) + _lets_go_at_it(arena.data, me, at):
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
	var shut: bool = Movement.is_blocked(arena.data, Aim.feet_cell(at))
	for b: Blow in blows:
		if _falls_on(b, at, shut):
			met.append(b.skill)
	if met.is_empty() or arena.heretics.any(func(h: HereticSim) -> bool: return h.alive() and h.pos.distance_to(me.sim_position) <= FOES_TILES * Config.TILE):
		return
	for id: StringName in met:
		var told: int = skill_worth(me, id, _focus) if Skills.is_skill(id) else worth(me, id)
		Feel.straw_hit(me, at, told, Feel.metal_of(id, me.inventory.selected_stack()), id, struck(me, id))
		if told > 0 and not Skills.is_skill(id):
			shown += 1
			shown_item = id
			shown_amount = told
