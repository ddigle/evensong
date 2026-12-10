extends SceneTree
## 2-3 (R79): solo fights against boss 2 (the corrupted saint) played by a simple bot, to tune its HP (Config.BOSS2 hp_base). Each fight is the
## real game offline (main.tscn, a world of its own seed, nothing written): --boss2's ready character (Main.ready_kit) against the room as it is.
##
##   godot --headless --path game --script res://tools/boss2_bot.gd -- [--classes=paladin,archer] [--gears=iron,silver] [--seeds=1,2,3]
##         [--hp=1500] [--react=15] [--potions=3] [--max-seconds=600] [--stats]
##
## Prints one "EVENSONG_BOT2 ..." line per fight and a table at the end (win / loss / time, seconds from its waking, damage taken, what it landed;
## RESET: the saint was left alone and healed, that fight's time says nothing).
## Exit 0 when every fight ran.
##
## The bot is an ordinary player, not a perfect one: it sees a warning `react` ticks after it starts, walks out of circles, beams, the slam and
## the pools, dashes when it is late (not every time), hits what it can reach (the called corrupted first, then the saint), steps back while the
## saint stands on a pool so that it walks off it, uses its class's skills and drinks below half HP. It
## pours no holy water, so a good player is faster. The miner's does bring the pillars down on it. --potions: healing potions carried (the kit's 3).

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
var react: int = 15
var kit_potions: int = Config.BOSS2_TEST_KIT[&"potion_healing"]
var max_seconds: int = 600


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
			"--hp":
				boss_hp = value.to_int()
			"--potions":
				kit_potions = value.to_int()
			"--react":
				react = value.to_int()
			"--max-seconds":
				max_seconds = value.to_int()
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
	print("\nboss 2 hp=%d react=%d potions=%d\n| gear | class | %s | taken (mean) | hits a minute | damage a second |" % [boss_hp if boss_hp > 0 else int(Config.BOSS2["hp_base"]), react, kit_potions,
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
	main.put_test_boss(CliOptions.parse(PackedStringArray(["--boss2", "--boss2-gear=%s" % gear])))
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	var f: BossFight = a.boss
	var p: Player = main.player
	if f == null or f.sim == null or main.current_map != Config.MAP_DUNGEON2:
		push_error("boss2_bot: no saint on seed %d" % world_seed)
		return null
	p.inventory.add(&"potion_healing", kit_potions - p.inventory.count_of(&"potion_healing"))
	a.spawning = false
	a.heretics.clear()
	p.local_input = false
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
				if pick >= 0:
					identity = pick == Skills.Slot.IDENTITY
					skill = pick if not identity else -1
					mouse = _skill_mouse(pick, foe)
				elif _reaches(foe):
					click = true
					mouse = foe
		var why: String = "act" if p.action_anim >= 0 else "dash" if dash else "danger" if near <= _act_ticks() else "soon" if _blow_soon() \
			else "stagger" if p.vitals.staggered() else "click" if click or skill >= 0 or identity else "reach_warded" if f.warded() else "reach"
		spent[why] = spent.get(why, 0) + 1
		p.begin_tick()
		p.tick_controls(dir, mouse, true, click, click, TICK, dash, false, identity, skill)
		main.step_combat(TICK)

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
	func _blow_soon() -> bool:
		if not melee or f.sim.stunned():
			return false
		if f.sim.state == BossSim.State.ATTACK:
			return f.sim.state_ticks < react
		var swing: int = Player.action_ticks(ItemDB.get_def(weapon).action)
		var spare: int = BossSim.strike_tick(BossSim.Attack.SLAM) - 14 if p.vitals.stamina >= Config.DASH_STAMINA else 12
		return f.sim.state == BossSim.State.CHASE and f.sim.recover < swing - spare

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
				t4.radius = Config.BOSS_PILLARS["fall_radius_px"]
				out.append(t4)
		if f.sim.state == BossSim.State.ATTACK and f.sim.attack == BossSim.Attack.SLAM and f.sim.state_ticks >= react \
				and f.sim.state_ticks <= BossSim.strike_tick(BossSim.Attack.SLAM):
			var t3: Threat = Threat.new()
			t3.key = 1000000 + f.stat("attack_slam")
			t3.left = BossSim.strike_tick(BossSim.Attack.SLAM) - f.sim.state_ticks
			t3.cost = 24.0
			t3.at = f.sim.pos
			t3.radius = BossSim.attack_num(BossSim.Attack.SLAM, "radius_px")
			out.append(t3)
		return out

	## Ticks until the first threat that hurts where it stands (999: none).
	func _in_danger(threats: Array[Threat]) -> int:
		var best: int = 999
		for t: Threat in threats:
			if t.hurts(p.sim_position):
				best = mini(best, t.left)
		return best

	## The pillar the miner works on (-1: none): the nearest whole one; on its last blow only while the saint stands under it.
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
				if q.centre().distance_to(f.sim.pos) > Config.BOSS_PILLARS["fall_radius_px"] - 8.0:
					continue
				d -= 1000.0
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
		var dir: Vector2 = (foe - Combat.body_centre(p.sim_position)).normalized()
		if melee:
			if _foe_is_boss(foe):
				return f.in_arc(p.sim_position, dir, blow.reach, blow.arc_deg)
			return foe.distance_to(Combat.body_centre(p.sim_position)) <= blow.reach + (0.0 if _pillar() >= 0 else 4.0)
		return foe.distance_to(Combat.body_centre(p.sim_position)) <= blow.reach - 12.0 \
			and Combat.line_clear(p.data, p.sim_position, foe + Vector2(0, Config.BODY_HIT_HEIGHT_PX / 2.0))

	## The direction (or none) whose next moments hurt least and end nearest to where it wants to stand.
	func _best_dir(threats: Array[Threat], foe: Vector2) -> Vector2i:
		var foe_feet: Vector2 = foe + Vector2(0, Config.BODY_HIT_HEIGHT_PX / 2.0)
		var want: float = (38.0 if _blow_soon() else 20.0) if melee else 84.0
		if melee and not _foe_is_boss(foe):
			want = 26.0  # a called root stands in its pool
		var off_pool: bool = f.warded() and _foe_is_boss(foe) and f.sim.state != BossSim.State.ATTACK
		if off_pool:
			want = 46.0 if melee else 110.0
		var centre: Vector2 = f.room.floor_px().get_center()
		var inside: bool = f.room.holds(p.sim_position)  # a step or a dash through its door: back in
		var best: Vector2i = Vector2i.ZERO
		var best_cost: float = INF
		for d: Vector2i in DIRS:
			var v: Vector2 = Vector2(d).normalized() * Config.WALK_SPEED * TICK
			var at: Vector2 = p.sim_position
			var cost: float = 0.0
			var done: int = 0
			for look: int in LOOK:
				var to: Vector2 = at + v * (look - done)
				if d != Vector2i.ZERO and (not Movement.can_stand(p.data, to) or (inside and not f.room.holds(to))):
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
			cost += gap * 0.12 + at.distance_to(centre) * 0.01
			if not melee and not Combat.line_clear(p.data, at, foe_feet):
				cost += 6.0
			if d == Vector2i.ZERO:
				cost -= 0.3
			if cost < best_cost:
				best_cost = cost
				best = d
		return best

	func _potion_slot() -> int:
		for i: int in p.inventory.hotbar_size:
			var s: ItemStack = p.inventory.stack_at(i)
			if s != null and s.id == &"potion_healing":
				return i
		return -1

	func _hold_weapon() -> void:
		for i: int in p.inventory.hotbar_size:
			var s: ItemStack = p.inventory.stack_at(i)
			if s != null and s.id == weapon:
				p.inventory.select(i)
				return

	## The skill key worth pressing now (-1: none).
	func _skill(foe: Vector2) -> int:
		for slot: int in [Skills.Slot.SIGNATURE, Skills.Slot.WEAPON, Skills.Slot.IDENTITY]:
			if not Skills.refusal(p, slot).is_empty():
				continue
			var id: StringName = Skills.kit_skill(p.class_id(), slot)
			var near: float = f.sim.pos.distance_to(p.sim_position)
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
		match Skills.kit_skill(p.class_id(), slot):
			&"heal", &"blessing", &"healing_mist", &"guardian_oath":
				return Combat.body_centre(p.sim_position)
			&"rockfall", &"arrow_rain":
				return f.sim.pos
		return foe
