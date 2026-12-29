extends SceneTree
## 2-3 (R79): solo fights against boss 2 (the corrupted saint), or with --boss=leader boss 1, played by a simple bot, to tune its HP (Config.BOSS2 /
## BOSS hp_base). Against the leader --gears takes "basic" too (the class's own first weapon, no armour made). Each fight is the
## real game offline (main.tscn, a world of its own seed, nothing written): --boss2's ready character (Main.ready_kit) against the room as it is.
##
##   godot --headless --path game --script res://tools/boss2_bot.gd -- [--boss=saint|leader] [--classes=paladin,archer] [--gears=iron,silver] [--seeds=1,2,3]
##         [--hp=2100] [--react=15] [--potions=3] [--water=3] [--herbs=0] [--poison=0] [--choice=spirit_herd] [--max-seconds=600] [--stats]
##
## Prints one "EVENSONG_BOT2 ..." line per fight and a table at the end (win / loss / time, seconds from its waking, damage taken, what it landed;
## RESET: the saint was left alone and healed, that fight's time says nothing).
## Exit 0 when every fight ran.
##
## The bot is an ordinary player, not a perfect one: it sees a warning `react` ticks after it starts, walks out of circles, beams, the slam and
## the pools, dashes when it is late (not every time), hits what it can reach (the called corrupted first, then the saint), steps back while the
## saint stands on a pool so that it walks off it (or pours holy water there when it is beside it), uses its class's skills (not the taunt: it is
## alone) and drinks below half HP. The miner brings the pillars down on it; the herbalist throws poison and makes his mist when he has the stuff.
## --potions: healing potions carried (the kit's 3), --water: holy water, --herbs / --poison: the herbalist's healing herbs and poison potions (the
## kit has none). --choice: a skill in slot 3 (give the classes that have it), used on the boss as soon as it is rested and reaches it.

const TICK: float = 1.0 / 60.0
const DIRS: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1),
	Vector2i(-1, 1), Vector2i(-1, -1)]
const LOOK: PackedInt32Array = [6, 14, 24, 36, 50]
const DRINK_BELOW: int = 50
const DASH_CHANCE: float = 0.7
const DASH_PX: float = 40.0  # Config.DASH_SPEED over DASH_TICKS

var classes: PackedStringArray = Config.CLASSES.duplicate()
var gears: PackedStringArray = Config.READY_GEAR.keys()
var seeds: PackedInt32Array = [1, 2, 3]
var boss_hp: int = 0
## Against the heretics' leader in the first dungeon instead of the saint.
var leader: bool = false
## The skill in slot 3 (Config.CHOICE_ROWS), used on the boss whenever it reaches it (none: as it was).
var choice: StringName = &""
var react: int = 15
var kit_potions: int = Config.BOSS2_TEST_KIT[&"potion_healing"]
var max_seconds: int = 600
## The kit's holy water, and what a herbalist brings of his own (healing herbs for the mist, poison he brewed: FINE, as his are).
var water: int = Config.BOSS2_TEST_KIT[&"holy_water"]
var herbs: int = 0
var poison: int = 0


## A warned blow: when it lands (ticks from now) and where it hurts.
class Threat:
	extends RefCounted
	var key: int = 0
	var left: int = 0
	var cost: float = 0.0
	var circle: bool = true
	var at: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var beam: BossFight.Beam = null

	func hurts(feet: Vector2) -> bool:
		if circle:
			return feet.distance_to(at) <= radius + 3.0
		var b: BossFight.Beam = beam
		var v: Vector2 = Combat.body_point(feet) - b.from
		var along: float = v.dot(b.dir)
		return along >= -3.0 and along <= b.length + 3.0 and absf(v.cross(b.dir)) <= b.half_width + 4.0


