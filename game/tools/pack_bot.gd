extends SceneTree
## How long a class takes over a pack of heretics with its basic attack alone, and what it takes from them (docs/design/combat.md "셋째 타"): on the surface at
## night, in a room of the first dungeon, or shut in with them in one of --where=<tiles wide>x<tiles high> walled there; no skill but the one of
## --skill (used whenever it is ready and the foe is near enough), no potion but the poison it is given. It is healed after every hit, so a fight always ends.
##   godot --headless --path . --script res://tools/pack_bot.gd -- [--classes=archer] [--seeds=1,2] [--where=night|room|7x7] [--foes=5] [--gear=silver]
##         [--third=0] [--poison=5] [--skill=ground_slam]
## --third is ThirdHit on or off; a game without it runs the same either way.

const TICK: float = 1.0 / Config.NET_TICK_RATE
const MAX_TICKS: int = 180 * Config.NET_TICK_RATE
## Who shoots draws off from anyone nearer than the first until nobody is within the second.
const NEAR_PX: float = 44.0
const FAR_PX: float = 84.0
const UNSEEN_PX: float = 1000.0  # whom he sees goes first
const KEEP_TICKS: int = 45  # he keeps to one foe, and to the next tile of his way, this long: a step more or less changes who is in sight
## So long within STILL_PX of one spot with nothing in hand: he is wedged in, and does something else for a while.
const STILL_TICKS: int = 60
const STILL_PX: float = 8.0
const FREE_TICKS: int = 40
## Nobody hurt for so long: whatever he does here is cut off each time (fire on his corner). He goes somewhere else, that long.
const VAIN_TICKS: int = 480
const LEAVE_TICKS: int = 90
const OFF_TICKS: int = 120  # he runs no longer than this without a shot
const DIRS: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1),
	Vector2i(1, -1)]

var where: String = "night"
var foes: int = 5
var gear: String = "silver"
var third: bool = true
var poison: int = 0
var skill: StringName = &""
var _failed: bool = false
var _shut: Rect2i = Rect2i()  # the walled room's floor in tiles
var _paths: AStarGrid2D
var _draws_off: bool = false
var _foe: HereticSim = null
var _foe_left: int = 0
var _was: Vector2 = Vector2.INF
var _still: int = 0
var _free_left: int = 0
var _free_way: Vector2i = Vector2i.ZERO
var _vain: int = 0
var _left_hp: int = 0
var _leaves: bool = false
var _off_ticks: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next: Vector2 = Vector2.INF
var _next_left: int = 0
var _weapon: StringName = &""


func _initialize() -> void:
	var classes: PackedStringArray = PackedStringArray(Config.CLASS_WEAPONS.keys())
	var seeds: PackedStringArray = ["1"]
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--classes": classes = value.split(",", false)
			"--seeds": seeds = value.split(",", false)
			"--where": where = value
			"--foes": foes = value.to_int()
			"--gear": gear = value
			"--third": third = value != "0"
			"--poison": poison = value.to_int()
			"--skill": skill = StringName(value)
	var wrong: String = _wrong(classes)
	if not wrong.is_empty():
		push_error("pack_bot: " + wrong)
		quit(1)
		return
	for c: String in classes:
		for s: String in seeds:
			await _fight(c, s.to_int())
	quit(int(_failed))


## What is wrong with the values given; "" nothing. A skill is one the bot can press for each class: of its choices, or key 1's.
func _wrong(classes: PackedStringArray) -> String:
	if where != "night" and where != "room" and (where.get_slice_count("x") != 2 or _room_size().x < 1 or _room_size().y < 1):
		return "--where=%s: night, room or <tiles wide>x<tiles high>" % where
	for c: String in classes:
		if not skill.is_empty() and not Skills.choices(c).has(skill) and Skills.kit_skill(c, Skills.Slot.IDENTITY) != skill:
			return "--skill=%s is none of the %s's" % [skill, c]
	return ""


func _room_size() -> Vector2i:
	var wide: String = where.get_slice("x", 0)
	var high: String = where.get_slice("x", 1)
	return Vector2i(wide.to_int(), high.to_int()) if wide.is_valid_int() and high.is_valid_int() else Vector2i.ZERO


