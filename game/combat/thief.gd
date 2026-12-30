class_name Thief
extends RefCounted
## docs/design/combat.md "시프": the sixth class as a trial, alone and with --test-thief only. He is no member of Config.CLASSES, so no save, message,
## menu or bot knows him; what is his own stands here and in Config's THIEF_ rows, and the lookups a class goes through (Combat.class_weapon, attack_of,
## Skills.kit_skill, resource_cap, NamesKo.class_name_of) ask here first.
##
## His blades (Config.THIEF_GEAR: the plain ones, the iron and the silver) cut twice as often as a sword (Config.THIEF_PACE) and less each. Blades are counted by
## the swing, whether it meets anybody or not, and the count goes on from one foe to the next: only every second one staggers and pushes what it cuts
## (a priest's shield and an elite's body alike) and wears the blade, or whoever he cuts could hardly move. A leader feels neither, as ever.
## The run (연계) is his meter (SkillState.resource): every blade that meets somebody adds to it and each point of it makes the next blades cut deeper;
## it fades once he has met nobody for a while and is gone with any blow that takes HP. It stands where the others' third blow does, so his blades
## have none. With another weapon in hand he fights as anybody does.
##
## His skills (Config.THIEF_SKILLS): SLIP gets behind a foe, that is to the far side of it from him, on foot: his way there must be open to his feet, and
## while he is on it no blow lands on him and no dash ends it (slide). FLURRY is four blades in one action, each a blow of its own (landing); cut short, the
## rest do not come. Its second and fourth stagger, as a pair's second does. FINISHER spends the run on one foe; nobody there, nothing is spent.
## One of two for key 3 (Config.THIEF_CHOICES, with --test-choice too). CHAIN: his shadow goes from foe to foe (chain; ChoiceCasts lands its cuts) while he
## stands where he is (held). HUSK: for a while the first blow that would land on him lands on it (sheds).

const ID: String = "thief"
const SLIP: StringName = &"slip_behind"
const FLURRY: StringName = &"flurry"
const FINISHER: StringName = &"finisher"
const CHAIN: StringName = &"shadow_chain"
const HUSK: StringName = &"shed_skin"
## PROVISIONAL (IMPL): where he may stand behind a foe, the straight one first (degrees round it), and how close together his way is looked at (px).
const BEHIND_DEG: Array[float] = [0.0, 45.0, -45.0, 90.0, -90.0]
const WAY_STEP_PX: float = 4.0

static var _attack: Combat.Attack = null


## Whether `item` in the hand of `p` is one of his blades.
static func blades(p: Player, item: StringName) -> bool:
	return p != null and p.class_id() == ID and Gear.base(item) == Config.THIEF_WEAPON


static func attack() -> Combat.Attack:
	if _attack == null:
		_attack = Combat.Attack.new()
		_attack.item = Config.THIEF_WEAPON
		_attack.damage = Config.THIEF_DAMAGE
		_attack.reach = Config.THIEF_REACH_PX
		_attack.arc_deg = Config.THIEF_ARC_DEG
		_attack.hit_frame = Combat.attack_for(Config.THIEF_GEAR[Config.THIEF_WEAPON]).hit_frame  # he plays its swing
	return _attack


## What one blade of `stack` cuts at `run` points of the run: rounded once, or a point more or less on so small a number would eat the better blade.
static func damage(stack: ItemStack, run: int, base: int = Config.THIEF_DAMAGE) -> int:
	return roundi(Gear.attack_damage(stack, base * 100) * (100.0 + run * Config.THIEF_RUN_PCT) / 10000.0)


## Whether the blade `s` swings now is the second of its pair.
static func second(s: SkillState) -> bool:
	return s.blade == 1


## A blade of `p` was swung; `met`: it cut somebody.
static func swung(p: Player, met: bool) -> void:
	p.skills.blade = 1 - p.skills.blade
	if met:
		fed(p)


## A blade of `p` met somebody.
static func fed(p: Player) -> void:
	grow(p, next_adds(p.skills))
	p.skills.dashed = 0


## What the next blade that meets somebody adds to the run.
static func next_adds(s: SkillState) -> int:
	return Config.THIEF_DASH_RUN if s.dashed > 0 else Config.THIEF_RUN_PER_BLADE