class Result:
	extends RefCounted
	var class_id: String = ""
	var gear: String = ""
	var world_seed: int = 0
	var what: String = "time"
	var seconds: float = 0.0
	var taken: int = 0
	var hurts: int = 0
	var potions: int = 0
	var boss_left: int = 0
	var half_at: float = -1.0
	var half_hp: int = 0
	## How often it went home and healed (its room left empty): such a fight's time says nothing.
	var resets: int = 0
	## What landed on the saint: blows, damage.
	var hits: int = 0
	var damage: int = 0

	func line() -> String:
		return "EVENSONG_BOT2 class=%s gear=%s seed=%d result=%s seconds=%.0f half_at=%.0f taken=%d hurts=%d potions=%d boss_hp=%d half_hp=%d resets=%d hits=%d dps=%.1f" % [
			class_id, gear, world_seed, what, seconds, half_at, taken, hurts, potions, boss_left, half_hp, resets, hits, damage / maxf(seconds, 1.0)]


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--classes":
				classes = value.split(",", false)
			"--gears":
				gears = value.split(",", false)
			"--seeds":
				seeds.clear()
				for s: String in value.split(",", false):
					seeds.append(s.to_int())
			"--choice":
				choice = StringName(value)
			"--boss":
				if value not in ["leader", "saint"]:
					push_error("boss2_bot: --boss=<leader|saint>, not %s" % value)
					quit(2)
					return
				leader = value == "leader"
			"--hp":
				boss_hp = value.to_int()
			"--potions":
				kit_potions = value.to_int()
			"--water":
				water = value.to_int()
			"--herbs":
				herbs = value.to_int()
			"--poison":
				poison = value.to_int()
			"--react":
				react = value.to_int()
			"--max-seconds":
				max_seconds = value.to_int()
	for gear: String in gears:
		if not Config.READY_GEAR.has(gear) and not (leader and gear == "basic"):
			push_error("boss2_bot: --gears=%s is not one of %s" % [gear, ", ".join(Config.READY_GEAR.keys()) + (", basic" if leader else "")])
			quit(2)
			return
	_run.call_deferred()


func _run() -> void:
	var results: Array[Result] = []
	for gear: String in gears:
		for c: String in classes:
			for s: int in seeds:
				var r: Result = await _fight(c, gear, s)
				if r == null:
					quit(1)
					return
				print(r.line())
				results.append(r)
	print("\nboss %s hp=%d react=%d potions=%d water=%d herbs=%d poison=%d\n| gear | class | %s | taken (mean) | hits a minute | damage a second |" % ["1" if leader else "2",
		boss_hp if boss_hp > 0 else int((Config.BOSS if leader else Config.BOSS2)["hp_base"]), react, kit_potions, water, herbs, poison,
		" | ".join(Array(seeds).map(func(s: int) -> String: return "seed %d" % s))])
	for gear: String in gears:
		for c: String in classes:
			var cells: PackedStringArray = []
			var taken: int = 0
			var hits: int = 0
			var damage: int = 0
			var seconds: float = 0.0
			for r: Result in results:
				if r.gear == gear and r.class_id == c:
					cells.append(("%s %.0fs" % [r.what, r.seconds] if r.what != "loss" else "loss %.0fs (%d left)" % [r.seconds, r.boss_left])
						+ (" RESET x%d" % r.resets if r.resets > 0 else ""))
					taken += r.taken
					hits += r.hits
					damage += r.damage
					seconds += r.seconds
			print("| %s | %s | %s | %d | %.0f | %.1f |" % [gear, c, " | ".join(cells), taken / maxi(cells.size(), 1), hits * 60.0 / maxf(seconds, 1.0),
				damage / maxf(seconds, 1.0)])
	quit(0)