func _fight(class_id: String, world_seed: int) -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--world=PackBot", "--no-save", "--seed=%d" % world_seed, "--class=%s" % class_id, "--time=night",
		"--weather=clear", "--save-dir=" + OS.get_temp_dir().path_join("evensong_pack_bot_%d" % OS.get_process_id())]))
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	if where != "night":
		main.travel(Config.MAP_DUNGEON)
	main.ensure_combat(main.current_map)
	var a: Arena = main.arenas[main.current_map]
	var p: Player = main.player
	Main.ready_kit(p, gear)
	if Config.CHOICE_ROWS.has(skill):
		p.skills.choice = skill
	if class_id == Potions.HERB_CLASS and poison > 0:
		p.inventory.add(&"potion_poison", poison, ItemDB.Grade.FINE)
	a.spawning = false
	a.heretics.clear()
	if "third" in a:  # ThirdHit, where the game has it
		var hits: RefCounted = a.get("third")
		hits.set("on", third)
	a.herd = null
	p.local_input = false
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([world_seed, where])  # the same ground and pack for every class, with and without
	_draws_off = false
	_foe = null
	_next = Vector2.INF
	_still = 0
	_free_left = 0
	_vain = 0
	_off_ticks = 0
	_rng.seed = world_seed
	_shut = _wall_in(a) if where.contains("x") else Rect2i()
	if where.contains("x") and not _shut.has_area():
		push_error("pack_bot: no room for %s in the dungeon of seed %d" % [where, world_seed])
		_failed = true
		return
	if not _place(a, p, rng):
		push_error("pack_bot: no ground on seed %d" % world_seed)
		_failed = true
		return
	var hurts: Array[int] = [0]
	p.hurt.connect(func(amount: int, _down: bool) -> void:
		hurts[0] += amount
		p.vitals.hp = Config.PLAYER_HP_MAX)
	p.vitals.hp = Config.PLAYER_HP_MAX
	_weapon = p.inventory.selected_stack().id
	var ticks: int = 0
	while ticks < MAX_TICKS and a.heretics.any(func(h: HereticSim) -> bool: return h.alive()):
		ticks += 1
		p.begin_tick()
		for h: HereticSim in a.heretics:
			h.home = h.pos  # they do not give him up
			h.alert_by = p.get_instance_id()
			h.alert_ticks = Config.HERETIC_ALERT_TICKS
		_act(a, p, Combat.attack_for(Gear.base(_weapon)))
		main.step_combat(TICK)
	print("PACK class=%s where=%s third=%d seed=%d seconds=%.1f taken=%d thirds=%d left=%d skill=%s walled=%d" % [class_id, where, int(third), world_seed, ticks * TICK, hurts[0],
		a.stat("third_hits"), a.alive_heretics(), skill, a.stat("walled")])
	root.remove_child(main)
	main.free()
	await process_frame


## Walls in a floor of `where`'s size, clear of the leader's room.
func _wall_in(a: Arena) -> Rect2i:
	var size: Vector2i = _room_size()
	for y: int in range(4, a.data.size.y - size.y - 4):
		for x: int in range(4, a.data.size.x - size.x - 4):
			var floor_: Rect2i = Rect2i(x, y, size.x, size.y)
			var all: Rect2i = floor_.grow(3)
			var free: bool = true
			for i: int in all.get_area():
				var c: Vector2i = all.position + Vector2i(i % all.size.x, i / all.size.x)
				free = free and not (a.boss != null and a.boss.room.holds(Arena.spawn_feet(c)))
			if not free:
				continue
			for i: int in all.get_area():
				var c: Vector2i = all.position + Vector2i(i % all.size.x, i / all.size.x)
				var open: bool = floor_.grow_side(SIDE_TOP, 1).has_point(c)  # the row under the wall is its face
				a.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE)
				a.data.set_value(WorldData.Layer.WALL, c, 0 if open else Walls.pack(Walls.KIND_ROCK, 0))
			return floor_
	return Rect2i()