## The run of `p` is `points` more (0: a blow landed that adds none), and its fading waits again. Filled from nothing it is a deed of his
## (Config.COLLECTION_TEST_ENTRIES), once till it is gone; with what FINISHER gives `back` nobody fills it.
static func grow(p: Player, points: int, back: bool = false) -> void:
	var s: SkillState = p.skills
	s.filled = s.filled and (back or s.resource > 0)
	s.since_hurt = 0
	s.decay_tick = 0
	s.gain(ID, points)
	if s.resource >= Config.THIEF_RUN_MOST and not s.filled and not back:
		s.filled = true
		Collection.deed(p, &"run")


## A dash of `p` began (Player.step_frame): the next can come as soon as it is over.
static func dashed(p: Player) -> void:
	if p.class_id() != ID:
		return
	p.vitals.dash_cooldown = Config.DASH_TICKS
	p.skills.dashed = Config.DASH_TICKS + Config.THIEF_DASH_TICKS


## One tick of the run (SkillState.tick): it fades once nobody was met for a while; who is down has none.
static func tick(s: SkillState, alive: bool) -> void:
	if not alive:
		s.resource = 0
		s.dashed = 0
		s.husk = 0
	s.dashed = maxi(s.dashed - 1, 0)
	s.husk = maxi(s.husk - 1, 0)
	if s.since_hurt < Config.THIEF_RUN_KEPT_TICKS:
		s.since_hurt += 1
		return
	s.decay_tick += 1
	if s.decay_tick >= Config.THIEF_RUN_FADE_TICKS:
		s.decay_tick = 0
		s.resource = maxi(s.resource - 1, 0)


## A blow took HP: the run is over. Returns what it was.
static func broken(s: SkillState) -> int:
	var had: int = s.resource
	s.resource = 0
	if had > 0:
		s.breaks += 1
		s.broke = had
	return had


## Whose clothes and signature class `class_id` is drawn in: his are not drawn yet.
static func look(class_id: String) -> String:
	return Config.THIEF_LOOK if class_id == ID else class_id


# --- his skills -----------------------------------------------------------------------------------------------------------------------------

## What skill `id` of player `p` does before the zeal, with `spent` points of the run spent on it (FINISHER): the flurry with the blade in hand (`held`),
## the others with the best in his bag, as the other classes' are.
static func skill_damage(p: Player, id: StringName, spent: int = 0, held: ItemStack = null) -> int:
	var base: int = Skills.num_i(id, "damage")
	if id == FLURRY:
		return damage(held if p.gear_on else null, p.skills.resource, base)
	if id == FINISHER:
		return roundi(Skills.class_damage(p, base * 100 + spent * Skills.num_i(id, "damage_per_run_pct")) / 100.0)
	return roundi(Skills.class_damage(p, base * 100) * (100.0 + p.skills.resource * Config.THIEF_RUN_PCT) / 10000.0)


## The tick on which a blow of skill `id` lands: the last one that has by tick `tick` of the action, before the first that one.
static func landing(id: StringName, tick: int) -> int:
	var first: int = Skills.impact_tick(id)
	var every: int = Skills.num_i(id, "cut_ticks")
	return first + clampi((tick - first) / every, 0, Skills.num_i(id, "cuts") - 1) * every if every > 0 else first


## What the cuts of CHAIN take, the first first, before the zeal: no run in it, and the best blade in his bag.
static func chain_blows(p: Player) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i: int in Skills.num_i(CHAIN, "most"):
		out.append(Skills.class_damage(p, Skills.num_i(CHAIN, "damage") + i * Skills.num_i(CHAIN, "deeper")))
	return out


## Whom his shadow would cut with the mouse at `cursor`, in their order: the foe nearest it (or the one he pressed for) in his sight, then ever the one
## nearest to the last and in sight of that. Nobody twice, however few there are; no beast is one of them.
static func chain(a: Arena, p: Player, cursor: Vector2) -> Array[Object]:
	var out: Array[Object] = []
	var left: Array[Object] = _foes(a, p) if a != null else [] as Array[Object]
	left = left.filter(func(foe: Object) -> bool: return not foe is CreatureSim)
	var first: Object = _live(p.action_skill_target) if p.action_skill == CHAIN else null
	if first == null or not left.has(first):
		first = _nearest(a, p, left, p.sim_position, Skills.num_f(CHAIN, "range_px"), func(foe: Object) -> float: return _off(cursor, foe))
	while first != null and out.size() < Skills.num_i(CHAIN, "most"):
		out.append(first)
		left.erase(first)
		var from: Vector2 = _feet(first)
		first = _nearest(a, p, left, from, Skills.num_f(CHAIN, "link_px"), func(foe: Object) -> float: return _feet(foe).distance_to(from))
	return out