func _fight(class_id: String, gear: String, world_seed: int) -> Result:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--world=Boss2Bot", "--no-save", "--seed=%d" % world_seed, "--class=%s" % class_id,
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_boss2_bot_%d" % OS.get_process_id())]))
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	var map: int = Config.MAP_DUNGEON if leader else Config.MAP_DUNGEON2
	main.put_test_boss(CliOptions.parse(PackedStringArray(["--test-boss"] if leader else ["--boss2", "--boss2-gear=%s" % gear])))
	var a: Arena = main.arenas[map]
	var f: BossFight = a.boss
	var p: Player = main.player
	if f == null or f.sim == null or main.current_map != map:
		push_error("boss2_bot: no boss on seed %d" % world_seed)
		return null
	if leader and gear in Config.READY_GEAR:
		Main.ready_kit(p, gear)
	elif leader:
		for i: int in p.inventory.hotbar_size:
			var s: ItemStack = p.inventory.stack_at(i)
			if s != null and s.id == Combat.class_weapon(p.class_id()):
				p.inventory.select(i)
	_carry(p.inventory, &"potion_healing", kit_potions)
	_carry(p.inventory, &"holy_water", water)
	if class_id == Potions.HERB_CLASS:
		_carry(p.inventory, Config.HERBALIST_MATERIAL_ITEM, herbs)
		_carry(p.inventory, &"potion_poison", poison, ItemDB.Grade.FINE)
	a.spawning = false
	a.heretics.clear()
	p.local_input = false
	p.skills.choice = choice
	var out: Result = Result.new()
	out.class_id = class_id
	out.gear = gear
	out.world_seed = world_seed
	var b: Brain = Brain.new(main, a, f, p, react, world_seed)
	p.hurt.connect(func(amount: int, _down: bool) -> void:
		out.taken += amount
		out.hurts += 1)
	for turn: int in 16:
		var at: Vector2 = f.sim.home + Vector2(0, 56).rotated(turn * TAU / 16)
		if f.room.holds(at) and Movement.can_stand(p.data, at):
			p.teleport(at)
			break
	var ticks: int = 0
	var all: int = 0
	while ticks < max_seconds * Config.NET_TICK_RATE and all < 2 * max_seconds * Config.NET_TICK_RATE:
		all += 1
		b.step()
		if f.sim.awake():
			if ticks == 0 and boss_hp > 0:
				f.sim.hp_max = boss_hp  # --hp: the whole fight (its half, the debris) reads hp_max
				f.sim.hp = boss_hp
			ticks += 1
		if f.sim.phase >= 2 and out.half_at < 0.0:
			out.half_at = ticks * TICK
			out.half_hp = f.sim.hp
		if not f.sim.alive():
			out.what = "win"
			break
		if not p.vitals.alive():
			out.what = "loss"
			break
	out.seconds = ticks * TICK
	out.potions = kit_potions - p.inventory.count_of(&"potion_healing")
	out.boss_left = f.sim.hp
	out.resets = f.stat("resets")
	out.hits = f.stat("boss_hits")
	out.damage = f.stat("boss_damage")
	if OS.get_cmdline_user_args().has("--stats"):  # what hit whom, for tuning
		print("EVENSONG_BOT2 spent=%s fight=%s arena=%s" % [b.spent, f.stats, a.stats])
	root.remove_child(main)
	main.free()
	await process_frame
	return out


## `n` of item `id` in the bag (its kit's count raised or lowered).
static func _carry(inv: Inventory, id: StringName, n: int, grade: int = -1) -> void:
	var have: int = inv.count_of(id)
	if n > have:
		inv.add(id, n - have, grade)
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		if have > n and s != null and s.id == id:
			have -= inv.remove(i, have - n)