## Open ground for him, and the pack in sight of it.
func _place(a: Arena, p: Player, rng: RandomNumberGenerator) -> bool:
	for turn: int in 4000:
		var cell: Vector2i = Vector2i(rng.randi_range(6, a.data.size.x - 7), rng.randi_range(6, a.data.size.y - 7))
		if _shut.has_area():
			cell = _shut.position + Vector2i(rng.randi_range(0, _shut.size.x - 1), rng.randi_range(0, _shut.size.y - 1))
		var at: Vector2 = Arena.spawn_feet(cell)
		if not Movement.can_stand(a.data, at) or a.boss != null and a.boss.room.holds(at) or at.distance_to(p.sim_position) < 200.0 and where == "night":
			continue
		var spots: PackedVector2Array = []
		for i: int in 60:
			var to: Vector2 = at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(32.0 if _shut.has_area() else 64.0, 112.0)
			if spots.size() < foes and Movement.can_stand(a.data, to) and Combat.line_clear(a.data, Combat.body_point(at), Combat.body_point(to)):
				spots.append(to)
		if spots.size() < foes:
			continue
		p.teleport(at)
		_paths = AStarGrid2D.new()
		_paths.region = Rect2i(Vector2i.ZERO, a.data.size)
		_paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_paths.update()
		for y: int in range(_paths.region.position.y, _paths.region.end.y):
			for x: int in range(_paths.region.position.x, _paths.region.end.x):
				if not Movement.can_stand(a.data, Arena.spawn_feet(Vector2i(x, y))):
					_paths.set_point_solid(Vector2i(x, y))
		for i: int in foes:
			var h: HereticSim = a.spawn_heretic(spots[i], a.roll_kind(rng.randi_range(1, 10000)))
			h.alert_by = p.get_instance_id()
		return true
	return false


func _act(a: Arena, p: Player, blow: Combat.Attack) -> void:
	_foe_left -= 1
	if _foe == null or not _foe.alive() or _foe_left <= 0:
		_foe = _pick(a, p)
		_foe_left = KEEP_TICKS
		_next = Vector2.INF
	var foe: HereticSim = _foe
	if foe == null:
		return
	var least: float = foe.pos.distance_to(p.sim_position)
	var melee: bool = blow.kind == Combat.Kind.MELEE
	var clear: bool = Combat.line_clear(p.data, Combat.body_point(p.sim_position), Combat.body_point(foe.pos))
	var mouse: Vector2 = Combat.body_centre(foe.pos)
	if melee:
		mouse = Combat.aim_origin(p.sim_position) + p.sim_position.direction_to(foe.pos) * 24.0
	var reaches: bool = clear and least <= (blow.reach - 3.0 if melee else blow.reach - 24.0)
	var bottle: int = -1
	for i: int in p.inventory.hotbar_size:
		var s: ItemStack = p.inventory.stack_at(i)
		if s != null and s.id == &"potion_poison":
			bottle = i
		if s != null and s.id == _weapon and p.action_anim < 0:
			p.inventory.select(i)
	var throws: bool = bottle >= 0 and p.action_anim < 0 and foe.poison_ticks <= 0 and least < 90.0 and clear and p.skills.cooldown(Skills.Slot.IDENTITY) <= 0
	if throws:
		p.inventory.select(bottle)
		mouse = foe.pos
	if not melee:
		var room: float = FAR_PX if _draws_off else NEAR_PX
		_draws_off = a.heretics.any(func(h: HereticSim) -> bool:
			return h.alive() and h.state in [HereticSim.State.CHASE, HereticSim.State.ATTACK] and h.pos.distance_to(p.sim_position) < room)
	_off_ticks = _off_ticks + 1 if _draws_off and p.action_anim < 0 else 0
	if _off_ticks > OFF_TICKS:
		_draws_off = false
		_off_ticks = OFF_TICKS  # till he has begun one
	_still += 1
	if p.action_anim >= 0 or p.sim_position.distance_to(_was) > STILL_PX:
		_still = 0
		_was = p.sim_position
	_free_left -= 1
	if _still > STILL_TICKS:
		_still = 0
		_free_left = FREE_TICKS
		_free_way = DIRS[_rng.randi_range(1, DIRS.size() - 1)]
		_leaves = false
	var hp: int = 0
	for h: HereticSim in a.heretics:
		hp += h.hp
	_vain = _vain + 1 if hp >= _left_hp else 0
	_left_hp = hp
	if _vain > VAIN_TICKS:
		_vain = 0
		_free_left = LEAVE_TICKS
		_free_way = _off(a, p)
		_leaves = true
	var way: Vector2i = Vector2i.ZERO
	var shoots: bool = reaches and not throws and not _draws_off
	if _draws_off and p.action_anim < 0:
		way = _off(a, p)
		shoots = way == Vector2i.ZERO and reaches  # nowhere to go: it shoots
	elif not reaches:
		way = _toward(p, foe.pos)
	var blow_near: bool = a.heretics.any(func(h: HereticSim) -> bool:
		return h.alive() and h.state == HereticSim.State.ATTACK and h.pos.distance_to(p.sim_position) < 30.0)
	if p.action_anim < 0 and _danger(a, p.sim_position) > 0.0:
		way = _best(p, func(at: Vector2) -> float: return -_danger(a, at) * 100.0 - at.distance_to(p.sim_position) * 0.1, 15.0)
		shoots = false
	var dash: bool = blow_near and p.action_anim < 0 and p.vitals.stamina >= Config.DASH_STAMINA
	if dash:
		way = _off(a, p)
		dash = way != Vector2i.ZERO
	elif melee and p.action_anim < 0 and clear and least > 26.0 and least < 72.0 and p.vitals.stamina >= 2 * Config.DASH_STAMINA:
		dash = true  # after who keeps away from him
	if _free_left > 0:
		shoots = reaches and not _leaves
		dash = false
		way = Vector2i.ZERO if shoots else _free_way
	var slot: int = Skills.Slot.CHOICE if p.skills.choice == skill else Skills.Slot.IDENTITY
	var casts: bool = not skill.is_empty() and clear and p.action_anim < 0 and not dash and least <= _skill_reach() and Skills.refusal(p, slot).is_empty()
	if casts:
		mouse = foe.pos
	p.tick_controls(way, mouse, true, shoots and not dash and not casts, shoots and not dash and not casts, TICK, dash, false, throws and not dash and not casts,
		slot if casts else -1)