## The one of `foes` within `reach` of `from`, with nothing between, that `far` says is the nearest (null: none).
static func _nearest(a: Arena, p: Player, foes: Array[Object], from: Vector2, reach: float, far: Callable) -> Object:
	var best: Object = null
	var best_far: float = INF
	for foe: Object in foes:
		var at: float = far.call(foe)
		if at < best_far and _feet(foe).distance_to(from) <= reach + _girth(a, foe) and Combat.ground_clear(p.data, from, _feet(foe)):
			best = foe
			best_far = at
	return best


## CHAIN's key pressed with the mouse at `cursor`: whom his shadow goes to first, or why not.
static func pick_first(p: Player, cursor: Vector2, r: Skills.Prepared) -> void:
	var foes: Array[Object] = chain(_fight(p), p, cursor)
	r.throw_to = cursor.round()
	if foes.is_empty():
		r.why = Skills.WHY_NONE_IN_REACH
	else:
		r.foe = foes[0].get_instance_id()


## SLIP's key pressed with the mouse at `cursor`: the foe nearest it he can get behind and the place he would stand (Skills.Prepared.foe, throw_to), or why not.
static func pick(p: Player, cursor: Vector2, r: Skills.Prepared) -> void:
	var a: Arena = _fight(p)
	var near: Array[Array] = []
	for foe: Object in (_foes(a, p) if a != null else [] as Array[Object]):
		var feet: Vector2 = _feet(foe)
		var off: float = _off(cursor, foe)
		if off <= Config.SKILL_GRAB_RADIUS_PX and feet.distance_to(p.sim_position) <= Skills.num_f(SLIP, "range_px") and Combat.ground_clear(p.data, p.sim_position, feet):
			near.append([off, foe.get_instance_id(), foe])
	near.sort()
	r.why = Skills.WHY_NO_FOE if near.is_empty() else Skills.WHY_NO_ROOM
	for row: Array in near:
		var foe: Object = row[2]
		var past: float = Skills.num_f(SLIP, "past_px") + _girth(a, foe)
		var at: Vector2 = behind(p, _feet(foe), past)
		if at != Vector2.INF:
			r.why = ""
			r.foe = foe.get_instance_id()
			r.throw_to = at
			return


## Where `p` would stand `past` px behind a foe at `feet` (INF: nowhere he can walk to straight).
static func behind(p: Player, feet: Vector2, past: float) -> Vector2:
	var way: Vector2 = (feet - p.sim_position).normalized() if feet != p.sim_position else Vector2(PlayerSim.facing_vector(p.facing))
	for turn: float in BEHIND_DEG:
		var at: Vector2 = (feet + way.rotated(deg_to_rad(turn)) * past).round()
		if Combat.ground_clear(p.data, feet, at) and _walks(p.data, p.sim_position, at):
			return at
	return Vector2.INF


static func _walks(data: WorldData, from: Vector2, to: Vector2) -> bool:
	var steps: int = maxi(ceili(from.distance_to(to) / WAY_STEP_PX), 1)
	return range(1, steps + 1).all(func(i: int) -> bool: return Movement.can_stand(data, from.lerp(to, float(i) / steps)))


## Whether `p` is on his way behind a foe.
static func sliding(p: Player) -> bool:
	return p.action_skill == SLIP and p.action_anim >= 0 and p.action_tick < Skills.impact_tick(SLIP)


## Whether his last tick was one of that way, the one that ends it too.
static func slid(p: Player) -> bool:
	return p.action_skill == SLIP and p.action_anim >= 0 and p.action_tick > 0 and p.action_tick <= Skills.impact_tick(SLIP)


## One tick of what only he does (Player.step_frame, after the tick itself).
static func step(p: Player) -> void:
	slide(p)
	_hold(p)
	if p.skills.shed_due:
		p.skills.shed_due = false
		_flinch(p)


## Whether no dash gets him out of what he does: on his way behind a foe, or while his shadow cuts.
static func bound(p: Player) -> bool:
	return sliding(p) or p.action_skill == CHAIN and p.mid_action() and p.action_tick >= Skills.impact_tick(CHAIN)