class Brain:
	extends RefCounted
	var main: Main
	var a: Arena
	var f: BossFight
	var p: Player
	var react: int
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var weapon: StringName
	var melee: bool
	var blow: Combat.Attack
	## Ticks by what it did (--stats).
	var spent: Dictionary[String, int] = {}
	## Threats it decided to dash through or not (key -> yes).
	var dash_plan: Dictionary[int, bool] = {}

	func _init(p_main: Main, p_a: Arena, p_f: BossFight, p_p: Player, p_react: int, s: int) -> void:
		main = p_main
		a = p_a
		f = p_f
		p = p_p
		react = p_react
		rng.seed = hash([s, p.class_id()])
		weapon = p.inventory.selected_stack().id
		blow = Combat.attack_for(weapon)
		melee = blow.kind == Combat.Kind.MELEE

	func step() -> void:
		p.begin_tick()
		act()
		main.step_combat(TICK)

	## Its keys and mouse this tick.
	func act() -> void:
		var dir: Vector2i = Vector2i.ZERO
		var mouse: Vector2 = f.aim_point()
		var click: bool = false
		var dash: bool = false
		var identity: bool = false
		var skill: int = -1
		var threats: Array[Threat] = _threats()
		var foe: Vector2 = _foe()
		dir = _best_dir(threats, foe)
		var near: int = _in_danger(threats)
		for t: Threat in threats:
			if t.hurts(p.sim_position) and not p.vitals.dashing() and (t.left <= 8 or _walk_out(t) > t.left):
				if not dash_plan.has(t.key):
					dash_plan[t.key] = rng.randf() < DASH_CHANCE
				if not dash_plan[t.key] or dash:
					continue
				var out: Vector2i = _dash_dir(threats)
				if out != Vector2i.ZERO and (t.left <= 8 or not t.hurts(p.sim_position + Vector2(out).normalized() * DASH_PX)):
					dash = true
					dir = out
		if p.action_anim < 0 and not dash and near > _act_ticks() and not _blow_soon():
			var drink: int = _potion_slot()
			if drink >= 0 and p.vitals.hp <= DRINK_BELOW and near > 60:
				p.inventory.select(drink)
				click = true
				dir = Vector2i.ZERO
			else:
				_hold_weapon()
				var pick: int = _skill(foe)
				var pour: Vector2 = _pour_at() if f.warded() and _foe_is_boss(foe) else Vector2.INF
				var bottle: int = _slot_of(&"potion_poison")
				if bottle >= 0 and _throws_poison():
					p.inventory.select(bottle)
					identity = true
					mouse = f.sim.pos
				elif pour != Vector2.INF:
					p.inventory.select(_slot_of(&"holy_water"))
					click = true
					mouse = pour
					dir = Vector2i.ZERO
				elif pick >= 0:
					identity = pick == Skills.Slot.IDENTITY
					skill = pick if not identity else -1
					mouse = _skill_mouse(pick, foe)
				elif _reaches(foe):
					click = true
					mouse = _at(foe)
		var why: String = "act" if p.action_anim >= 0 else "dash" if dash else "danger" if near <= _act_ticks() else "soon" if _blow_soon() \
			else "stagger" if p.vitals.staggered() else "click" if click or skill >= 0 or identity else "reach_warded" if f.warded() else "reach"
		spent[why] = spent.get(why, 0) + 1
		p.tick_controls(dir, mouse, true, click, click, TICK, dash, false, identity, skill)

	## Ticks to walk straight out of threat `t`.
	func _walk_out(t: Threat) -> int:
		var px: float = t.radius + 4.0 - p.sim_position.distance_to(t.at) if t.circle else 14.0
		return ceili(px / (Config.WALK_SPEED * TICK)) + 2

	## Where a dash ends clear of what is coming (none: ZERO).
	func _dash_dir(threats: Array[Threat]) -> Vector2i:
		var best: Vector2i = Vector2i.ZERO
		var best_cost: float = INF
		for d: Vector2i in DIRS.slice(1):
			var to: Vector2 = p.sim_position + Vector2(d).normalized() * DASH_PX
			if not f.room.holds(to) or not Movement.can_stand(p.data, to):
				continue
			var cost: float = to.distance_to(f.room.floor_px().get_center()) * 0.05
			for t: Threat in threats:
				cost += t.cost if t.hurts(to) else 0.0
			for pool: Arena.Fire in a.pools:
				cost += 4.0 if pool.pos.distance_to(to) <= pool.radius else 0.0
			if cost < best_cost:
				best_cost = cost
				best = d
		return best

	## The saint is about to start something, or just did and it has not seen what: a fighter beside it keeps ready instead of swinging (with
	## the breath for a dash it still swings when the swing ends a dash before a slam started now would land).
	## An archer or a cleric is ready the same way once it has come close, and walks off.
	func _blow_soon() -> bool:
		if f.sim.stunned() or not melee and f.sim.pos.distance_to(p.sim_position) > 60.0:
			return false
		if f.sim.state == BossSim.State.ATTACK:
			return f.sim.state_ticks < react
		var swing: int = Player.action_ticks(ItemDB.get_def(weapon).action)
		var spare: int = BossSim.strike_tick(near_blow()) - 14 if p.vitals.stamina >= Config.DASH_STAMINA else 12
		return f.sim.state == BossSim.State.CHASE and f.sim.recover < swing - spare

	## The boss's blow round itself or before it, warned by its body alone (no circle or beam of its own).
	func near_blow() -> BossSim.Attack:
		return BossSim.Attack.SLAM if f.saint() else BossSim.Attack.CLEAVE

	## How long an attack holds it (ticks), and a little to walk off after.
	func _act_ticks() -> int:
		return Combat.impact_tick(weapon) + 14

	## The warnings it has seen by now.
	func _threats() -> Array[Threat]:
		var out: Array[Threat] = []
		for c: BossFight.Circle in f.circles:
			if not c.erupted and c.age >= react:
				var t: Threat = Threat.new()
				t.key = c.id
				t.left = c.left()
				t.cost = c.damage
				t.at = c.pos
				t.radius = c.radius
				out.append(t)
		for b: BossFight.Beam in f.beams:
			if not b.struck and b.age >= react:
				var t2: Threat = Threat.new()
				t2.key = -b.id
				t2.left = b.telegraph - b.age
				t2.cost = 20.0
				t2.circle = false
				t2.beam = b
				out.append(t2)
		for i: int in f.pillars.size():
			if f.pillars[i].falling >= 0:
				var t4: Threat = Threat.new()
				t4.key = 2000000 + i
				t4.left = f.pillars[i].falling
				t4.cost = 20.0
				t4.at = f.pillars[i].centre()
				t4.radius = f.pillars[i].fall_radius
				out.append(t4)
		for q: BossFight.Bolt in f.bolts + a.bolts + a.spits:
			if q.done:
				continue
			var line: BossFight.Beam = BossFight.Beam.new()  # the leader's bolts: the way each still flies
			line.from = q.pos
			line.dir = q.dir
			line.length = float(Config.BOSS_ATTACKS[&"volley"]["range_px"])
			line.half_width = 5.0
			var t5: Threat = Threat.new()
			t5.key = -500000 - q.id
			t5.left = maxi(roundi(q.pos.distance_to(Combat.body_point(p.sim_position)) / maxf(q.speed, 1.0) * 60.0) - 4, 0)
			t5.cost = q.damage
			t5.circle = false
			t5.beam = line
			out.append(t5)
		if f.sim.state == BossSim.State.ATTACK and f.sim.attack == near_blow() and f.sim.state_ticks >= react \
				and f.sim.state_ticks <= BossSim.strike_tick(near_blow()):
			var t3: Threat = Threat.new()
			t3.key = 1000000 + f.stat("attack_slam") + f.stat("attack_cleave")
			t3.left = BossSim.strike_tick(near_blow()) - f.sim.state_ticks
			t3.cost = 24.0
			t3.at = f.sim.pos
			t3.radius = BossSim.attack_num(BossSim.Attack.SLAM, "radius_px") if f.saint() \
				else BossSim.attack_num(BossSim.Attack.CLEAVE, "reach_px") + 2.0
			out.append(t3)
		return out

	## Ticks until the first threat that hurts where it stands (999: none).
	func _in_danger(threats: Array[Threat]) -> int:
		var best: int = 999
		for t: Threat in threats:
			if t.hurts(p.sim_position):
				best = mini(best, t.left)
		return best

	## The pillar the miner works on (-1: none, he fights the saint): one a blow from falling with the saint under it; else, while the saint is on a
	## pool (its blows halved), the nearest one not yet that far.
	func _pillar() -> int:
		if p.class_id() != "miner" or f.sim.stunned() or f.sim.exposed():
			return -1
		var best: int = -1
		var far: float = INF
		for i: int in f.pillars.size():
			var q: BossFight.Pillar = f.pillars[i]
			if not q.whole():
				continue
			var d: float = q.centre().distance_to(p.sim_position)
			if q.hits >= BossFight.Pillar.hits_per_state() * 3 - 1:
				if d > 60.0 or q.centre().distance_to(f.sim.pos) > q.fall_radius - 6.0:
					continue
				d -= 1000.0
			elif not f.warded() and d > 24.0:
				continue
			if d < far:
				far = d
				best = i
		return best

	## What to hit: the nearest called one close by, the miner's pillar, else the saint.
	func _foe() -> Vector2:
		var best: Vector2 = f.aim_point()
		var far: float = 100.0 if melee else 140.0
		for h: HereticSim in a.heretics:
			var d: float = h.pos.distance_to(p.sim_position)
			if h.alive() and d < far:
				far = d
				best = Combat.body_centre(h.pos)
		if best == f.aim_point():
			var i: int = _pillar()
			if i >= 0:
				return Combat.body_centre(f.pillars[i].centre())
		return best

	func _foe_is_boss(foe: Vector2) -> bool:
		return foe == f.aim_point()

	func _reaches(foe: Vector2) -> bool:
		if _foe_is_boss(foe) and not f.sim.alive():
			return false
		if melee:
			if _foe_is_boss(foe):
				return f.in_arc(p.sim_position, p.sim_position.direction_to(f.sim.pos), blow.reach, blow.arc_deg)
			var i: int = _pillar()
			if i >= 0 and foe == Combat.body_centre(f.pillars[i].centre()):
				return f.pillars_in_arc(p.sim_position, p.sim_position.direction_to(f.pillars[i].centre()), blow.reach, blow.arc_deg).has(i)
			return foe.distance_to(Combat.body_centre(p.sim_position)) <= blow.reach + 4.0
		return foe.distance_to(Combat.body_centre(p.sim_position)) <= blow.reach - 12.0 \
			and Combat.line_clear(p.data, p.sim_position, foe + Vector2(0, Config.BODY_HIT_HEIGHT_PX / 2.0))

	## The direction (or none) to walk now: of every direction walked for one of LOOK's times and then stood still, the one whose next moments
	## hurt least and end nearest to where it wants to stand.
	func _best_dir(threats: Array[Threat], foe: Vector2) -> Vector2i:
		var foe_feet: Vector2 = f.sim.pos if _foe_is_boss(foe) else foe + Vector2(0, Config.BODY_HIT_HEIGHT_PX / 2.0)
		var want: float = (38.0 if _blow_soon() else 18.0) if melee else 84.0
		if melee and not _foe_is_boss(foe):
			want = 26.0 if _pillar() < 0 else 16.0  # a called root stands in its pool
		var off_pool: bool = f.warded() and _foe_is_boss(foe) and f.sim.state != BossSim.State.ATTACK
		if off_pool:
			want = 46.0 if melee else 110.0
		var centre: Vector2 = f.room.floor_px().get_center()
		var inside: bool = f.room.holds(p.sim_position)  # a step or a dash through its door: back in
		var best: Vector2i = Vector2i.ZERO
		var best_cost: float = INF
		for d: Vector2i in DIRS:
			var v: Vector2 = Vector2(d).normalized() * Config.WALK_SPEED * TICK
			for stop: int in (LOOK if d != Vector2i.ZERO else PackedInt32Array([0])):
				var at: Vector2 = p.sim_position
				var cost: float = 0.0 if d == Vector2i.ZERO else 0.3
				var done: int = 0
				for look: int in LOOK:
					if look <= stop:
						var to: Vector2 = at + v * (look - done)
						if not Movement.can_stand(p.data, to) or (inside and not f.room.holds(to)):
							cost += 4.0 if done == 0 else 1.0
						else:
							at = to
					for t: Threat in threats:
						if t.left <= look and t.left > done and t.hurts(at):
							cost += t.cost * 10.0
						elif t.left > 50 and look == 50 and t.hurts(at):
							cost += t.cost * 2.0
					for pool: Arena.Fire in a.pools:
						if pool.pos.distance_to(at) <= pool.radius + 3.0:
							cost += 4.0 + (20.0 if look >= 24 else 0.0)
					for h: HereticSim in a.heretics:
						if h.alive() and h.kind == HereticSim.BLOATED and h.burst_in > 0 and h.pos.distance_to(at) < h.num("pool_radius_px") + 6.0:
							cost += 30.0
					done = look
				var gap: float = absf(at.distance_to(foe_feet) - want) if inside else at.distance_to(centre)
				cost += gap * 0.12 + at.distance_to(centre) * 0.01 + stop * 0.01
				if not melee and not Combat.line_clear(p.data, at, foe_feet):
					cost += 6.0
				if cost < best_cost:
					best_cost = cost
					best = d
		return best

	func _potion_slot() -> int:
		return _slot_of(&"potion_healing")

	func _slot_of(id: StringName) -> int:
		for i: int in p.inventory.hotbar_size:
			var s: ItemStack = p.inventory.stack_at(i)
			if s != null and s.id == id:
				return i
		return -1

	## The herbalist's bottle of poison: when the last one has worn off and the saint is in throwing range.
	func _throws_poison() -> bool:
		return p.class_id() == Potions.HERB_CLASS and f.sim.awake() and f.sim.poison_ticks <= 0 and not f.warded() \
			and Skills.refusal(p, Skills.Slot.IDENTITY).is_empty() and f.sim.pos.distance_to(p.sim_position) < Config.THROW_RANGE_PX \
			and Combat.line_clear(p.data, p.sim_position, Combat.body_point(f.sim.pos))

	## The point to pour holy water on so that the pools under the saint go (INF: none left, or out of reach).
	func _pour_at() -> Vector2:
		if _slot_of(&"holy_water") < 0:
			return Vector2.INF
		for pool: Arena.Fire in a.pools:
			if pool.pos.distance_to(f.sim.pos) > pool.radius:
				continue
			for d: Vector2i in DIRS:
				var c: Vector2i = Aim.feet_cell(pool.pos) + d
				if Purify.holy_water_refusal(p.data, p.sim_position, c).is_empty() \
						and Purify.pool_on(Vector3(pool.pos.x, pool.pos.y, pool.radius), Purify.holy_water_area(c)):
					return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE
		return Vector2.INF

	func _hold_weapon() -> void:
		for i: int in p.inventory.hotbar_size:
			var s: ItemStack = p.inventory.stack_at(i)
			if s != null and s.id == weapon:
				p.inventory.select(i)
				return

	## The skill key worth pressing now (-1: none).
	func _skill(foe: Vector2) -> int:
		for slot: int in [Skills.Slot.SIGNATURE, Skills.Slot.CHOICE, Skills.Slot.WEAPON, Skills.Slot.IDENTITY]:
			if not Skills.refusal(p, slot).is_empty():
				continue
			var id: StringName = Skills.slot_skill(p, slot)
			var near: float = f.sim.pos.distance_to(p.sim_position)
			if slot == Skills.Slot.CHOICE:
				var reach: float = Skills.num_f(id, "range_px")
				if reach <= 0.0:
					reach = Skills.num_f(id, "reach_px")
				if reach <= 0.0:
					reach = Skills.num_f(id, "radius_px") - 4.0  # round him
				if near > reach or f.warded() or id == Skills.STAR_RAIN and not a.casts.marked(p, f.sim):
					continue
				return slot
			match id:
				&"taunt", &"potion_throw":
					continue
				&"guardian_oath":
					if p.vitals.hp > 70:
						continue
				&"heal", &"blessing", &"healing_mist":
					if p.vitals.hp > 70:
						continue
				&"ground_slam":
					if near > Skills.num_f(id, "radius_px") - 4.0:
						continue
				&"rockfall", &"arrow_rain":
					if not _foe_is_boss(foe) or near > Skills.num_f(id, "range_px") or f.warded():
						continue
				_:
					if not _reaches(foe):
						continue
			return slot
		return -1

	func _skill_mouse(slot: int, foe: Vector2) -> Vector2:
		if slot == Skills.Slot.CHOICE:
			return f.sim.pos
		match Skills.kit_skill(p.class_id(), slot):
			&"heal", &"blessing", &"healing_mist", &"guardian_oath":
				return Combat.body_centre(p.sim_position)
			&"rockfall", &"arrow_rain":
				return f.sim.pos
		return _at(foe)

	## The cursor for a blow at `foe`: beside the saint a fighter points from his own middle at its feet's side (its figure's middle is over his head).
	func _at(foe: Vector2) -> Vector2:
		return Combat.aim_origin(p.sim_position) + p.sim_position.direction_to(f.sim.pos) * 24.0 if melee and _foe_is_boss(foe) else foe