func _skill_reach() -> float:
	for key: String in ["reach_px", "range_px", "radius_px"] as Array[String]:
		if Skills.num_f(skill, key) > 0.0:
			return Skills.num_f(skill, key) * 0.8
	return 0.0


## The nearest he sees, else the nearest.
static func _pick(a: Arena, p: Player) -> HereticSim:
	var best: HereticSim = null
	var least: float = INF
	for h: HereticSim in a.heretics:
		var far: float = h.pos.distance_to(p.sim_position)
		if not Combat.line_clear(p.data, Combat.body_point(p.sim_position), Combat.body_point(h.pos)):
			far += UNSEEN_PX
		if h.alive() and far < least:
			least = far
			best = h
	return best


## What comes down on feet at `at`: burning ground, a flask in the air, a bolt on its way there.
static func _danger(a: Arena, at: Vector2) -> float:
	var out: float = 0.0
	for f: Arena.Fire in a.fires + a.pools:
		out += 1.0 if f.pos.distance_to(at) <= f.radius + 3.0 else 0.0
	for f: Arena.Flask in a.bombs:
		out += 1.0 if f.target.distance_to(Combat.body_point(at)) <= 24.0 else 0.0
	for b: BossFight.Bolt in a.bolts:
		var on: Vector2 = Combat.body_point(at) - b.pos
		out += 1.0 if on.dot(b.dir) > 0.0 and on.length() < 90.0 and absf(on.cross(b.dir)) < 9.0 else 0.0
	return out


## Along the way round the walls to `to`.
func _toward(p: Player, to: Vector2) -> Vector2i:
	_next_left -= 1
	if _next == Vector2.INF or _next_left <= 0 or p.sim_position.distance_to(_next) < 3.0:
		var cells: Array[Vector2i] = _paths.get_id_path(Aim.feet_cell(p.sim_position), Aim.feet_cell(to), true)
		_next = Arena.spawn_feet(cells[1]) if cells.size() > 1 else to
		_next_left = KEEP_TICKS
	return _best(p, func(at: Vector2) -> float: return -at.distance_to(_next), 3.0)


## Where there is most room between him and all of them.
func _off(a: Arena, p: Player) -> Vector2i:
	return _best(p, func(at: Vector2) -> float:
		var room: float = 0.0
		for h: HereticSim in a.heretics:
			if h.alive():
				room -= 1000.0 / maxf(h.pos.distance_to(at), 4.0)
		return room, 36.0)


## The direction with the best `worth` where he would stand after `far` px of it (as far as he gets).
static func _best(p: Player, worth: Callable, far: float) -> Vector2i:
	var best: Vector2i = Vector2i.ZERO
	var most: float = -INF
	for d: Vector2i in DIRS.slice(1):
		var at: Vector2 = p.sim_position
		var gone: float = 0.0
		while gone < far and Movement.can_stand(p.data, at + Vector2(d).normalized() * 3.0):
			at += Vector2(d).normalized() * 3.0
			gone += 3.0
		var w: float = worth.call(at)
		if gone > 0.0 and w > most:
			most = w
			best = d
	return best