## One tick of him while his shadow cuts: from its first cut on no blow lands on him, and once it is through he is free.
static func _hold(p: Player) -> void:
	if p.action_skill != CHAIN or p.action_anim < 0 or p.action_tick < Skills.impact_tick(CHAIN) + Skills.num_i(CHAIN, "delay_ticks") - 1:
		return
	p.vitals.invuln_ticks = maxi(p.vitals.invuln_ticks, 1)
	var a: Arena = _fight(p)
	if p.action_tick >= Skills.num_i(CHAIN, "held_ticks") and (a == null or not a.casts.chaining(p.get_instance_id())):
		p.action_tick = Player.action_ticks(p.action_anim) - 1


## A foe's blow would land on `p` now (Player.take_hit): whether his husk takes it. What the ground does (`pool`, a fire's pulse) is none, as it does
## not break the run either; one he dashes through leaves the husk on him.
static func sheds(p: Player, pool: bool) -> bool:
	if p.skills.husk <= 0 or pool or Arena.pulsing or not p.vitals.alive() or p.vitals.invulnerable():
		return false
	p.skills.husk = 0
	p.skills.sheds += 1
	p.skills.shed_due = true
	p.vitals.invuln_ticks = Config.HURT_INVULN_TICKS
	return true


## The foes about him start back from the husk that broke: a tick later, for the blow it took was one of theirs, not over yet.
static func _flinch(p: Player) -> void:
	var a: Arena = _fight(p)
	if a == null:
		return
	for foe: Object in _foes(a, p):
		if foe is HereticSim and _feet(foe).distance_to(p.sim_position) <= Skills.num_f(HUSK, "near_px"):
			a.stun_heretic(foe as HereticSim, Skills.num_i(HUSK, "stun_ticks"))


## One tick of that way (his feet are locked in it): he is there on the tick that lands, and looks at the foe.
static func slide(p: Player) -> void:
	var land_at: int = Skills.impact_tick(SLIP)
	if p.action_skill != SLIP or p.action_anim < 0 or p.action_tick > land_at:
		return
	var left: int = (land_at - p.action_tick) / p.pace() + 1
	if p.action_tick == 0:
		p.vitals.invuln_ticks = maxi(p.vitals.invuln_ticks, left - 1)
		return
	p.sim_position = p.action_target if left == 1 else p.sim_position + (p.action_target - p.sim_position) / left
	var foe: Object = _live(p.action_skill_target)
	if foe != null:
		p.facing = Aim.facing(_feet(foe) - p.sim_position, p.facing)


## A blow of skill `id` lands (Skills.land). Returns whether its cooldown starts now.
static func land(p: Player, id: StringName, a: Arena, r: Skills.Landed) -> bool:
	match id:
		SLIP:
			var foe: Object = _live(p.action_skill_target)
			if foe != null and _feet(foe).distance_to(p.sim_position) <= Skills.num_f(SLIP, "reach_px") and Combat.ground_clear(p.data, p.sim_position, _feet(foe)):
				p.action_aim = Combat.aim_code(_feet(foe) - p.sim_position)
				r.damage = Prayer.zeal_damage(skill_damage(p, SLIP), p)
				_strike(a, p, foe, r)
				fed(p)
				if not foe is CreatureSim:
					Collection.deed(p, &"behind", 1, foe)
			r.wore = Skills.wear_class_weapon(p)
			return true
		FLURRY:
			var cut: int = (p.action_tick - Skills.impact_tick(FLURRY)) / Skills.num_i(FLURRY, "cut_ticks")
			r.damage = Prayer.zeal_damage(skill_damage(p, FLURRY, 0, Skills.weapon_stack(p)), p)
			r.hits = a.melee_skill(p, p.action_aim, r.damage, Skills.num_f(FLURRY, "reach_px"), Skills.num_f(FLURRY, "arc_deg"), 0, 0, 0, -1, r.edits, cut % 2 == 1)
			if r.hits > 0:
				fed(p)
			if cut == 0:
				r.wore = Skills.wear_weapon(p)
			return cut == 0
		FINISHER:
			var foe: Object = _before(a, p)
			if foe == null:
				r.why = Skills.WHY_NONE_IN_REACH
				return false
			r.spent = Skills.spend_signature(p)
			if r.spent <= 0:
				r.why = Skills.WHY_RESOURCE
				return false
			r.damage = Prayer.zeal_damage(skill_damage(p, FINISHER, r.spent), p)
			a.show_arc(Arena.BurstKind.CRUSH, p, p.action_aim, Skills.num_f(FINISHER, "reach_px"), Skills.num_f(FINISHER, "arc_deg"))
			_strike(a, p, foe, r)
			if foe is HereticSim:
				var h: HereticSim = foe
				a.knock_heretic(h, h.pos - p.sim_position, Combat.aim_vector(p.action_aim))
			var felled: bool = _live(foe.get_instance_id()) == null
			grow(p, r.spent * Skills.num_i(FINISHER, "back_pct") / 100 if felled else 0, true)
			if felled and not foe is CreatureSim:
				Collection.deed(p, &"finish", 1, foe)
			r.wore = Skills.wear_class_weapon(p)
			return true
		CHAIN:
			r.cast = a.casts.begin(CHAIN, p, 0)
			if r.cast == null:
				r.why = Skills.WHY_NONE_IN_REACH
				return false
			for much: int in chain_blows(p):
				r.cast.blows.append(Prayer.zeal_damage(much, p))
			r.damage = r.cast.blows[0]
			r.wore = Skills.wear_class_weapon(p)
			return true
		HUSK:
			p.skills.husk = Skills.num_i(HUSK, "husk_ticks")
			return true
	return false


## The nearest foe a blow of FINISHER reaches (null: none).
static func _before(a: Arena, p: Player) -> Object:
	var best: Object = null
	for foe: Object in _foes(a, p):
		var reach: float = Skills.num_f(FINISHER, "reach_px") + _girth(a, foe)
		if Combat.melee_hits(p.data, p.sim_position, Combat.aim_vector(p.action_aim), _feet(foe), reach, Skills.num_f(FINISHER, "arc_deg")) \
				and (best == null or _feet(foe).distance_to(p.sim_position) < _feet(best).distance_to(p.sim_position)):
			best = foe
	return best


static func _strike(a: Arena, p: Player, foe: Object, r: Skills.Landed) -> void:
	r.hits = 1
	a.striking = HereticSim.Struck.HAND_SKILL
	if foe is HereticSim:
		a.hit_heretic(foe as HereticSim, r.damage, p.get_instance_id())
	elif foe is CreatureSim:
		a.hit_creature(foe as CreatureSim, r.damage, p.get_instance_id())
	else:
		a.boss.hit(r.damage, p.get_instance_id())
		r.edits.append_array(a.boss.take_edits())
	a.striking = HereticSim.Struck.AFAR


## The fight of the map he is on (null: none).
static func _fight(p: Player) -> Arena:
	return p.arena_provider.call() if p.arena_provider.is_valid() else null


## Whom he can hurt on the map of `a`: the live heretics, the animals but the rare ones (the archer's), the leader.
static func _foes(a: Arena, p: Player) -> Array[Object]:
	var out: Array[Object] = []
	out.append_array(a.heretics.filter(func(h: HereticSim) -> bool: return h.alive()))
	out.append_array(a.hunted().filter(func(c: CreatureSim) -> bool: return c.alive() and not Creatures.shut_out(c, p.get_instance_id())))
	if a.boss != null and a.boss.sim != null and a.boss.sim.open_to_hits():
		out.append(a.boss.sim)
	return out


## The foe with instance id `id` (null: gone or dead).
static func _live(id: int) -> Object:
	var foe: Object = instance_from_id(id) if id != 0 and is_instance_id_valid(id) else null
	if foe is HereticSim:
		return foe if (foe as HereticSim).alive() else null
	if foe is CreatureSim:
		return foe if (foe as CreatureSim).alive() else null
	return foe if foe is BossSim and (foe as BossSim).open_to_hits() else null


static func _feet(foe: Object) -> Vector2:
	if foe is HereticSim:
		return (foe as HereticSim).pos
	return (foe as CreatureSim).pos if foe is CreatureSim else (foe as BossSim).pos


## How much farther than its feet a blow meets it.
static func _girth(a: Arena, foe: Object) -> float:
	return a.boss.sim.own("melee_bonus_px") if foe is BossSim else 0.0


## How far `cursor` is from the body of `foe`.
static func _off(cursor: Vector2, foe: Object) -> float:
	var feet: Vector2 = _feet(foe)
	return Geometry2D.get_closest_point_to_segment(cursor, feet, feet + Combat.lifted(_height(foe))).distance_to(cursor)


static func _height(foe: Object) -> float:
	if foe is CreatureSim:
		return (foe as CreatureSim).num_f("hit_height_px")
	return (foe as BossSim).own("hit_height_px") if foe is BossSim else Config.BODY_HIT_HEIGHT_PX
