extends "res://tests/base_test.gd"
## M7a, tier-1 gear and durability (offline first; ● gameplay-design §3.5 / §3.0 R11 tier 1 anyone's at the anvil, ● §2.6
## R12 death = durability damage + some items dropped; the numbers and rules PROVISIONAL, README "임시값" M7a): the tier-1
## weapon of every class (its base's attack shape, Config.GEAR_T1_DAMAGE_PCT of its damage, written out here), the tier-1
## pickaxe mining exactly as the pickaxe (the same world after the same swings) and the tier-1 sickle harvesting, the
## armour (equip / swap / take off for all five classes, its defence on a heretic's knife, poison untouched), durability
## (use wear per attack, none for mining, armour wear per landed hit, the death wear of what was on with the bag
## rule unchanged, broken = base stats, repair at the anvil restores the most worn, the debug drop keeps worn gear),
## main.tscn (an attack lands tier-1 damage and wears the weapon, a click puts armour on, the armour slot takes it off, a
## death wears the gear), a session (no tier-1 damage, no wear, no armour until M7c) and determinism.
## 2-3 (● gameplay-design §7 R79): the silver gear (tier 2): each weapon's basic attack and weapon skill at 200%, its mining, harvesting, pillar
## blows and root digging as its base's, wear, broken, death, repair and recipes; the armour's defence (its steadiness: test_steady.gd).

const C := preload("res://tests/test_combat.gd")
const SessionHostScript := preload("res://net/session_host.gd")
const TICK: float = 1.0 / 60.0

## Written out: class -> [basic weapon, tier-1 weapon, basic damage, tier-1 damage].
const CLASS_GEAR: Dictionary[String, Array] = {
	"paladin": [&"sword", &"sword_t1", 14, 21],
	"archer": [&"bow", &"bow_t1", 12, 18],
	"cleric": [&"holy_light", &"holy_light_t1", 10, 15],
	"miner": [&"pickaxe", &"pickaxe_t1", 10, 15],
	"herbalist": [&"sickle", &"sickle_t1", 10, 15],  # R84: the sickle 8 -> 10
}

## 2-3 (● R79), written out: class -> [silver weapon, its damage]; item -> its repair material.
const CLASS_SILVER: Dictionary[String, Array] = {
	"paladin": [&"sword_t2", 28], "archer": [&"bow_t2", 24], "cleric": [&"holy_light_t2", 20], "miner": [&"pickaxe_t2", 20], "herbalist": [&"sickle_t2", 20],
}
## R84: one silver ingot (was iron or copper, two).
const SILVER_REPAIRS: Dictionary[StringName, StringName] = {
	&"sword_t2": &"ingot_silver", &"pickaxe_t2": &"ingot_silver", &"armor_t2": &"ingot_silver", &"hat_t2": &"ingot_silver",
	&"bow_t2": &"ingot_silver", &"holy_light_t2": &"ingot_silver", &"sickle_t2": &"ingot_silver",
}

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_silver()
	await _check_silver_in_main()
	_check_tables()
	_check_damage()
	_check_mining_and_harvest()
	_check_equip()
	_check_parts()
	_check_defence()
	_check_wear()
	_check_death_wear()
	_check_compare()
	_check_betters()
	_check_to_repair()
	_check_first_silver()
	_check_repair()
	_check_broken()
	await _check_main()
	_check_words()
	await _check_shows()
	await _check_shows_on_the_new_map()
	await _check_main_mining()
	_check_session()
	_check_determinism()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	_nodes.append(p)
	return p


static func open_world(size: Vector2i = Vector2i(40, 20)) -> WorldData:
	var d: WorldData = WorldData.new(size)
	d.map_id = Config.MAP_DUNGEON
	return d


func _check_tables() -> void:
	for c: String in CLASS_GEAR:
		var g: Array = CLASS_GEAR[c]
		var basic: StringName = g[0]
		var t1: StringName = g[1]
		var bd: int = g[2]
		var td: int = g[3]
		check_eq(Combat.class_weapon(c), basic, "%s's basic weapon" % c)
		check_eq(Gear.base(t1), basic, "%s's tier-1 weapon stands for its basic one" % c)
		check_eq(Gear.tier(t1), 1, "%s tier 1" % t1)
		check_eq(Gear.tier(basic), 0, "%s tier 0" % basic)
		check(Combat.attack_for(t1) == Combat.attack_for(basic), "%s attacks with its base's attack (shape, frame)" % t1)
		check_eq(Combat.impact_tick(t1), Combat.impact_tick(basic), "%s lands on its base's frame" % t1)
		check_eq(Player.impact_tick_of(t1, ItemDB.get_def(t1).action), Player.impact_tick_of(basic, ItemDB.get_def(basic).action),
			"%s: the player's impact tick too" % t1)
		check_eq(Combat.attack_for(basic).damage, bd, "%s basic damage %d" % [basic, bd])
		check_eq(Gear.attack_damage(ItemStack.new(t1, 1, 0), bd), td, "%s tier-1 damage %d (150%%)" % [t1, td])
		check_eq(Gear.attack_damage(ItemStack.new(basic, 1, 0), bd), bd, "%s keeps its damage" % basic)
		check_eq(Gear.max_durability(t1), 120, "%s 120 durability" % t1)
		check_eq(Gear.max_durability(basic), 0, "%s has no durability (the basic kit never wears)" % basic)
		check(Crafting.recipe(StringName("repair_%s" % t1)) != null, "%s can be repaired" % t1)
	check_eq(Gear.max_durability(&"armor_t1"), 100, "the armour 100")
	check(Gear.is_armor(&"armor_t1") and not Gear.is_armor(&"sword_t1"), "armour is armour")
	for id: StringName in [&"pickaxe", &"hoe", &"watering_can", &"torch", &"stone_a", &"potion_healing"]:
		check_eq(Gear.max_durability(id), 0, "%s has no durability" % id)
	check_eq(Gear.death_wear_points(&"sword_t1"), 24, "a death takes 20% of 120 = 24")
	check_eq(Gear.death_wear_points(&"armor_t1"), 20, "and 20 of the armour's 100")


## 2-3 (● R79): the silver gear against the rules (the arena, the skills, the tables; main.tscn below).
func _check_silver() -> void:
	for c: String in CLASS_SILVER:
		var item: StringName = CLASS_SILVER[c][0]
		var want: int = CLASS_SILVER[c][1]
		var basic: StringName = CLASS_GEAR[c][0]
		var t1: StringName = CLASS_GEAR[c][1]
		check(Gear.base(item) == basic and Gear.tier(item) == 2 and ItemDB.get_def(item).action == ItemDB.get_def(basic).action, "%s stands for %s, tier 2" % [item, basic])
		check(Combat.attack_for(item) == Combat.attack_for(basic) and Combat.impact_tick(item) == Combat.impact_tick(basic), "%s: its base's attack and frame" % item)
		check(Gear.max_durability(item) > Gear.max_durability(t1), "%s lasts longer than %s (%d)" % [item, t1, Gear.max_durability(item)])
		# the basic attack
		var d: WorldData = open_world()
		var a: Arena = Arena.new()
		a.setup(d, 1)
		a.spawning = false
		var p: Player = player(d, c, Arena.spawn_feet(Vector2i(5, 10)))
		p.gear_on = true
		p.inventory.add(item, 1)
		p.inventory.select(0)
		var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(14, 0))
		a.player_attack(p, item, Combat.aim_code(Vector2.RIGHT), [], 255, Gear.attack_damage(p.inventory.stack_at(0), Combat.attack_for(item).damage))
		var none: Array[Player] = []
		for t: int in 40:
			if h.hp < Config.HERETIC_HP:
				break
			a.step(none)
		check_eq(Config.HERETIC_HP - h.hp, want, "%s with %s: %d" % [c, item, want])
		# the weapon skill's rule, its wear, broken
		var id: StringName = Config.SKILL_BY_WEAPON[Combat.class_weapon(c)]
		p.action_slot = 0
		check_eq(Skills.weapon_damage(p, Skills.num_i(id, "damage")), Skills.num_i(id, "damage") * 2, "%s: %s lands 200%%" % [c, id])
		check(Skills.wear_weapon(p) and p.inventory.stack_at(0).durability == Gear.max_durability(item) - Config.GEAR_WEAR_PER_ATTACK, "%s: and wears it" % c)
		p.inventory.stack_at(0).durability = 0
		check(Skills.weapon_damage(p, 10) == 10 and Gear.attack_damage(p.inventory.stack_at(0), 14) == 14, "%s broken: the base damage" % item)
		var rec: Crafting.Recipe = Crafting.recipe(item)
		check(rec.station == Crafting.ANVIL and rec.classes.is_empty() and rec.inputs[0].item == &"ingot_silver", "%s: anyone's, at the anvil, of silver" % item)
	var smelt: Crafting.Recipe = Crafting.recipe(&"ingot_silver")
	check(smelt.station == Crafting.ANVIL and smelt.inputs.size() == 1 and smelt.inputs[0].item == &"ore_silver" and smelt.inputs[0].count == 1, "one ore an ingot")
	# mining, harvesting, a pillar, a root
	var m: WorldData = open_world()
	m.set_value(WorldData.Layer.WALL, Vector2i(10, 5), Walls.pack(Walls.KIND_ROCK, 0))
	check(Combat.is_mining_swing(m, &"pickaxe_t2", Vector2i(10, 5)) and not Combat.is_mining_swing(m, &"sword_t2", Vector2i(10, 5)), "the silver pickaxe mines, a silver sword does not")
	var farm: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var f: Vector2i = Vector2i(58, 49)
	farm.set_value(WorldData.Layer.FLOOR, f, Terrain.SOIL)
	farm.set_value(WorldData.Layer.VEGETATION, f, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value())
	check(Farming.is_harvest_swing(farm, &"sickle_t2", f), "the silver sickle harvests")
	var miner: Player = player(m, "miner", Arena.spawn_feet(Vector2i(5, 5)))
	var pal: Player = player(m, "paladin", Arena.spawn_feet(Vector2i(5, 5)))
	check(BossFight.miner_blow(miner, &"pickaxe_t2") and not BossFight.miner_blow(pal, &"pickaxe_t2") and not BossFight.miner_blow(miner, &"sword_t2"),
		"the miner's blow on a pillar")
	var ka: Arena = Arena.new()
	ka.setup(open_world(), 1)
	ka.spawning = false
	ka.kinds_on = true
	var root: HereticSim = ka.spawn_heretic(Arena.spawn_feet(Vector2i(6, 5)), HereticSim.ROOT)
	var full: int = root.hp
	check(ka.dig_roots(miner, &"pickaxe_t2", Vector2i(6, 5)) == 1 and full - root.hp == root.num_i("dig_damage"), "and digs a root out as the pickaxe does")
	# the armour: with its hat what it gave alone before there were hats, tier 1 4, silver and the rare one 5
	var got: Array[int] = []
	var sets: Array[int] = []
	for armor: StringName in [&"armor_t1", &"armor_t2", &"armor_rare"]:
		var inv: Inventory = Inventory.new()
		inv.wear(ItemStack.new(armor, 1, 0))
		got.append(Config.HERETIC_DAMAGE - Gear.after_armor(Config.HERETIC_DAMAGE, inv))
		inv.wear(ItemStack.new(Config.HAT_OF[armor], 1, 0))
		sets.append(Config.HERETIC_DAMAGE - Gear.after_armor(Config.HERETIC_DAMAGE, inv))
	check_eq(got, [3, 3, 3] as Array[int], "the armours' defence")
	check_eq(sets, [4, 5, 5] as Array[int], "each with its hat")
	# a death
	var bag: Inventory = Inventory.new()
	bag.add(&"bow_t2", 1)
	bag.wear(ItemStack.new(&"armor_t2", 1, 0))
	check_eq(Gear.wear_on_death(bag, Gear.in_use(bag, "paladin")), 2, "a death wears both")
	check_eq([bag.stack_at(0).durability, bag.armor.durability], [128, 104], "by 20% (of 160 and 130)")
	check(WorldItems.death_drop_counts(bag, Config.DEATH_DROP_HALF, 0).is_empty(), "and the bag takes neither")


## 2-3 (● R79), main.tscn: each silver weapon held lands its damage and wears 1, its weapon skill lands twice the skill's base; silver armour goes
## on with a click and the HUD says what it does.
func _check_silver_in_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	main.set_physics_process(false)
	await await_frames(2)
	var arena: Arena = main.arenas[Config.MAP_SURFACE]
	arena.spawning = false
	for c: String in CLASS_SILVER:
		main.spawn(c)
		var p: Player = main.player
		p.local_input = false
		var item: StringName = CLASS_SILVER[c][0]
		var want: int = CLASS_SILVER[c][1]
		p.inventory.add(item, 1)
		var slot: int = -1
		for i: int in p.inventory.hotbar_size:
			if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == item:
				slot = i
		p.inventory.select(slot)
		var out: Vector2 = main.world.data.altar_center_px() + Vector2(0, Config.safe_radius_px() + 40.0)
		var id: StringName = Config.SKILL_BY_WEAPON[Combat.class_weapon(c)]
		for skill: bool in [false, true]:
			arena.heretics.clear()
			p.teleport(out)
			var h: HereticSim = arena.spawn_heretic(out + Vector2(18 if Combat.attack_for(item).kind == Combat.Kind.MELEE else 56, 0))
			h.hp = 400
			var wear: int = p.inventory.stack_at(slot).durability
			for t: int in 120:
				if h.hp < 400:
					break
				p.vitals.hp = Config.PLAYER_HP_MAX
				h.state = HereticSim.State.IDLE
				h.pos = out + Vector2(18 if Combat.attack_for(item).kind == Combat.Kind.MELEE else 56, 0)
				p.begin_tick()
				p.tick_controls(Vector2i.ZERO, Combat.body_centre(h.pos), true, t == 0 and not skill, false, TICK, false, false, false,
					Skills.Slot.WEAPON if t == 0 and skill else -1)
				main.step_combat(TICK)
			check_eq(400 - h.hp, Skills.num_i(id, "damage") * 2 if skill else want, "%s in main: %s" % [c, id if skill else item])
			check_eq(wear - p.inventory.stack_at(slot).durability, 1, "%s: it wore 1" % c)
			arena.heretics.clear()
			for t2: int in 60:
				p.begin_tick()
				p.tick_controls(Vector2i.ZERO, out + Vector2(40, 0), true, false, false, TICK)
				main.step_combat(TICK)
	var q: Player = main.player
	await _hud_looks(main)  # the HUD has seen it unarmoured
	for id: StringName in [&"armor_t2_fire", &"armor_rare"] as Array[StringName]:
		q.inventory.wear(ItemStack.new(id, 1, 0, 0))
		await _hud_looks(main)
		check_eq(main.hud._note_texts.size(), 0, "%s, broken, put on: nothing said of what it does not do" % id)
	q.inventory.wear(null)
	await _hud_looks(main)
	q.inventory.add(&"armor_t2", 1)
	for i2: int in q.inventory.hotbar_size:
		if q.inventory.stack_at(i2) != null and q.inventory.stack_at(i2).id == &"armor_t2":
			q.inventory.select(i2)
	q.begin_tick()
	q.tick_controls(Vector2i.ZERO, q.sim_position + Vector2(0, 16), true, true, true, TICK)
	check(q.inventory.armor != null and q.inventory.armor.id == &"armor_t2", "a click puts the silver armour on")
	await _hud_looks(main)
	check(main.hud._note_texts.has(NamesKo.STEADY_ARMOR_NOTE), "the HUD says what it does")
	q.inventory.wear(ItemStack.new(&"armor_rare_ice", 1, 0, 0))
	q.inventory.add(&"hide_worn", Config.GEAR_REPAIR_COST_ANYONE)
	await _hud_looks(main)
	check(not main.hud._note_texts.has(NamesKo.dash_armor_note(&"armor_rare")), "the rare armour broken: not yet")
	var asked: int = main.hud.rev
	for r: Crafting.Recipe in Crafting.recipes():
		if r.repair == &"armor_rare":
			check(Crafting.craft(r, q.class_id(), q.inventory).ok() and not q.inventory.armor.broken(), "the anvil mends it")
	check(main.hud.rev > asked, "the HUD is asked to look at once, no tick needed")
	await _hud_looks(main)
	check(main.hud._note_texts.has("희귀 갑옷 · 대시 스태미나가 35에서 28로 줄어듭니다"), "and what the rare armour does, with an element too: %s" % [main.hud._note_texts])
	q.vitals.stamina = 30
	check_eq(main.hud.stamina_color(), Hud.STAMINA_FILL, "the bar: 30 is enough for a dash in it")
	q.inventory.armor.durability = 0
	check_eq(main.hud.stamina_color(), Hud.STAMINA_LOW, "not once it is broken")
	q.inventory.wear(ItemStack.new(&"armor_t2", 1, 0))
	q.vitals.stamina = Config.STAMINA_MAX
	# Wear is told: the last quarter once, the break, the element gone with it; not a repair, a move, or a worn one put into the bag.
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	q.inventory.add_stack(ItemStack.new(&"sword_t1_fire", 1, 0, 31))
	var blade: ItemStack = null
	for s: ItemStack in q.inventory.slots:
		if s != null and s.id == &"sword_t1_fire":
			blade = s
	await _hud_looks(main)
	check_eq(main.hud._note_texts.size(), 0, "31 of 120: nothing yet")
	Gear.wear(blade, 1)
	await _hud_looks(main)
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.gear_low(&"sword_t1_fire")]), "30 of 120: the last quarter")
	check(main.hud._wear_flash.has(&"sword_t1") and not main.hud._blinks(q.inventory.armor), "its slot blinks, the armour's does not")
	for k: int in Hud.WEAR_FLASH_MS / Hud.WEAR_BLINK_MS + 1:  # the middle of each step
		main.hud._wear_flash[&"sword_t1"] = Time.get_ticks_msec() + Hud.WEAR_FLASH_MS - Hud.WEAR_BLINK_MS / 2 - k * Hud.WEAR_BLINK_MS
		check_eq(main.hud._blinks(blade), k % 2 == 0 and k < Hud.WEAR_FLASH_MS / Hud.WEAR_BLINK_MS, "step %d: lit from the first, by turns, then dark" % k)
	main.hud._wear_flash[&"sword_t1"] = Time.get_ticks_msec() + 1000 * Hud.WEAR_BLINK_MS
	await _hud_looks(main)
	check(main.hud._shown.get_slice("|", main.hud._shown.get_slice_count("|") - 1).to_int() > 500, "the step is in what the HUD is redrawn by")
	main.hud._wear_flash.clear()
	Gear.wear(blade, 5)
	await _hud_looks(main)
	check_eq(main.hud._note_texts.size(), 1, "said once")
	var anvil_near: bool = main.current_world().data.layers[WorldData.Layer.PLACEABLE].has(WorldData.PLACEABLE_ANVIL)
	check(not anvil_near and q.inventory.count_of(&"anvil") == 0, "setup: no anvil in this world")
	main._ticks_run += Main.STATIONS_LOOK_TICKS + 1
	main._stations_gone()
	Gear.wear(blade, 25)
	await _hud_looks(main)
	check_eq(main.hud._note_texts[0], "철 검이 원소와 함께 부서졌습니다 · 모루를 만들어 고치세요", "it broke, the fire with it, and there is no anvil anywhere yet")
	q.inventory.add(&"anvil", 1)
	main._ticks_run += Main.STATIONS_LOOK_TICKS + 1
	main._stations_gone()
	blade.durability = 120
	await _hud_looks(main)
	q.inventory.add_stack(ItemStack.new(&"sword_t1", 1, 0, 0))
	await _hud_looks(main)
	check_eq(main.hud._note_texts.size(), 2, "a repair, and a broken one that came into the bag: nothing said")
	q.inventory.armor.durability = 1
	await _hud_looks(main)
	Gear.wear_armor(q.inventory)
	await _hud_looks(main)
	check_eq(main.hud._note_texts.slice(0, 2), PackedStringArray(["은 갑옷이 부서졌습니다 · 모루에서 고치세요", NamesKo.gear_low(&"armor_t2")]), "the worn armour too, and an anvil he has")
	# Several at once, as a death leaves them: one line.
	var before: int = main.hud._note_texts.size()
	for row: Array in [[&"pickaxe_t1", 40], [&"bow_t1", 45], [&"sickle_t1", 20]]:
		var id: StringName = row[0]
		var left: int = row[1]
		q.inventory.add_stack(ItemStack.new(id, 1, 0, left))
	await _hud_looks(main)
	var three: Array[ItemStack] = []
	for s: ItemStack in q.inventory.slots:
		if s != null and [&"pickaxe_t1", &"bow_t1", &"sickle_t1"].has(s.id):
			three.append(s)
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	for s: ItemStack in three:
		Gear.wear(s, 24)
	await _hud_looks(main)
	check(before > 0 and three.size() == 3, "three more in the bag")
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.gear_worn(1, 2, false)]), "one broke and two are about to: one line")
	for anvil: bool in [true, false] as Array[bool]:  # with none yet it may be a longer one: it is said early on, and seldom
		var room: int = UiText.width(NamesKo.STEADY_ARMOR_NOTE) if anvil else Hud.note_room(Vector2i(480, 270))
		for text: String in [NamesKo.gear_worn(9, 9, true, anvil), NamesKo.gear_worn(9, 0, true, anvil), NamesKo.gear_worn(0, 9, false, anvil)]:
			check(UiText.width(text) <= room, "'%s' is a short note" % text)
		for id: StringName in Config.GEAR_DURABILITY:
			check(UiText.width(NamesKo.gear_broke(id, true, anvil)) <= room, "%s's note is a short one" % id)
	main.get_parent().remove_child(main)
	main.free()


## The HUD looks at the bag once a physics frame (Hud._process), and a busy machine draws several frames in one: until it has looked at what is
## there now (it writes _shown anew), so that "nothing said" means it saw and said nothing.
func _hud_looks(main: Main) -> void:
	main.hud._shown = "not looked"
	for i: int in 2:
		await (Engine.get_main_loop() as SceneTree).physics_frame
		await await_frames(1)
	check(main.hud._shown != "not looked", "the HUD looked")


## Each class with its tier-1 weapon in an arena: the heretic loses the tier-1 damage (melee at once, shots when they
## land); with the basic weapon the basic damage; the arena's own damage when none is passed (a session).
func _check_damage() -> void:
	for c: String in CLASS_GEAR:
		var g: Array = CLASS_GEAR[c]
		var want_basic: int = g[2]
		var want_t1: int = g[3]
		for k: int in 2:
			var t1_id: StringName = g[1]
			var basic_id: StringName = g[0]
			var item: StringName = t1_id if k == 1 else basic_id
			var d: WorldData = open_world()
			var arena: Arena = Arena.new()
			arena.setup(d, 1)
			arena.spawning = false
			var p: Player = player(d, c, Arena.spawn_feet(Vector2i(5, 10)))
			p.gear_on = true
			p.inventory.add(item, 1)
			var h: HereticSim = arena.spawn_heretic(p.sim_position + Vector2(14, 0))
			var dmg: int = Gear.attack_damage(p.inventory.stack_at(0), Combat.attack_for(item).damage)
			arena.player_attack(p, item, Combat.aim_code(Vector2.RIGHT), [], 255, dmg)
			var none: Array[Player] = []
			for t: int in 40:
				if h.hp < Config.HERETIC_HP:
					break
				arena.step(none)
			var want: int = want_t1 if k == 1 else want_basic
			check_eq(Config.HERETIC_HP - h.hp, want, "%s with %s: %d damage" % [c, item, want])
	# No damage passed (the host in a session): the base damage.
	var d2: WorldData = open_world()
	var a2: Arena = Arena.new()
	a2.setup(d2, 1)
	a2.spawning = false
	var p2: Player = player(d2, "paladin", Arena.spawn_feet(Vector2i(5, 10)))
	var h2: HereticSim = a2.spawn_heretic(p2.sim_position + Vector2(14, 0))
	a2.player_attack(p2, &"sword_t1", Combat.aim_code(Vector2.RIGHT))
	check_eq(Config.HERETIC_HP - h2.hp, 14, "no damage passed: the base sword's 14")


## The tier-1 pickaxe is the pickaxe for mining (the same swing rule and frame), the tier-1 sickle the sickle for
## harvesting.
func _check_mining_and_harvest() -> void:
	var d: WorldData = open_world()
	d.set_value(WorldData.Layer.WALL, Vector2i(10, 5), Walls.pack(Walls.KIND_ROCK, 0))
	check(Combat.is_mining_swing(d, &"pickaxe_t1", Vector2i(10, 5)), "the tier-1 pickaxe at a wall: mining")
	check(not Combat.is_mining_swing(d, &"pickaxe_t1", Vector2i(12, 5)), "at open floor: an attack")
	check(not Combat.is_mining_swing(d, &"sword_t1", Vector2i(10, 5)), "a tier-1 sword never mines")
	check_eq(Combat.impact_tick(&"pickaxe_t1"), Mining.impact_tick(), "the mining frame")
	var farm: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var c: Vector2i = Vector2i(58, 49)
	farm.set_value(WorldData.Layer.FLOOR, c, Terrain.SOIL)
	farm.set_value(WorldData.Layer.VEGETATION, c, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value())
	check(Farming.is_harvest_swing(farm, &"sickle_t1", c), "the tier-1 sickle at a crop: a harvest")
	check(not Farming.is_harvest_swing(farm, &"sword_t1", c), "a sword at a crop: no harvest")
	check(not Farming.is_harvest_swing(farm, &"sickle_t1", c + Vector2i(5, 5)), "the tier-1 sickle at grass: an attack")


## Equip rules (all five classes): armour selected in the hotbar goes on (its slot empties), a second piece swaps with
## the worn one, not armour / empty / outside the hotbar refused, take off into the first free slot, refused when full or
## nothing is worn.
func _check_equip() -> void:
	for c: String in Config.CLASSES:
		var inv: Inventory = Inventory.new()
		inv.add(&"armor_t1", 1)
		inv.add(&"sword_t1", 1)
		check_eq(Gear.equip(inv, 1), Gear.WHY_NOT_ARMOR, "%s: a sword is not armour" % c)
		check_eq(Gear.equip(inv, 5), Gear.WHY_EMPTY, "%s: an empty slot" % c)
		check_eq(Gear.equip(inv, 0), "", "%s puts the armour on" % c)
		check(inv.armor != null and inv.armor.id == &"armor_t1" and inv.stack_at(0) == null, "%s: worn, its slot empty" % c)
		inv.add(&"armor_t1", 1)
		inv.armor.durability = 40
		var second: int = 0
		for i: int in inv.hotbar_size:
			if inv.stack_at(i) != null and inv.stack_at(i).id == &"armor_t1":
				second = i
		check_eq(Gear.equip(inv, second), "", "%s: a second piece" % c)
		check(inv.armor.durability == 100 and inv.stack_at(second).durability == 40, "%s: swapped (the worn one in its slot)" % c)
		check_eq(Gear.unequip(inv), "", "%s takes it off" % c)
		check(inv.armor == null and inv.count_of(&"armor_t1") == 2, "%s: back in the inventory" % c)
		check_eq(Gear.unequip(inv), Gear.WHY_NO_ARMOR, "%s: nothing worn" % c)
		var bag: Inventory = Inventory.new()
		for i2: int in bag.size():
			bag.add(&"stone_a", 99)
		bag.slots[bag.hotbar_size + 2] = ItemStack.new(&"armor_t1", 1, 0)
		check_eq(Gear.equip(bag, bag.hotbar_size + 2), Gear.WHY_EMPTY, "%s: only from the hotbar" % c)
		bag.slots[0] = ItemStack.new(&"armor_t1", 1, 0)
		check_eq(Gear.equip(bag, 0), "", "%s: from the hotbar" % c)
		bag.slots[0] = ItemStack.new(&"stone_a", 1, 0)
		check_eq(Gear.unequip(bag), Gear.WHY_FULL, "%s: full inventory, stays on" % c)
		check(bag.armor != null, "%s: still worn" % c)
		check(Gear.equip_refusal(bag, 0) == Gear.WHY_NOT_ARMOR, "%s: a stone is not armour" % c)


## format-29 (docs/design/format.md, the row of commit 3): six parts where one armour slot was. The hats are the only pieces beside the tops yet:
## the four places after are reached here as no play does.
func _check_parts() -> void:
	check_eq(Gear.PARTS, [&"armor", &"hat", &"gloves", &"bottom", &"shoes", &"cloak"] as Array[StringName],
		"the parts in the order they are saved and sent: the top first, by their names in the character's file")
	check_eq([Gear.PART_TOP, Gear.PART_HAT, Inventory.new().worn.size()], [0, 1, Gear.PARTS.size() - 1], "the top, the hat, and a place for each of the other five")
	var tops: int = 0
	var hats: int = 0
	for id: StringName in ItemDB.ids():
		if Gear.is_armor(id):
			tops += int(Gear.part_of(id) == Gear.PART_TOP)
			hats += int(Gear.part_of(id) == Gear.PART_HAT)
			check_eq(Gear.part_of(id), Gear.PART_HAT if String(id).begins_with("hat_") else Gear.PART_TOP, "%s's part" % id)
	check_eq([tops, hats], [12, 8], "three armours and two hats, each plain and with an element")
	check(Gear.part_of(&"sword_t1") == -1 and Gear.part_of(&"no_such") == -1, "a sword and nothing are of no part")
	check_eq(ItemDB.get_def(&"armor_t2_ice").part, ItemDB.get_def(&"armor_t2").part, "an element's variant is of its piece's part")
	var inv: Inventory = Inventory.new()
	var changes: Array[int] = [0]
	inv.changed.connect(func() -> void: changes[0] += 1)
	var top: ItemStack = ItemStack.new(&"armor_t1", 1, 0, 40)
	var hat: ItemStack = ItemStack.new(&"hat_t2", 1, 0, 9)
	check(inv.put_on(Gear.PART_TOP, top) == null and inv.armor == top and inv.piece(Gear.PART_TOP) == top and changes[0] == 1,
		"put on the top: the armour slot it always was")
	for part: int in range(Gear.PART_HAT, Gear.PARTS.size()):
		check(inv.piece(part) == null and inv.put_on(part, hat) == null and inv.piece(part) == hat and inv.worn[part - 1] == hat
			and inv.put_on(part, null) == hat and inv.piece(part) == null, "%s: a place of its own, what was there given back" % Gear.PARTS[part])
	check(inv.armor == top and inv.has_seen(&"hat_t2") and changes[0] == 11, "the top untouched; what was put on was had; each change told")
	check(inv.piece(-1) == null and inv.piece(6) == null and inv.put_on(6, hat) == null and inv.put_on(-1, hat) == null and changes[0] == 11
		and inv.worn == ([null, null, null, null, null] as Array[ItemStack]), "no seventh part: nothing happens")
	check(not inv.hide_hat, "the hat is shown until it is hidden")
	inv.set_hide_hat(true)
	check(inv.hide_hat and changes[0] == 12, "hidden, and told")
	# What each place refuses.
	check_eq([Gear.worn_refusal(null, Gear.PART_HAT), Gear.worn_refusal(top, Gear.PART_TOP)], ["", ""], "nothing is worn anywhere; a top on the top")
	check_eq(Gear.worn_refusal(top, Gear.PART_HAT), "hat holds armor_t1, which is worn as armor", "a top is no hat")
	check_eq(Gear.worn_refusal(ItemStack.new(&"sword_t1", 1, 0), Gear.PART_CLOAK), "cloak holds sword_t1, which is no armour", "a sword is no cloak")
	check_eq(Gear.worn_refusal(ItemStack.new(&"armor_t1", 2, 0), Gear.PART_TOP), "armor holds armor_t1, which is no armour", "two pieces are not one")
	check_eq(Gear.look_of(inv), 0, "what the others see of it: nothing yet")
	# The click puts a hat on its own part and takes it off from there.
	check_eq([Gear.part_of(&"hat_t2"), Gear.worn_refusal(hat, Gear.PART_HAT), Gear.worn_refusal(hat, Gear.PART_TOP)],
		[Gear.PART_HAT, "", "armor holds hat_t2, which is worn as hat"], "a hat is a hat, and no top")
	inv.slots[2] = hat
	inv.slots[inv.hotbar_size + 3] = ItemStack.new(&"hat_t2", 1, 0, 77)
	check_eq(Gear.equip(inv, 2), "", "the hat goes on")
	check(inv.piece(Gear.PART_HAT) == hat and inv.armor == top and inv.stack_at(2) == null, "on its part: the top stays on, its slot empty")
	check_eq(Gear.equip(inv, inv.hotbar_size + 3, true), "", "another from the bag")
	check(inv.piece(Gear.PART_HAT) != null and inv.piece(Gear.PART_HAT).durability == 77 and inv.stack_at(inv.hotbar_size + 3) == hat, "they change places")
	check_eq(WornPanel.PARTS.size(), Gear.PARTS.size(), "the panel shows the same six")
	check_eq([Gear.unequip(inv, Gear.PART_GLOVES), Gear.unequip(inv, 6)], [Gear.WHY_NO_ARMOR, Gear.WHY_NO_ARMOR], "no gloves on, no seventh part: nothing to take off")
	check_eq(Gear.unequip(inv, Gear.PART_HAT), "", "the hat comes off")
	check(inv.piece(Gear.PART_HAT) == null and inv.armor == top and inv.count_of(&"hat_t2") == 2, "into the bag, the top still on")
	check_eq(Gear.unequip(inv), "", "and the top, as before")
	check(inv.armor == null and inv.count_of(&"armor_t1") == 1, "by itself")
	# A copy to try a craft on, and an emptied bag.
	inv.put_on(Gear.PART_TOP, top)
	inv.put_on(Gear.PART_HAT, hat)
	inv.put_on(Gear.PART_CLOAK, ItemStack.new(&"hat_t2", 1, 0, 3))
	var copy: Inventory = Crafting.copy_of(inv)
	check(copy.armor != top and copy.armor.durability == 40 and copy.worn[0] != hat and copy.worn[0] != null and copy.worn[0].durability == 9
		and copy.worn[4] != null and copy.worn[4].durability == 3 and copy.worn.slice(1, 4) == ([null, null, null] as Array[ItemStack]) and copy.hide_hat, "a copy of the inventory has copies of all it wears")
	inv.clear()
	check(inv.armor == null and inv.worn == ([null, null, null, null, null] as Array[ItemStack]) and inv.hide_hat,
		"emptied: nothing worn on any part (that the hat is hidden is no thing: it stays)")


## The armour on a heretic's knife (Player.take_hit with `armored`): every class takes 12 - 3 = 9 and it wears 1; without
## armour 12; broken armour 12 and no wear; a hit that does not land (invulnerable) no wear; gear_on off (a session) 12.
## In an arena: the knife lands 9 on the armoured player. Poison is not lessened.
func _check_defence() -> void:
	for c: String in Config.CLASSES:
		var d: WorldData = open_world()
		var p: Player = player(d, c, Arena.spawn_feet(Vector2i(5, 10)))
		p.gear_on = true
		p.take_hit(Config.HERETIC_DAMAGE, true)
		check_eq(p.vitals.hp, 100 - 12, "%s without armour: 12" % c)
		var q: Player = player(d, c, Arena.spawn_feet(Vector2i(7, 10)))
		q.gear_on = true
		q.inventory.wear(ItemStack.new(&"armor_t1", 1, 0))
		q.take_hit(Config.HERETIC_DAMAGE, true)
		check_eq(q.vitals.hp, 100 - 9, "%s with armour: 9" % c)
		check_eq(q.inventory.armor.durability, 99, "%s: the armour wore 1" % c)
		q.take_hit(Config.HERETIC_DAMAGE, true)
		check_eq([q.vitals.hp, q.inventory.armor.durability], [91, 99], "%s: an invulnerable moment takes nothing and wears nothing" % c)
		var b: Player = player(d, c, Arena.spawn_feet(Vector2i(9, 10)))
		b.gear_on = true
		b.inventory.wear(ItemStack.new(&"armor_t1", 1, 0, 0))
		b.take_hit(Config.HERETIC_DAMAGE, true)
		check_eq([b.vitals.hp, b.inventory.armor.durability], [88, 0], "%s: broken armour takes nothing off and stays at 0" % c)
		var s: Player = player(d, c, Arena.spawn_feet(Vector2i(11, 10)))
		s.inventory.wear(ItemStack.new(&"armor_t1", 1, 0))
		s.take_hit(Config.HERETIC_DAMAGE, true)
		check_eq([s.vitals.hp, s.inventory.armor.durability], [88, 100], "%s: gear off (a session): 12, no wear" % c)
	check_eq(Gear.after_armor(3, null), 3, "no inventory: unchanged")
	var inv: Inventory = Inventory.new()
	inv.wear(ItemStack.new(&"armor_t1", 1, 0))
	check_eq(Gear.after_armor(3, inv), 2, "a small hit: half of it at most, rounded up")
	# ● docs/design/spine.md 2: whatever is stacked, a hit keeps its half (rounded up)
	for amount: int in range(1, 41):
		check(Gear.after_armor(amount, inv, 100) == ceili(amount / 2.0), "%d with 104 defence: half of it lands" % amount)
	check_eq([Gear.after_armor(6, inv), Gear.after_armor(7, inv), Gear.after_armor(5, inv)], [3, 4, 3], "3 defence: all of it from a hit of 6 on")
	inv.wear(ItemStack.new(&"hat_t1", 1, 0))
	check_eq([Gear.after_armor(8, inv), Gear.after_armor(9, inv), Gear.after_armor(7, inv)], [4, 5, 4], "4 with its hat: all of it from a hit of 8 on")
	check_eq(Gear.after_armor(4, inv), 2, "a pool's pulse (4): 2")
	check_eq(Gear.after_armor(0, inv), 0, "nothing stays nothing")
	# The arena: a heretic next to an armoured player outside any light lands its knife for 9.
	var d2: WorldData = open_world()
	var arena: Arena = Arena.new()
	arena.setup(d2, 1)
	arena.spawning = false
	var me: Player = player(d2, "paladin", Arena.spawn_feet(Vector2i(10, 10)))
	me.gear_on = true
	me.inventory.wear(ItemStack.new(&"armor_t1", 1, 0))
	arena.spawn_heretic(me.sim_position + Vector2(14, 0))
	var players: Array[Player] = [me]
	for t: int in 120:
		me.begin_tick()
		me.step_frame(NetProtocol.InputFrame.new(), TICK)
		arena.step(players)
		if me.vitals.hp < 100:
			break
	check_eq(me.vitals.hp, 91, "the heretic's knife on an armoured paladin: 9")
	check_eq(me.inventory.armor.durability, 99, "the armour wore 1")
	# Poison: not lessened (M6a: poison ignores defence).
	var pz: Player = player(d2, "cleric", Arena.spawn_feet(Vector2i(20, 10)))
	pz.gear_on = true
	pz.inventory.wear(ItemStack.new(&"armor_t1", 1, 0))
	pz.apply_potion(&"potion_poison", ItemDB.Grade.COMMON)
	for t2: int in Config.POISON_INTERVAL_TICKS:
		pz.step_frame(NetProtocol.InputFrame.new(), TICK)
	check_eq(pz.vitals.hp, 100 - Config.POISON_DAMAGE[ItemDB.Grade.COMMON], "poison through armour: whole")
	check_eq(pz.inventory.armor.durability, 100, "poison does not wear the armour")


## Use wear (Gear.wear_weapon): one point per attack, not below 0; items without durability untouched; another item in
## the slot untouched.
func _check_wear() -> void:
	var inv: Inventory = Inventory.new()
	inv.add(&"sword_t1", 1)
	inv.add(&"sword", 1)
	for i: int in 5:
		Gear.wear_weapon(inv, 0, &"sword_t1")
	check_eq(inv.stack_at(0).durability, 115, "five attacks: 115")
	check(Gear.wear_weapon(inv, 1, &"sword") == null and inv.stack_at(1).durability == 0, "the basic sword never wears")
	check(Gear.wear_weapon(inv, 0, &"bow_t1") == null, "another item than the one that swung: nothing")
	inv.stack_at(0).durability = 1
	check(Gear.wear(inv.stack_at(0), 1), "the last point: it broke")
	check(not Gear.wear(inv.stack_at(0), 1) and inv.stack_at(0).durability == 0, "broken stays at 0")
	check(inv.stack_at(0).broken() and inv.stack_at(0).worn(), "broken and worn")
	var full: ItemStack = ItemStack.new(&"bow_t1", 1, 0)
	check(not full.worn() and not full.broken() and full.durability == 120, "a new bow: full")
	check_eq(full.copy().durability, 120, "a copy keeps it")
	var half: ItemStack = ItemStack.new(&"bow_t1", 1, 0, 60)
	check_eq(half.copy().durability, 60, "a copy of a worn one keeps it")
	check_eq(ItemStack.new(&"bow_t1", 1, 0, 999).durability, 120, "never above full")


## What a card says a piece would change (InfoCard.compare, Gear.rival): beside the worn armour, the weapon of its kind in hand, else the best
## carried; a repair and an enchant beside the piece itself; every such card fits where it is shown.
func _check_compare() -> void:
	var inv: Inventory = Inventory.new()
	inv.add(&"sword", 1)
	inv.add(&"sword_t1", 1)
	inv.stack_at(1).durability = 43
	inv.add(&"sword_t2", 1)
	inv.add(&"bow_t1", 1)
	inv.add(&"stone_a", 5)
	check_eq(Gear.rival(inv, inv.stack_at(0)), null, "the one in hand: beside nothing")
	check_eq(Gear.rival(inv, inv.stack_at(1)), inv.stack_at(0), "another sword: beside the one in hand")
	check_eq(Gear.rival(inv, inv.stack_at(3)), null, "the only bow: beside nothing")
	inv.select(3)
	check_eq(Gear.rival(inv, inv.stack_at(1)), inv.stack_at(2), "a bow in hand: beside the best other sword")
	check_eq(Gear.rival(inv, inv.stack_at(4)), null, "a stone: nothing")
	check_eq(Gear.rival(null, inv.stack_at(1)), null, "no inventory: nothing")
	check_eq(_said(InfoCard.compare("", inv.stack_at(1), inv.stack_at(2))), " | 피해 21→28 | 내구 43→160", "iron to silver")
	check_eq(_said(InfoCard.compare("", inv.stack_at(0), inv.stack_at(1))), " | 피해 14→21 | 내구 43", "the basic sword to iron: that one wears")
	check_eq(_said(InfoCard.compare("", inv.stack_at(1), inv.stack_at(0))), " | 피해 21→14 | 닳지 않음", "and back")
	var broken: ItemStack = ItemStack.new(&"sword_t1", 1, 0, 0)
	check_eq(_said(InfoCard.compare("", broken, inv.stack_at(1))), " | 피해 14→21 | 내구 0→43", "a broken one does the base's")
	check_eq(InfoCard.compare("", inv.stack_at(1), ItemStack.new(&"sword_t1", 1, 0, 43)), [], "the same: nothing to say")
	check_eq(InfoCard.compare("", null, inv.stack_at(1)), [], "beside nothing: nothing to say")
	var iron: ItemStack = ItemStack.new(&"armor_t1_ice", 1, 0, 60)
	var silver: ItemStack = ItemStack.new(&"armor_t2", 1, 0)
	inv.wear(iron)
	check_eq(Gear.rival(inv, silver), iron, "an armour: beside the worn one")
	check_eq(Gear.rival(inv, iron), null, "the worn one: beside nothing")
	var row: Array = InfoCard.compare("", iron, silver)
	check_eq(_said(row), " | 방어 3→3 | 내구 60→130 | 웅덩이에 움찔하지 않음 | 얼음→원소 없음", "iron with ice to silver")
	check_eq([row[1][1], row[2][1], row[4][1]], [UiText.DIM, UiText.GOLD, InfoCard.BAD], "as good dim, better gold, worse rust")
	var rare: ItemStack = ItemStack.new(&"armor_rare", 1, 0, 130)
	row = InfoCard.compare("", silver, rare)
	check_eq(_said(row), " | 방어 3→3 | 웅덩이에 움찔함 | 대시 스태미나 35→28", "silver to the rare armour: one trait for another")
	check_eq([row[2][1], row[3][1]], [InfoCard.BAD, UiText.GOLD], "what is lost rust, what is won gold")
	row = InfoCard.compare("", rare, silver)
	check_eq(_said(row), " | 방어 3→3 | 웅덩이에 움찔하지 않음 | 대시 스태미나 28→35", "and back")
	check_eq([row[2][1], row[3][1]], [UiText.GOLD, InfoCard.BAD], "and back: the other way round")
	inv.wear(rare)
	check(not Gear.betters(inv, silver, "paladin"), "no arrow between the two")
	inv.wear(silver)
	check(not Gear.betters(inv, rare, "paladin"), "nor the other way")
	# The cards of the recipes: a repair, and each piece of gear beside each it may take the place of.
	var repair: InfoCard.Content = InfoCard.of_recipe(Crafting.recipe(&"repair_sword_t1"), "paladin", inv, null)
	check(repair.says("내구 43→120"), "the repair's card says what it gives back")
	var first: Inventory = Inventory.new()
	first.add(&"sword", 1)
	var up: InfoCard.Content = InfoCard.of_gear(ItemStack.new(&"sword_t1", 1, 0, 50), first)
	check(up.says("피해 14→21") and up.says("내구 50/120") and not up.says("내구 50"), "beside the basic sword its durability is said once")
	var low: Array = InfoCard.compare("", ItemStack.new(&"sword_t1", 1, 0, 3), ItemStack.new(&"sword_t1", 1, 0, 5))
	check_eq(low[1][1] if low.size() == 2 else low[2][1], InfoCard.BAD, "more left, but about to break: no gold")
	var ids: Array[StringName] = []
	for id: StringName in ItemDB.ids():
		if Gear.is_armor(id) or Config.WEAPON_ATTACKS.has(Gear.base(id)):
			ids.append(id)
	var grid: int = Hud.slot_origin(0, Config.HOTBAR_SLOTS, Vector2i(480, 270)).y - Hud.ROW_GAP
	var effects_end: int = Hud.effect_icon_at(3).y + EffectMarks.FABLE_SIZE + 2
	var tallest: int = 0
	var who: Player = Player.new()  # as the HUD asks, played alone: the third blow's line is there where it takes no other's place
	who.setup(C.open_world(), "paladin", Vector2(160, 160))
	who.third_on = true
	_nodes.append(who)
	var with_third: int = 0
	var weapons: int = 0
	var left_of: Callable = func(id: StringName, left: int) -> ItemStack: return ItemStack.new(id, 1, 0, left if Gear.max_durability(id) > 0 else -1)
	var shop: Shop = Shop.new()
	for mine: StringName in ids:
		for pair: Vector2i in [Vector2i(43, 50), Vector2i(43, 43), Vector2i(100, 100), Vector2i(3, 5), Vector2i(0, 5)] as Array[Vector2i]:  # alike too: both lines stay
			var has: Inventory = Inventory.new()
			var piece: ItemStack = left_of.call(mine, pair.x)
			if Gear.is_armor(mine):
				has.wear(piece)
			else:
				has.add_stack(piece)
			for next: StringName in ids:
				if Gear.base(next) != Gear.base(mine) and not (Gear.is_armor(next) and Gear.is_armor(mine)):
					continue
				var other: ItemStack = left_of.call(next, pair.y)
				var card: InfoCard.Content = InfoCard.of_gear(other, has, who)
				_check_same_but_third(card, InfoCard.of_gear(other, has), other, who)
				if not Gear.is_armor(next):
					weapons += 2
					with_third += int(card.says(InfoCard.third_line(other, who)))
				if InfoCard._low(other) and other.max_durability() > 0:
					check(card.says(InfoCard._left_line(other)), "%s about to break: said so" % next)
				card.line(NamesKo.hint("store"))
				tallest = maxi(tallest, InfoCard.height_of(card, InfoCard.rows_of(card).size()))
				if Gear.is_armor(next):  # in the bag: what both clicks do (Hud.card_now)
					var bagged: InfoCard.Content = InfoCard.of_gear(other, has, who)
					bagged.line(NamesKo.hint("swap"))
					bagged.line(NamesKo.hint("wear"))
					tallest = maxi(tallest, InfoCard.height_of(bagged, InfoCard.rows_of(bagged).size()))
				var sale: InfoCard.Content = InfoCard.of_sale(other, has, who)
				_check_same_but_third(sale, InfoCard.of_sale(other, has), other, who)
				with_third += int(not Gear.is_armor(next) and sale.says(InfoCard.third_line(other, who)))
				var price: bool = sale.says(NamesKo.hint("sell_one")) or sale.says(NamesKo.refusal(Shop.WHY_WORN_OUT if Shop.pays_for(next) > 0 else Shop.WHY_NOT_BOUGHT))
				check(price, "%s sold: the card keeps its price or why not" % next)
				tallest = maxi(tallest, InfoCard.height_of(sale, InfoCard.rows_of(sale).size()))
			for k: int in Shop.offers().size():
				var sold: InfoCard.Content = InfoCard.of_offer(shop, has, k, Config.SHOP_RESTOCK_TICKS)
				tallest = maxi(tallest, InfoCard.height_of(sold, InfoCard.rows_of(sold).size()))
			for r: Crafting.Recipe in Crafting.recipes():
				if Gear.max_durability(r.output) > 0:
					for ing: Crafting.Ingredient in r.inputs:
						for id: StringName in ing.items():
							has.seen[id] = true  # a recipe not known yet has no row
					var beside: InfoCard.Content = InfoCard.of_recipe(r, "miner", has, null)
					var h: int = InfoCard.height_of(beside, InfoCard.rows_of(beside).size())
					check(h <= InfoCard.BESIDE_MAX_H, "%s's card with %s on: %d px" % [r.id, mine, h])
					var too: String = NamesKo.item_does_too(r.output)
					if not (r.is_repair() or r.enchants() or too.is_empty()):
						check(beside.says(too) or beside.says(NamesKo.item_does(r.output)), "%s's card keeps '%s'" % [r.id, too])
	print("GEAR the third blow's line on %d of %d weapon cards, the tallest %d px" % [with_third, weapons, tallest])
	check(with_third > 0, "short cards tell of the third blow")
	check(tallest <= InfoCard.BAG_MAX_H and grid - InfoCard.BAG_MAX_H - UiText.LINE >= effects_end, "BAG_MAX_H holds (%d) and is low enough" % tallest)
	check(grid - tallest - UiText.LINE >= effects_end, "the tallest in the bag (%d px, and a refusal's line) starts under the effects: %d >= %d" % [
		tallest, grid - tallest - UiText.LINE, effects_end])


## The third blow's line takes no other line's place on `card` of `s` (`plain`: the same card without it).
func _check_same_but_third(card: InfoCard.Content, plain: InfoCard.Content, s: ItemStack, who: Player) -> void:
	var lines: Array = card.blocks.duplicate()
	if not Gear.is_armor(s.id):
		lines = lines.filter(func(b: Array) -> bool: return b[0][0] != InfoCard.third_line(s, who))
	if lines != plain.blocks:
		check(false, "%s's card loses a line to the third blow's: %s, not %s" % [s.id, lines, plain.blocks])


func _said(row: Array) -> String:
	return " | ".join(row.map(func(seg: Array) -> String: return seg[0]))


## The death wear (● §2.6 "장착 장비는 유지하되 내구도 손상"): the worn armour and the weapon in hand lose 20% of
## their full durability (rounded up) and stay; the spares keep theirs; the basic kit untouched; the bag takes no gear.
func _check_death_wear() -> void:
	var inv: Inventory = Inventory.new()
	inv.add(&"sword_t1", 1)
	inv.add(&"bow_t1", 1)
	inv.stack_at(1).durability = 10
	inv.add(&"sword", 1)
	inv.add(&"stone_a", 10)
	inv.slots[inv.hotbar_size + 1] = ItemStack.new(&"armor_t1", 1, 0, 60)  # a spare in the bag
	inv.wear(ItemStack.new(&"armor_t1", 1, 0))
	inv.add(&"pickaxe_t1", 1)
	inv.stack_at(4).durability = 0
	check_eq(Gear.wear_on_death(inv, Gear.in_use(inv, "paladin")), 2, "two items wore: the sword in hand, the armour")
	check_eq(inv.stack_at(0).durability, 96, "sword 120 -> 96")
	check_eq(inv.stack_at(1).durability, 10, "the bow in the hotbar: not in hand, not worn")
	check_eq(inv.armor.durability, 80, "the worn armour 100 -> 80")
	check_eq(inv.stack_at(inv.hotbar_size + 1).durability, 60, "the spare armour in the bag stays 60")
	check_eq(inv.stack_at(4).durability, 0, "the broken pickaxe stays at 0")
	check_eq(inv.count_of(&"sword"), 1, "the basic sword untouched")
	# In hand: the nearly worn bow breaks, not below 0; the broken pickaxe, a stone and a spare armour do not count.
	var hand: Inventory = Inventory.new()
	hand.add(&"bow_t1", 1)
	hand.stack_at(0).durability = 10
	hand.add(&"stone_a", 1)
	hand.add(&"armor_t1", 1)
	hand.add(&"pickaxe_t1", 1)
	hand.stack_at(3).durability = 0
	check_eq(Gear.wear_on_death(hand, Gear.in_use(hand, "paladin")), 1, "the bow in hand")
	check_eq(hand.stack_at(0).durability, 0, "10 -> 0 (not below)")
	for slot: int in [1, 2, 3]:
		hand.select(slot)
		check_eq(Gear.wear_on_death(hand, Gear.in_use(hand, "paladin")), 0, "%s in hand: nothing wears" % hand.stack_at(slot).id)
	# Something else picked at the last moment: the weapon it fights with wears, its class's before another, never the basic one in its stead.
	var swap: Inventory = Inventory.new()
	for id: StringName in [&"sword", &"bow_t1", &"sword_t1", &"torch", &"pickaxe_t1", &"armor_t1"]:
		swap.add(id, 1)
	swap.slots[swap.hotbar_size] = ItemStack.new(&"sword_t2", 1, 0)
	for row: Array in [[3, "paladin", 2], [0, "paladin", 2], [5, "paladin", 2], [7, "paladin", 2], [3, "archer", 1], [3, "cleric", 1], [4, "paladin", 4]]:
		var held: int = row[0]
		var who: String = row[1]
		var wears: int = row[2]
		swap.select(held)
		check_eq(Gear.in_use(swap, who), [swap.stack_at(wears)] as Array[ItemStack], "slot %d in a %s's hand: slot %d wears" % row)
	swap.stack_at(4).durability = 0
	swap.select(4)
	check_eq(Gear.in_use(swap, "paladin"), [swap.stack_at(2)] as Array[ItemStack], "nor does a broken pickaxe in hand save it")
	# Put away in the bag: found there, its class's first; a weapon left in the hotbar goes before it.
	var away: Inventory = Inventory.new()
	away.add(&"torch", 1)
	away.add(&"sword", 1)
	away.slots[away.hotbar_size] = ItemStack.new(&"bow_t1", 1, 0)
	away.slots[away.hotbar_size + 3] = ItemStack.new(&"sword_t2", 1, 0)
	check_eq(Gear.in_use(away, "paladin"), [away.stack_at(away.hotbar_size + 3)] as Array[ItemStack], "the sword put into the bag wears")
	check_eq(Gear.in_use(away, "cleric"), [away.stack_at(away.hotbar_size)] as Array[ItemStack], "none of its class: the bag's first")
	away.slots[2] = ItemStack.new(&"bow_t1", 1, 0)
	check_eq(Gear.in_use(away, "paladin"), [away.stack_at(2)] as Array[ItemStack], "one in the hotbar goes first")
	away.clear()
	away.add(&"torch", 1)
	away.add(&"sword", 1)
	check(Gear.in_use(away, "paladin").is_empty(), "only the basic sword: nothing")
	# The moment it goes down counts: what it takes off or picks while down changes nothing.
	var p: Player = player(open_world(), "paladin", Arena.spawn_feet(Vector2i(5, 10)))
	p.gear_on = true
	p.inventory = Inventory.new()
	p.inventory.add(&"sword_t1", 1)
	p.inventory.add(&"bow_t1", 1)
	p.inventory.wear(ItemStack.new(&"armor_t1", 1, 0))
	check(p.take_hit(Config.PLAYER_HP_MAX) & PlayerSim.DOWNED != 0, "down")
	check_eq(Gear.unequip(p.inventory), "", "the armour off while down")
	p.inventory.select(1)
	check_eq(Gear.wear_on_death(p.inventory, p.down_gear), 2, "the sword and the armour of that moment")
	check_eq([p.inventory.stack_at(0).durability, p.inventory.stack_at(1).durability, p.inventory.stack_at(2).durability], [96, 120, 80],
		"sword 96, the bow now in hand untouched, the armour taken off 80")
	# Raised and down again with other things on: those.
	p.revive_now()
	p.vitals.invuln_ticks = 0
	p.take_hit(Config.PLAYER_HP_MAX)
	check_eq(p.down_gear, [p.inventory.stack_at(1)] as Array[ItemStack], "the next time down: the bow, no armour")
	var want: Dictionary[int, int] = WorldItems.death_drop_counts(inv, Config.DEATH_DROP_HALF, 0)
	for slot: int in want:
		var st: ItemStack = inv.stack_at(slot)
		check(not st.def().is_tool() and not st.def().is_armor(), "the bag takes %s (no gear)" % st.id)
	check(want.has(3) and want[3] == 5, "the stones: half (the M4a rule unchanged)")
	check(not want.has(inv.hotbar_size + 1), "the spare armour stays (gear)")


## Repair at the anvil: its material gives the most worn one of the item (the worn armour included) its full durability;
## nothing worn = refused, nothing changes; missing material = refused; never seen = locked; the panel shows a repair row
## only while something is worn. M7-fix: all of it only with Gear.repair_on (Config.GEAR_REPAIR_AT_ANVIL): off, no repair row
## ever shows and a repair is refused with nothing changed. M7-rf (the human's decision of 2026-10-26, ● §3.0 R11 "공용 수행 =
## 누구나, 낮은 효율"): the switch is on and anyone repairs at the higher common cost, 2 of the material (PROVISIONAL
## Config.GEAR_REPAIR_COST_ANYONE; M7a took 1): one is refused (missing inputs) with nothing changed.
## Written out here: item -> its repair material.
const REPAIRS: Dictionary[StringName, StringName] = {
	&"sword_t1": &"ingot_iron", &"pickaxe_t1": &"ingot_iron", &"armor_t1": &"ingot_iron",
	&"bow_t1": &"ingot_copper", &"holy_light_t1": &"ingot_copper", &"sickle_t1": &"ingot_copper",
}


func _check_repair() -> void:
	var r: Crafting.Recipe = Crafting.recipe(&"repair_sword_t1")
	check_eq(Gear.repair_on, Config.GEAR_REPAIR_AT_ANVIL, "the repair switch starts as Config has it")
	check(Config.GEAR_REPAIR_AT_ANVIL, "Config: anyone repairs at the anvil (the human's decision, README \"M7-fix 수리\" -> M7-rf)")
	check_eq(Config.GEAR_REPAIR_COST_ANYONE, 2, "the provisional higher cost: two of the material")
	var off: Inventory = Inventory.new()
	off.add(&"sword_t1", 1)
	off.add(&"ingot_iron", 3)
	off.stack_at(0).durability = 30
	Gear.repair_on = false  # the switch kept for this check (put back below)
	var off_before: String = off.describe()
	check(not Crafting.shown_recipes(Crafting.ANVIL, off).has(r), "switch off: a worn sword shows no repair row")
	check_eq(Crafting.craft(r, "cleric", off).why, Crafting.WHY_NO_REPAIR, "switch off: the repair is refused")
	check_eq(off.describe(), off_before, "nothing changed")
	Gear.repair_on = Config.GEAR_REPAIR_AT_ANVIL
	_check_repair_on(r)
	_check_repair_every_item()


func _check_repair_on(r: Crafting.Recipe) -> void:
	check(r != null and r.is_repair() and r.station == Crafting.ANVIL and r.repair == &"sword_t1", "the sword's repair at the anvil")
	check_eq(r.inputs.size(), 1, "one kind of material")
	check_eq(r.inputs[0].item, &"ingot_iron", "iron ingots")
	check_eq(r.inputs[0].count, 2, "two of them (M7-rf: anyone's higher cost; M7a took one)")
	var inv: Inventory = Inventory.new()
	inv.add(&"sword_t1", 1)
	inv.add(&"sword_t1", 1)
	inv.add(&"ingot_iron", 7)
	inv.stack_at(0).durability = 60
	inv.stack_at(1).durability = 30
	check(Crafting.shown_recipes(Crafting.ANVIL, inv).has(r), "worn swords: the repair row shows")
	var o: Crafting.Outcome = Crafting.craft(r, "cleric", inv)
	check(o.ok(), "repaired (%s)" % o.why)
	check_eq([inv.stack_at(0).durability, inv.stack_at(1).durability], [60, 120], "the most worn one is full again")
	check_eq(inv.count_of(&"ingot_iron"), 5, "two ingots used")
	check(Crafting.craft(r, "cleric", inv).ok() and inv.stack_at(0).durability == 120, "the other one")
	check_eq(inv.count_of(&"ingot_iron"), 3, "two more used")
	check(not Crafting.shown_recipes(Crafting.ANVIL, inv).has(r), "nothing worn: no repair row")
	var before: String = inv.describe()
	check_eq(Crafting.craft(r, "cleric", inv).why, Crafting.WHY_NOTHING_TO_REPAIR, "nothing to repair")
	check_eq(inv.describe(), before, "nothing changed")
	var whole: Inventory = Crafting.copy_of(inv)
	whole.remove(2, whole.count_of(&"ingot_iron"))
	check_eq(Crafting.refusal(r, "cleric", whole), Crafting.WHY_NOTHING_TO_REPAIR, "nor with the last ingot spent: not that it is missing")
	check(CraftingPanel.short_of(r, "cleric", whole).is_empty(), "nor does its row send him for ingots")
	inv.stack_at(0).durability = 5
	inv.remove(2, 2)
	check_eq(inv.count_of(&"ingot_iron"), 1, "one ingot left")
	var one_before: String = inv.describe()
	check_eq(Crafting.refusal(r, "cleric", inv), Crafting.WHY_MISSING, "one ingot: missing inputs (the cost is two)")
	check_eq(CraftingPanel.short_of(r, "cleric", inv), r.inputs, "and its row says which it is")
	check_eq(Crafting.craft(r, "cleric", inv).why, Crafting.WHY_MISSING, "one ingot: the repair refused")
	check(inv.describe() == one_before and inv.stack_at(0).durability == 5, "the sword still worn, the ingot kept")
	check(inv.stack_at(2) != null and inv.stack_at(2).id == &"ingot_iron", "(the ingot in slot 3)")
	inv.remove(2, 1)
	check_eq(Crafting.craft(r, "cleric", inv).why, Crafting.WHY_MISSING, "no ingot: missing inputs")
	# Another tool worn more, of the same material: still the sword.
	var two: Inventory = Inventory.new()
	two.add(&"sword_t1", 1)
	two.add(&"pickaxe_t1", 1)
	two.add(&"ingot_iron", 2)
	two.stack_at(0).durability = 60
	two.stack_at(1).durability = 10
	check(Crafting.craft(r, "miner", two).ok(), "repaired with a more worn pickaxe carried")
	check_eq([two.stack_at(0).durability, two.stack_at(1).durability], [120, 10], "the sword, not the pickaxe")
	var armor: Inventory = Inventory.new()
	armor.add(&"ingot_iron", 2)
	armor.wear(ItemStack.new(&"armor_t1", 1, 0, 0))
	check(Crafting.craft(Crafting.recipe(&"repair_armor_t1"), "miner", armor).ok() and armor.armor.durability == 100
		and armor.count_of(&"ingot_iron") == 0, "the worn (broken) armour repaired for two ingots")
	var fresh: Inventory = Crafting.copy_of(armor)
	fresh.seen.clear()
	fresh.add(&"ingot_iron", 2)
	fresh.armor.durability = 3
	if Config.RECIPES_UNLOCK_ON_FIRST_GET:
		check_eq(Crafting.craft(Crafting.recipe(&"repair_armor_t1"), "miner", fresh).why, Crafting.WHY_LOCKED,
			"never had the armour itself (only worn by a copy): locked")


## M7-rf: every item with durability (all six, the table written out above): its repair is at the anvil only (no other
## station's panel shows it, a craft away from the anvil is the host's no-station check, test_net_build.gd), anyone may do it
## (every class), one of its material is refused, two restore the most worn one fully and leave the other as it was.
func _check_repair_every_item() -> void:
	check_eq(Config.GEAR_REPAIR_MATERIAL.size(), REPAIRS.size(), "six items repair")
	check_eq(Config.GEAR_REPAIR_SILVER.size() + 1, SILVER_REPAIRS.size(), "and six of silver (R79) and its hat")
	var all: Dictionary[StringName, StringName] = REPAIRS.duplicate()
	all.merge(SILVER_REPAIRS)
	all[&"hat_t1"] = &"ingot_iron"
	for item: StringName in all:
		var mat: StringName = all[item]
		var need: int = 1 if SILVER_REPAIRS.has(item) or item == &"hat_t1" else 2
		var rr: Crafting.Recipe = Crafting.recipe(StringName("repair_%s" % item))
		if not check(rr != null and rr.is_repair() and rr.repair == item, "%s has a repair" % item):
			continue
		check(rr.station == Crafting.ANVIL and rr.classes.is_empty() and rr.inputs.size() == 1 and rr.inputs[0].item == mat
			and rr.inputs[0].count == need, "%s: at the anvil, anyone's, %d %s" % [item, need, mat])
		for kind: StringName in [Crafting.ALCHEMY, Crafting.WORKBENCH, Crafting.RELIC, Crafting.HAND]:
			check(not Crafting.recipes_for(kind).has(rr), "%s's repair is not at the %s" % [item, kind])
		for class_id: String in CLASS_GEAR:
			var inv: Inventory = Inventory.new()
			var full: int = Gear.max_durability(item)
			if Gear.is_armor(item):
				inv.add(item, 1)
				inv.wear(ItemStack.new(item, 1, 0, full / 4))
				inv.stack_at(0).durability = full / 2
			else:
				inv.add(item, 1)
				inv.add(item, 1)
				inv.stack_at(0).durability = full / 2
				inv.stack_at(1).durability = full / 4
			if need > 1:
				inv.add(mat, need - 1)
				check_eq(Crafting.craft(rr, class_id, inv).why, Crafting.WHY_MISSING, "%s by a %s with one %s: refused" % [item, class_id, mat])
			inv.add(mat, 1)
			check(Crafting.shown_recipes(Crafting.ANVIL, inv).has(rr), "%s: the anvil's panel shows the repair" % item)
			var o: Crafting.Outcome = Crafting.craft(rr, class_id, inv)
			var worst: int = inv.piece(Gear.part_of(item)).durability if Gear.is_armor(item) else inv.stack_at(1).durability
			check(o.ok() and worst == full and inv.stack_at(0).durability == full / 2 and inv.count_of(mat) == 0,
				"%s by a %s with %d %s: the most worn one full (%d), the other as it was (%s)" % [item, class_id, need, mat, worst, o.why])


## Broken = base stats (Config.GEAR_BROKEN_UNUSABLE off): a broken tier-1 sword hits like the basic sword and still
## plays its action; broken armour has no defence; the debug drop keeps worn gear (a drop keeps no durability).
func _check_broken() -> void:
	var broken: ItemStack = ItemStack.new(&"sword_t1", 1, 0, 0)
	check_eq(Gear.attack_damage(broken, 14), 14, "a broken sword_t1: the basic 14")
	check_eq(Gear.unusable(broken), Config.GEAR_BROKEN_UNUSABLE, "usable while GEAR_BROKEN_UNUSABLE is off")
	var inv: Inventory = Inventory.new()
	inv.slots[0] = broken
	check_eq(WorldItems.use_action(Arena.spawn_feet(Vector2i(5, 5)), inv, 0, Vector2i(6, 5)), RigData.Anim.SWORD,
		"a broken sword still swings")
	var worn: Inventory = Inventory.new()
	worn.wear(ItemStack.new(&"armor_t1", 1, 0, 0))
	check_eq(Gear.defence(worn), 0, "broken armour: no defence")
	worn.armor.durability = 1
	check_eq(Gear.defence(worn), Config.ARMOR_T1_DEFENCE, "one point left: the full defence")
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var feet: Vector2 = Arena.spawn_feet(Vector2i(63, 53))
	var dropper: Inventory = Inventory.new()
	dropper.add(&"bow_t1", 1)
	dropper.add(&"bow_t1", 1)
	dropper.stack_at(0).durability = 50
	check_eq(WorldItems.drop(d, feet, dropper, 0, 0, Vector2i(64, 53)).why, WorldItems.WHY_WORN, "a worn bow is not dropped")
	check(WorldItems.drop(d, feet, dropper, 1, 0, Vector2i(64, 53)).ok(), "a full one is")


## main.tscn offline: each class's tier-1 weapon held lands its tier-1 damage on a heretic and wears 1 per attack (a
## swing at nothing wears too); a click with armour selected puts it on; the armour slot click takes it off; a death
## wears everything and the bag holds no gear.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	for c: String in CLASS_GEAR:
		main.spawn(c)
		var p: Player = main.player
		if not check(p != null and p.gear_on, "%s: an offline player with gear on" % c):
			return
		p.local_input = false
		var g: Array = CLASS_GEAR[c]
		var t1w: StringName = g[1]
		var t1d: int = g[3]
		p.inventory.add(t1w, 1)
		var slot: int = -1
		for i: int in p.inventory.hotbar_size:
			if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == t1w:
				slot = i
		p.inventory.select(slot)
		var arena: Arena = main.arenas[Config.MAP_SURFACE]
		arena.spawning = false
		var out: Vector2 = main.world.data.altar_center_px() + Vector2(0, Config.safe_radius_px() + 40.0)
		p.teleport(out)
		# Ranged weapons from farther (the knife would land first and cut the bow's 36-tick draw).
		var gap: float = 14.0 if Combat.attack_for(t1w).kind == Combat.Kind.MELEE else 56.0
		var h: HereticSim = arena.spawn_heretic(out + Vector2(gap, 0))
		var east: Vector2 = Combat.body_centre(h.pos)
		var attacks: int = 0
		for t: int in 120:
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, east, true, t == 0, false, TICK)
			main.step_combat(TICK)
			if h.hp < Config.HERETIC_HP:
				break
		attacks = 120 - p.inventory.stack_at(slot).durability
		check_eq(Config.HERETIC_HP - h.hp, t1d, "%s in main: %s lands %d" % [c, t1w, t1d])
		check_eq(attacks, 1, "%s: one attack wore 1" % c)
		h.hp = 0
		arena.heretics.clear()
		# A swing at nothing still wears (hit or miss): one click once the last action is over.
		var clicked: bool = false
		for t2: int in 160:
			var click: bool = not clicked and p.action_anim < 0 and p.vitals.alive() and not p.vitals.staggered()
			clicked = clicked or click
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, p.sim_position + Vector2(0, 40), true, click, false, TICK)
			main.step_combat(TICK)
		check_eq(p.inventory.stack_at(slot).durability, 118, "%s: a miss wore 1 too" % c)
	# Armour: a click with it selected puts it on; the armour slot click takes it off.
	main.spawn("paladin")
	var q: Player = main.player
	q.local_input = false
	q.inventory.add(&"armor_t1", 1)
	var aslot: int = 0
	for i2: int in q.inventory.hotbar_size:
		if q.inventory.stack_at(i2) != null and q.inventory.stack_at(i2).id == &"armor_t1":
			aslot = i2
	q.inventory.select(aslot)
	q.begin_tick()
	q.tick_controls(Vector2i.ZERO, q.sim_position + Vector2(0, 16), true, true, true, TICK)
	check(q.inventory.armor != null and q.inventory.stack_at(aslot) == null, "a click with armour selected: worn")
	check_eq(q.action_anim, -1, "no action played")
	main.hud.set_open(true)
	main.hud.armor_clicked.emit()
	check(q.inventory.armor == null and q.inventory.count_of(&"armor_t1") == 1, "the armour slot click: taken off")
	# The real mouse: the click on the slot is the HUD's alone. Not the held item's: the piece is not put back on (it lands in the
	# selected, empty slot it was worn from), no potion is drunk; the next click in the world is the player's again.
	q.local_input = true
	for what: StringName in [&"", &"potion_healing"]:
		Gear.equip(q.inventory, aslot)
		q.vitals.hp = 40
		if not what.is_empty():
			q.inventory.add(what, 2)
		check(q.inventory.armor != null and q.inventory.selected == aslot, "setup: worn, '%s' selected" % what)
		await _mouse_click(Vector2(Hud.armor_slot_origin(q.inventory.hotbar_size, main.hud.view_size())) + Vector2(9, 9))
		check(q.inventory.armor == null and q.inventory.count_of(&"armor_t1") == 1, "a real click on the armour slot: off, and it stays off ('%s' selected)" % what)
		check(q.action_anim < 0 and q.inventory.count_of(&"potion_healing") == (0 if what.is_empty() else 2), "and nothing was used")
	await _mouse_click(Vector2(60, 60))
	check_eq(q.action_item, &"potion_healing", "a click in the world after it: the potion is drunk")
	q.local_input = false
	for t: int in 120:
		q.begin_tick()
		q.step_frame(NetProtocol.InputFrame.new(), TICK)
	q.inventory.remove(aslot, 2)
	for i3: int in q.inventory.size():
		if q.inventory.stack_at(i3) != null and q.inventory.stack_at(i3).id == &"armor_t1" and i3 != aslot:
			q.inventory.move(i3, aslot)
	main.hud.set_open(false)
	await _check_bag_clicks(main)
	await _check_wear_click(main)
	await _check_worn_panel(main)
	_check_repair_twice(main)
	_check_cards_shown(main)
	# A death: the gear wears, the bag takes none of it.
	q.inventory.add(&"sword_t1", 1)
	q.inventory.add(&"stone_a", 6)
	Gear.equip(q.inventory, aslot)
	for i4: int in q.inventory.hotbar_size:
		if q.inventory.stack_at(i4) != null and q.inventory.stack_at(i4).id == &"sword_t1":
			q.inventory.select(i4)
	q.down_gear = Gear.in_use(q.inventory, q.class_id())  # as going down with the sword in hand
	main._on_died(q)
	check_eq(q.inventory.armor.durability, 80, "death: the worn armour 100 -> 80")
	check_eq(q.inventory.count_of(&"sword_t1"), 1, "the tier-1 sword stays")
	var sword: ItemStack = null
	for s: ItemStack in q.inventory.slots:
		if s != null and s.id == &"sword_t1":
			sword = s
	check(sword != null and sword.durability == 96, "and wore 120 -> 96")
	check_eq(q.inventory.count_of(&"stone_a"), 3, "the stones: half in the bag (M4a)")


## The hotbar full, what is made or taken off lies in the bag: a real click on it there changes it with the stack in hand, and uses nothing.
func _check_bag_clicks(main: Main) -> void:
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var kept: Array[ItemStack] = []
	for s: ItemStack in inv.slots:
		kept.append(s.copy() if s != null else null)
	var was: int = inv.selected
	inv.clear()
	for id: StringName in [&"stone_a", &"mushroom_a", &"mushroom_b", &"mushroom_c", &"wild_healing", &"wild_buff", &"potion_healing"]:
		inv.add(id, 5)
	inv.add(&"armor_t1", 1)
	inv.select(7)
	main.equip_armor(7)
	inv.add(Combat.class_weapon(p.class_id()), 1)
	inv.select(6)
	p.vitals.hp = 40
	main.toggle_hand()
	main.craft_row(main.hud.crafting.recipes.find(Crafting.recipe(&"axe")))
	main.close_crafting()
	var at: int = inv.hotbar_size
	check_eq(inv.stack_at(at).id if inv.stack_at(at) != null else &"", &"axe", "the hotbar full: the axe made lies in the bag")
	p.local_input = true
	main.toggle_tab()
	check(main.hud.open and not p.ui_locked, "setup: the walkable inventory")
	await _click_slot(main, at)
	check(inv.selected == 6 and inv.selected_action() == RigData.Anim.AXE and inv.stack_at(at).id == &"potion_healing",
		"a click on it: the axe in hand, the potions in its place (%s)" % inv.describe())
	check(inv.count_of(&"potion_healing") == 5 and p.vitals.hp == 40 and p.action_anim < 0, "and nothing is used")
	await _click_slot(main, 2)
	check(inv.selected == 2 and p.action_anim < 0, "a click on a hotbar slot takes it in hand")
	main.unequip_armor()
	var worn_at: int = at + 1
	check_eq(inv.stack_at(worn_at).id if inv.stack_at(worn_at) != null else &"", &"armor_t1", "the armour taken off lies in the bag")
	await _click_slot(main, worn_at)
	check(inv.selected_stack().id == &"armor_t1" and inv.armor == null, "a click: in hand, not worn yet")
	await _click_slot(main, at + 5)
	check(inv.selected_stack() == null and inv.stack_at(at + 5).id == &"armor_t1", "a click on an empty bag slot puts the stack in hand there")
	# The same tool, worn out in hand and new in the bag: they change places too (neither can fill the other up).
	inv.slots[2] = ItemStack.new(&"pickaxe_t1", 1, ItemDB.Grade.NONE, 0)
	inv.slots[at + 2] = ItemStack.new(&"pickaxe_t1", 1, ItemDB.Grade.NONE)
	await _click_slot(main, at + 2)
	check(inv.selected == 2 and inv.selected_stack().durability == Gear.max_durability(&"pickaxe_t1") and inv.stack_at(at + 2).durability == 0,
		"a click on a new pickaxe with the broken one in hand: the new one in hand, the broken one in the bag")
	# Praying: the bag opens and its slots move all the same (the host's rule too: SessionHost._blocked_while_praying).
	p.prayer_role = Prayer.Role.PRAYING
	await _click_slot(main, at + 2)
	check(inv.selected_stack().durability == 0 and inv.stack_at(at + 2).durability > 0, "praying: a click moves them all the same")
	p.prayer_role = Prayer.Role.NONE
	# A session: the host has the inventory; the click is a request, the same click again before the answer is none.
	var role: int = main.net.role
	main.net.role = NetSession.Role.CLIENT
	var text: String = inv.describe()
	p._buffer_use = 5
	main.click_slot(at)
	check(p._buffer_use == 0, "in a session: a press kept from before the click is forgotten, as offline")
	main.click_slot(at)
	var asked: Array[NetProtocol.InputFrame] = main.net.local_ops.duplicate()
	check(inv.describe() == text and asked.size() == 1 and asked[0].op == NetProtocol.Op.SWAP and asked[0].slot == at and asked[0].count == inv.selected,
		"in a session: one request, however often it is clicked, and nothing moves here")
	main.click_slot(at + 2)
	check(main.net.local_ops.size() == 2 and main.net.local_ops[1].slot == at + 2, "another slot is another one")
	main.net.local_ops.clear()
	inv.slots[inv.selected] = null
	main.click_slot(Config.INVENTORY_SLOTS - 1)
	check(inv.stack_at(Config.INVENTORY_SLOTS - 1) == null and main.net.local_ops.is_empty(), "nothing in hand, nothing there: nothing is asked")
	main.net.role = role
	p.local_input = false
	main.toggle_tab()
	inv.clear()
	inv.load_state(kept, was)


## The anvil's panel: a repair done, the same press or click again meets the same row (nothing to repair), not the row that moved up.
func _check_repair_twice(main: Main) -> void:
	var inv: Inventory = main.player.inventory
	var kept: Array[ItemStack] = []
	for s: ItemStack in inv.slots:
		kept.append(s.copy() if s != null else null)
	var was: int = inv.selected
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	for next: StringName in [&"repair_pickaxe_t1", &"armor_rare"]:
		inv.clear()
		for pair: Array in [[&"sword_t1", 1], [&"ingot_iron", 10]] + ([[&"pickaxe_t1", 1]] if next == &"repair_pickaxe_t1" else [[&"rare_essence", 3], [&"hide_fine", 2]]):
			var id: StringName = pair[0]
			var n: int = pair[1]
			inv.add(id, n)
		for i: int in inv.size():
			if inv.stack_at(i) != null and inv.stack_at(i).durability > 0:
				inv.stack_at(i).durability = 3
		main.open_crafting(at)
		var panel: CraftingPanel = main.hud.crafting
		var row: int = panel.recipes.find(Crafting.recipe(&"repair_sword_t1"))
		if not check(row >= 0 and panel.recipes.size() > row + 1 and panel.recipes[row + 1].id == next, "%s: the row under the sword's repair (%s)" % [next, panel.recipes.map(func(r: Crafting.Recipe) -> StringName: return r.id)]):
			main.close_crafting()
			continue
		var point: Vector2 = Vector2(panel.output_slot(row)) + Vector2(4, 4)
		panel.click_at(point)
		check(inv.count_of(&"ingot_iron") == 8 and Gear.most_worn(inv, &"sword_t1") == null, "%s: the sword repaired for two ingots" % next)
		panel.click_at(point)
		main.craft_row(panel.selected)
		check(panel.selected_recipe() == Crafting.recipe(&"repair_sword_t1") and inv.count_of(&"ingot_iron") == 8, "%s: again, a click and a key: still the sword's row, nothing spent" % next)
		check(inv.count_of(&"rare_essence") == (0 if next == &"repair_pickaxe_t1" else 3), "%s: the essence kept" % next)
		main.close_crafting()
		main.open_crafting(at)
		check(not panel.recipes.has(Crafting.recipe(&"repair_sword_t1")), "%s: opened again: no row for a whole sword" % next)
		main.close_crafting()
	inv.clear()
	inv.load_state(kept, was)


## Gear.betters (the merchant's gold arrow): only over what is worn or fought with, and only for one's class.
func _check_first_silver() -> void:
	var inv: Inventory = Inventory.new()
	inv.add(&"sword_t1", 1)
	inv.armor = ItemStack.new(&"armor_rare", 1, 0)
	for id: StringName in Config.GEAR_REPAIR_SILVER:
		check(Gear.first_silver(inv, id), "%s: the first silver, the rare armour is none" % id)
	for id: StringName in [&"sword_t1", &"armor_rare", &"ingot_silver"] as Array[StringName]:
		check(not Gear.first_silver(inv, id), "%s is no silver gear" % id)
	inv.slots[20] = ItemStack.new(&"bow_t2_ice", 1, 0, 0)
	check(not Gear.first_silver(inv, &"sword_t2"), "one in the bag, broken, an element on it: not the first")
	inv.slots[20] = null
	inv.armor = ItemStack.new(&"armor_t2", 1, 0)
	check(not Gear.first_silver(inv, &"sword_t2"), "one on: not the first")
	# Its sparks: two at a time, small, from round the anvil's body (bare itself) outward, no two the same way.
	var feel: Feel = add_node(Feel.new()) as Feel
	var at: Vector2 = Vector2(400, 400)
	var body: Rect2 = Rect2(at.x - Config.ANVIL_FOOTPRINT.x * Config.TILE / 2.0, at.y - Config.TILE, Config.ANVIL_FOOTPRINT.x * Config.TILE, Config.TILE)
	var ways: Array[Vector2] = []
	for i: int in Feel.FIRST_ORDER.size():
		feel._frame = -1
		feel._first_pair(i, at)
	for n: Node in feel.get_children():
		var spark: Feel.Spark = n as Feel.Spark
		var out: Vector2 = spark.start - (at - Vector2(0, Feel.FIRST_UP))
		check(is_equal_approx(spark.scale.x, Feel.BURN_SCALE) and not body.has_point(spark.start) and out.dot(spark.fly) > 0.0, "a spark at %s flies %s" % [spark.start, spark.fly])
		check(not ways.has(spark.fly), "%s: not the way of another" % spark.fly)
		ways.append(spark.fly)
	check_eq(ways.size(), 2 * Feel.FIRST_ORDER.size(), "all of them")
	feel.get_parent().remove_child(feel)
	feel.free()


func _check_to_repair() -> void:
	var inv: Inventory = Inventory.new()
	check_eq(Gear.to_repair(inv), 0, "nothing")
	inv.slots[0] = ItemStack.new(&"sword", 1, 0)  # wears no more than a plank does
	inv.slots[1] = ItemStack.new(&"sword_t1", 1, 0, 61)
	inv.slots[2] = ItemStack.new(&"sword_t2_fire", 1, 0)
	check_eq(Gear.to_repair(inv), 0, "over half, new, or never wearing: none")
	inv.slots[1].durability = 60
	inv.slots[20] = ItemStack.new(&"bow_t1", 1, 0, 0)
	inv.armor = ItemStack.new(&"armor_t2", 1, 0, 65)
	check_eq(Gear.to_repair(inv), 3, "half gone in hand's reach, broken in the bag, the armour on")
	for kind: StringName in Crafting.STATION_OF.values():
		check(NamesKo.station_prompt(kind, 3).contains("고칠 것 3") == (kind == Crafting.ANVIL), "%s: the anvil's alone" % kind)
	check(not NamesKo.station_prompt(Crafting.ANVIL, 0).contains("고칠"), "nothing to mend: as before")
	check(NamesKo.way_prompt(Config.MAP_DUNGEON2, 3) == "타락한 던전으로 · 고칠 것 3" and NamesKo.way_prompt(Config.MAP_SURFACE, 3) == "지상으로", "told on the way down, not on the way up")
	Gear.repair_on = false
	check_eq(Gear.to_repair(inv), 0, "no repairs in this game: none")
	Gear.repair_on = Config.GEAR_REPAIR_AT_ANVIL


func _check_betters() -> void:
	var inv: Inventory = Inventory.new()
	inv.add(&"sword", 1)
	var iron: ItemStack = ItemStack.new(&"sword_t1", 1, 0)
	check(Gear.betters(inv, iron, "paladin"), "an iron sword over the first one")
	check(not Gear.betters(inv, ItemStack.new(&"bow_t1", 1, 0), "paladin") and not Gear.betters(inv, iron, "archer"), "not another class's")
	check(Gear.betters(inv, ItemStack.new(&"armor_t1", 1, 0), "archer"), "an armour with none on: anyone's")
	inv.slots[0] = ItemStack.new(&"sword_t2", 1, 0, 9)
	inv.armor = ItemStack.new(&"armor_t2", 1, 0, 9)
	check(not Gear.betters(inv, iron, "paladin") and not Gear.betters(inv, ItemStack.new(&"armor_t1", 1, 0), "paladin"), "nor under silver, worn as it is")
	inv.slots[0].durability = 0
	inv.armor.durability = 0
	check(Gear.betters(inv, iron, "paladin") and Gear.betters(inv, ItemStack.new(&"armor_t1", 1, 0), "paladin"), "over broken silver it is")
	check(not Gear.betters(inv, inv.armor, "paladin") and not Gear.betters(inv, inv.slots[0], "paladin") and not Gear.betters(inv, ItemStack.new(&"planks", 1, 0), "paladin"),
		"nothing over itself, nor a plank")


## What the cards leave unsaid: where a bar is melted, on the row that melts it; that a piece of gear is a material; the pool twice.
func _check_words() -> void:
	var bare: Array[StringName] = []
	for r: Crafting.Recipe in Crafting.recipes():
		if not r.is_repair() and not r.is_upgrade() and r.call.is_empty() and NamesKo.only_made(r):
			bare.append(r.output)
			var bag: Inventory = Inventory.new()
			bag.add(r.inputs[0].item, r.inputs[0].count)
			check(not InfoCard.of_recipe(r, "paladin", bag, null).says(NamesKo.item_note(r.output)) and InfoCard.of_stack(ItemStack.new(r.output, 1, 0)).says(NamesKo.item_note(r.output)),
				"%s: where it is made, in the bag alone" % r.id)
		for i: Crafting.Ingredient in r.inputs:
			for id: StringName in i.items():
				var gear: bool = Gear.max_durability(id) > 0
				check(not gear or r.enchants(), "%s: gear goes in to be enchanted, never as a material" % r.id)
				check(InfoCard._used_line(ItemStack.new(id, 1, 0)).begins_with("원소를 입히는 곳: " if gear else "재료로 쓰는 곳: ") or not r.call.is_empty(), "%s: said so" % id)
	check_eq(bare, [&"planks", &"ingot_copper", &"ingot_iron", &"ingot_silver"] as Array[StringName], "the planks and the bars")
	var inv: Inventory = Inventory.new()
	inv.wear(ItemStack.new(&"armor_t1", 1, 0, 60))
	var kept: int = 0
	for on: StringName in Element.ALL + [&""]:
		inv.armor = ItemStack.new(&"armor_t1" if on.is_empty() else Element.variant(&"armor_t1", on), 1, 0, 60)
		for of: StringName in Element.ALL + [&""]:
			for left: int in [130, 60, 9]:
				var silver: ItemStack = ItemStack.new(&"armor_t2" if of.is_empty() else Element.variant(&"armor_t2", of), 1, 0, left)
				var c: InfoCard.Content = InfoCard.of_gear(silver, inv)
				var told: bool = c.says(NamesKo.item_does(silver.id, 0))
				kept += 1 if told else 0
				check(told != c.says(NamesKo.COMPARE_STEADY) and c.says(NamesKo.COMPARE_WORN), "%s over %s, %d left: the pool once, and what it is set beside" % [silver.id, inv.armor.id, left])
	note("the silver armour's own words kept in %d of 48" % kept)


## The pictures that turn on where he, the anvil, the chests and the merchant stand; the others are drawn over the same place as "compare".
const PLACED: PackedStringArray = ["compare", "hint", "door", "chest", "many", "batch", "stow", "beside", "mend", "peek", "shop", "sell"]


## The anvil's pictures are there on --map=new too: its village takes the stations on its green (Village.has_green), and a chest beside them (before
## the green they stood outside the village, 23 tiles from the altar, where no chest stands: one stands only in the village or the light).
func _check_shows_on_the_new_map() -> void:
	Village.new_kind = Village.Kind.RIVER
	await _check_shows(PLACED)
	Village.new_kind = Village.Kind.NONE


## --test-gear (core/gear_show.gd): the pictures it is for are there.
func _check_shows(shows: PackedStringArray = GearShow.SHOWS) -> void:
	for what: String in shows:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--no-save"]))
		add_node(main)
		await await_frames(2)
		main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-gear=" + what, "--frames=1"])))
		if what.begins_with("hammer"):
			main.set_physics_process(false)  # a blow is gone HAMMER_REST_TICKS later, which a busy machine runs in three drawn frames
		await await_frames(GearShow.AFTER + 3)
		for i: int in 60:  # he is told by the steps, of which a frame drawn may have none
			if (what != "vow_told" or main._vow_told == 2) and (what not in ["low", "broke"] or not main.hud._wear_flash.is_empty()):
				break
			await tree.physics_frame
		var d: WorldData = main.world.data
		check(Movement.can_stand(d, main.player.sim_position), "%s: he stands where he can" % what)
		if Village.new_kind == Village.Kind.RIVER:
			check(Village.kind_of(d) == Village.Kind.RIVER, "%s: the new map" % what)
			if what != "door":
				check(Village.rect(d).has_point(Aim.feet_cell(main.player.sim_position)), "%s: in its village" % what)
		check_eq(d.footprints(WorldData.PLACEABLE_CHEST).size(), 2 if what == "beside" else 1 if what in ["chest", "batch", "stow", "stow_left", "refill", "refilled", "mend", "peek", "makes_chest", "better_chest", "find", "find_chest", "marks"] else 0, "%s: its chests, none left over" % what)
		match what:
			"vow":
				check(main.crafting_open() and main.hud.crafting.selected_recipe().vow == &"few_wounds" and main.hud.card_now() != null, "vow: its row's card")
			"vow_names":
				check(main.hud.card_now() != null and main.hud.card_now().says(NamesKo.hint("rename")), "vow_names: the card of the weapon's row")
			"vow_held":
				check(main.hud.card_now() != null and main.hud.card_now().says(NamesKo.vow_on(&"few_wounds", "paladin")), "vow_held: what he took, in the same card")
			"vow_row":
				check(main.crafting_open() and main.hud.crafting.selected_recipe().vow == &"few_wounds" and main.hud.card_now().says(NamesKo.refusal(Crafting.WHY_VOW_HELD, "recipe")), "vow_row: its row says it is taken")
			"vow_tomb":
				check(main.crafting_open() and main.hud.card_now().title == NamesKo.VOW_ROW_TOMB, "vow_tomb: its card at the bench")
			"vow_saint":
				check(main.crafting_open() and main.hud.card_now().says(NamesKo.VOW_HOLDS.format({"held": NamesKo.held(Vow.holding(&"remembers_iron", main.player))})), "vow_saint: what breaks it, in the card")
			"vow_told":
				check(main.vow.taken == &"remembers_iron" and main._vow_told == 2 and not main.boss_fight().sim.awake() and Array(main.hud._note_texts).filter(func(t: String) -> bool: return t.contains("이대로 깨우면")).size() == 1,
					"vow_told: at his room, he asleep, and told")
			"marks":
				var bag: Inventory = main.player.inventory
				var seen: Array[bool] = [false, false]
				for s: ItemStack in bag.slots:
					if s != null:
						check(main.hud.vow_mark(s).is_empty() == not (Gear.tier(s.id) >= 2 and s.max_durability() > 0), "%s: %s" % [what, s.id])
						seen[0] = seen[0] or not main.hud.vow_mark(s).is_empty()
						seen[1] = seen[1] or main.hud.chest.ribboned(s)
				check(main.chest_open() and seen == [true, true] and main.hud.card_now() == null and main.hud.slot_piece().id == &"hat_t2", "%s: both kinds on one screen, no card, the silver hat in its slot" % what)
			"marks_card":
				check(main.hud.card_now().icon == &"armor_t2" and main.hud.card_now().says(NamesKo.VOW_CARRIED), "marks_card: why, on its card")
			"marks_fight":
				var bar: Array[ItemStack] = main.player.inventory.slots.slice(0, main.player.inventory.hotbar_size)
				check(main.boss_fight().sim.awake() and main.vow.begun, "marks_fight: he is awake")
				check_eq(bar.filter(func(s: ItemStack) -> bool: return main.hud.vow_mark(s) == NamesKo.VOW_USED).map(func(s: ItemStack) -> StringName: return s.id), Array(GearShow.BOTTLES), "marks_fight: the bottle, the soup and the holy water, on the hotbar")
			"vow_fight", "vow_broken":
				check(main.boss_fight().sim.awake() and main.hud.vow_line.is_empty() == (what == "vow_broken"), "%s: the line under his bar (%s)" % [what, main.hud.vow_line])
			"vow_kept":
				check(main.vow.shown() == &"few_wounds" and main.hud._held_name.begins_with(NamesKo.VOWS[&"few_wounds"]), "vow_kept: the weapon in hand by its name (%s)" % main.hud._held_name)
			"chest":
				var silver: Crafting.Recipe = main.hud.crafting.selected_recipe()
				check(main.crafting_open() and silver != null and silver.output == &"armor_t2" and Crafting.from_chests(main.player.inventory, silver.inputs[0], main.hud.crafting.chests) > 0, "chest: the row, its silver the chest's")
			"many":
				check(main.crafting_open() and main.player.inventory.count_of(&"ingot_silver") >= Config.CRAFT_MANY, "many: made (%d)" % main.player.inventory.count_of(&"ingot_silver"))
			"pin", "pinned":
				check(main.hud.pinned != null and main.hud.pinned.output == &"armor_t2" and main.crafting_open() == (what == "pinned"), "%s: kept" % what)
				check((main.hud.pin_line().size() == 2) == (what == "pin"), "%s: the line on the screen" % what)
			"hat", "hat_on", "hat_none":
				check(main.hud.card_now() != null and main.hud.card_now().says("입고 있습니다 · 클릭하면 벗습니다" if what == "hat_on" else NamesKo.PART_MAKE if what == "hat_none" else NamesKo.PART_WEAR), "%s: the hat's place, its card" % what)
			"hat_iron", "hat_silver", "hat_ice", "hat_earth", "hat_sell":
				var hat: StringName = GearShow.HATS.get(what, &"hat_t1")
				check(main.hud.card_now() != null and main.hud.card_now().icon == hat and main.shop_open() == (what == "hat_sell"), "%s: %s's card" % [what, hat])
			"batch":
				var row: Crafting.Recipe = main.hud.crafting.selected_recipe()
				check(main.crafting_open() and row.id == &"ingot_silver" and main.hud.card_now().says(NamesKo.batch(main.hud.crafting.batch_now())) and main.hud.crafting.batch_now().times == 3, "batch: three, said (%d)" % main.hud.crafting.batch_now().times)
				var up: InputEventKey = InputEventKey.new()
				up.keycode = KEY_SHIFT
				up.physical_keycode = KEY_SHIFT
				Input.parse_input_event(up)
			"stow":
				var bag: Inventory = main.player.inventory
				var from: int = bag.hotbar_size
				check(main.chest_open() and bag.slots[from] == null and bag.slots[from + 1].count == 7 and bag.slots[from + 2].count == 7, "stow: the silver in, the hide and the planks not")
			"refill":
				check(main.chest_open() and main._fills_now() and main.player.inventory.count_of(&"potion_healing") == 1, "refill: one potion left, the header names the key")
			"refilled":
				check(main.chest_open() and main.player.inventory.count_of(&"potion_healing") == 3 and main.player.inventory.count_of(&"torch") == 5
					and main.hud._note_texts.has("채움: %s 2 외 1가지 · 모자람: %s 2" % [NamesKo.item(&"potion_healing"), NamesKo.item(&"holy_water")]), "refilled: %s" % main.hud._note_texts)
			"stow_left":
				var had: Inventory = main.player.inventory
				var first: int = had.hotbar_size
				check(main.chest_open() and had.slots[first].count == 7 and had.slots[first + 1] == null and main.hud.chest.ribboned(had.slots[first]) and main.hud.card_now().says(NamesKo.hint("unstay")),
					"stow_left: the hide in, the silver to stay, its card")
			"peek":
				check(not main.chest_open() and main.hud.prompt.size() == 2 and main.hud.prompt[1] == NamesKo.PROMPT_CHEST and main.hud.peeking, "peek: the chest aimed at, shut: %s" % main.hud.prompt)
				var three: Array[StringName] = main.hud.peek.keys()
				check(three.size() == Hud.PEEKS and three[0] == &"stone_a" and main.hud.peek[&"stone_a"] == 80, "peek: its three, the stones first: %s" % main.hud.peek)
			"beside":
				var past: int = main.player.inventory.hotbar_size
				check(main.chest_open() and main.player.inventory.slots[past] == null and main.player.inventory.slots[past + 1].count == 7 and main.player.inventory.slots[past + 2] == null
					and " / ".join(main.hud._note_texts).contains(" (곁 창고에도)"), "beside: the silver in, the planks into the other: %s" % main.hud._note_texts)
			"mend":
				var mend: Crafting.Recipe = Crafting.recipe(&"repair_sword_t1")
				check(main.crafting_open() and main.hud.crafting.selected_recipe() == mend and main.hud.crafting.mends_from_chest(mend, mend.inputs[0].item), "mend: the row, its iron the chest's")
			"hammer", "hammered":
				var h: Hammer = main.hud.crafting.hammer
				check(h != null and h.blow == (Hammer.Blow.HIT if what == "hammered" else Hammer.Blow.NONE), "%s: on the panel" % what)
			"first":
				var said: String = NamesKo.first_silver(&"armor_t2")
				check(main.hud._note_texts.has(said) and main._pieces(&"armor_t2") == 1, "first: made, and the note (%s)" % main.hud._note_texts)
				main.hud._note_texts.clear()
				main.hud._note_until.clear()
				main.player.inventory.add(&"ingot_silver", 10)
				main.hud.crafting.hammer = null  # the first has cooled
				main.craft_row(main.hud.crafting.selected)
				check(main._pieces(&"armor_t2") == 2 and not main.hud._note_texts.has(said), "first: the second is no first")
			"hint":
				check(main.hud.prompt.size() == 2 and main.hud.prompt[1] == "제작 · 모루 · 고칠 것 2", "hint: the anvil's prompt counts both: %s" % main.hud.prompt)
				var mine: Inventory = main.player.inventory
				mine.stack_at(mine.selected).durability = mine.stack_at(mine.selected).max_durability()
				await _hud_looks(main)
				check(main.hud.prompt[1] == "제작 · 모루 · 고칠 것 1", "hint: one mended: %s" % main.hud.prompt)
			"door":
				check(main.hud.prompt.size() == 2 and main.hud.prompt[1] == "던전으로 · 고칠 것 2", "door: the way down counts both: %s" % main.hud.prompt)
				var worn_down: Inventory = main.player.inventory
				worn_down.stack_at(worn_down.selected).durability = worn_down.stack_at(worn_down.selected).max_durability()
				worn_down.armor.durability = worn_down.armor.max_durability()
				await _hud_looks(main)
				check(main.hud.prompt.size() == 2 and main.hud.prompt[1] == "던전으로", "door: all mended, as before: %s" % main.hud.prompt)
			"worn":
				check(main.hud.worn.visible and main.hud.worn._lines.size() >= 3, "worn: the panel is there")
			"wear":
				check(main.hud.card_now().says(NamesKo.hint("wear")) and main.hud.card_now().says(NamesKo.COMPARE_WORN), "wear: the bag's armour, its card")
			"light":
				check(main.hud.card_now().says("대시 스태미나 35→28") and main.hud.card_now().says(NamesKo.COMPARE_FLINCHES), "light: one trait for the other")
			"light_on":
				check(main.hud._note_texts.has(NamesKo.dash_armor_note(&"armor_rare")) and main.player.dash_cost() == 28 and main.hud.stamina_color() == Hud.STAMINA_FILL, "light_on: said, and 30 is enough (%d)" % main.player.vitals.stamina)
			"shop", "sell":
				var card: InfoCard.Content = main.hud.card_now()
				check(main.shop_open() and card != null and card.says(NamesKo.COMPARE_HAND), "%s: the merchant's card compares" % what)
				check(card != null and card.says(NamesKo.hint("sell_one")) == (what == "sell"), "%s: the right card" % what)
				check_eq(main.hud.shop.class_id, main.player.class_id(), "%s: the shop knows whose" % what)
				if what == "shop":
					check(main.hud.shop.better(main.hud.shop.selected), "shop: the offer picked is marked")
					main.player.inventory.wear(ItemStack.new(&"armor_t2", 1, 0))
					for i: int in Shop.offers().size():
						check(not main.hud.shop.better(i) or not Gear.is_armor(Shop.offers()[i].item), "shop: under silver no armour of his is")
				# A Shift+click on armour, from habit: nothing is sold; a click sells it.
				var lies: int = main.player.inventory.slots.find_custom(func(s: ItemStack) -> bool: return s == null)
				main.player.inventory.slots[lies] = ItemStack.new(&"armor_t1", 1, 0)
				var there: Vector2 = Vector2(Hud.slot_origin(lies, main.player.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5)
				check(main.hud.shop.click_at(there, true) and main.player.inventory.stack_at(lies) != null, "%s: Shift+click keeps the armour" % what)
				main.hud.shop.click_at(there)
				check(main.player.inventory.stack_at(lies) == null, "%s: a click sells it" % what)
				# The empty armour slot: no word of a Shift+click.
				main.player.inventory.armor = null
				_hover_armor(main)
				check(not main.hud.card_now().says(NamesKo.hint("wear")), "%s: the armour slot does not tell of wearing" % what)
			"low":
				check(main.hud._note_texts.has(NamesKo.gear_low(&"sword_t1")), "low: the note is there (%s)" % main.hud._note_texts)
			"broke":
				check(main.hud._note_texts.has(NamesKo.gear_broke(&"sword_t1", true, false)), "broke: the note is there (%s)" % main.hud._note_texts)
			"compare":
				check(main.crafting_open() and main.hud.crafting.selected_recipe().output == &"armor_t2", "compare: the anvil on the silver armour")
				main.hud.hover_at(Hud.NOWHERE)
				check(main.hud.card_now().says(NamesKo.COMPARE_STEADY), "beside the iron one worn")
		main.get_parent().remove_child(main)
		main.free()


## The cards the HUD itself shows (Hud.card_now) over a bag slot, a chest's, at the anvil and at the merchant: each beside what is in hand.
func _check_cards_shown(main: Main) -> void:
	var inv: Inventory = main.player.inventory
	var hud: Hud = main.hud
	var kept: Array[ItemStack] = []
	for s: ItemStack in inv.slots:
		kept.append(s.copy() if s != null else null)
	var was: int = inv.selected
	inv.clear()
	var bow: int = Combat.attack_for(&"bow").damage
	var says: String = "피해 %d→%d" % [Collection.arrow_damage(bow, main.player), Collection.arrow_damage(Gear.attack_damage(ItemStack.new(&"bow_t1", 1, 0), bow), main.player)]
	inv.add(&"bow", 1)
	inv.add(&"bow_t1", 1)
	inv.add(&"planks", 9)
	inv.add(&"ingot_copper", 9)
	inv.select(0)
	hud.set_open(true)
	hud.hover_at(Vector2(Hud.slot_origin(1, inv.hotbar_size, hud.view_size())) + Vector2(5, 5))
	check(hud.card_now().says(NamesKo.COMPARE_HAND) and hud.card_now().says(says), "the bag: beside the bow in hand, %s" % says)
	hud.set_open(false)
	var chest: WorldData.Chest = WorldData.Chest.new()
	chest.slots[0] = ItemStack.new(&"bow_t1", 1, 0)
	hud.chest.open_for(chest, Rect2i(60, 50, 1, 1), main.current_map, inv)
	hud.set_open(true)
	hud.hover_at(Vector2(hud.chest.slot_origin(0)) + Vector2(5, 5))
	check(hud.card_now().says(says) and hud.card_now().says(NamesKo.hint("take")), "a chest's bow the same")
	hud.chest.close()
	hud.set_open(false)
	inv.slots[1] = null
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	main.open_crafting(at)
	hud.crafting.selected = hud.crafting.recipes.find(Crafting.recipe(&"bow_t1"))
	hud.hover_at(Hud.NOWHERE)
	check(hud.crafting.selected >= 0 and hud.card_now().says(says), "the anvil's row too")
	main.close_crafting()
	hud.shop.open_for(Shop.new(), inv, Vector2i(60, 50), main.current_map)
	hud.set_open(true)
	hud.shop.selected = Shop.offers().find_custom(func(o: Shop.Offer) -> bool: return o.item == &"bow_t1")
	hud.hover_at(Hud.NOWHERE)
	check(hud.shop.selected >= 0 and hud.card_now().says(says) and hud.card_now().says(NamesKo.COMPARE_HAND), "and the merchant's")
	inv.slots[1] = ItemStack.new(&"bow_t1", 1, 0)
	hud.hover_at(Vector2(Hud.slot_origin(1, inv.hotbar_size, hud.view_size())) + Vector2(5, 5))
	check(hud.card_now().says(says) and hud.card_now().says(NamesKo.hint("sell_one")), "sold to him: the better bow says so beside its price")
	hud.shop.close()
	hud.set_open(false)
	inv.clear()
	inv.load_state(kept, was)


func _click_slot(main: Main, i: int) -> void:
	await _mouse_click(Vector2(Hud.slot_origin(i, main.player.inventory.hotbar_size, main.hud.view_size())) + Vector2(9, 9))


## The worn gear's panel beside the open bag (ui/worn_panel.gd): what it says, when it is there, and that it fits whatever is on.
func _check_worn_panel(main: Main) -> void:
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var hud: Hud = main.hud
	var kept: Array[ItemStack] = []
	for s: ItemStack in inv.slots:
		kept.append(s.copy() if s != null else null)
	var was: int = inv.selected
	var armor_was: ItemStack = inv.armor
	var hat_was: ItemStack = inv.piece(Gear.PART_HAT)
	inv.clear()
	var own: StringName = Combat.class_weapon(p.class_id())
	var better: StringName = StringName(String(own) + "_t1")
	inv.slots[0] = ItemStack.new(&"torch", 1, 0)
	inv.slots[1] = ItemStack.new(better, 1, 0, 43)
	inv.armor = ItemStack.new(&"armor_t1", 1, 0)
	inv.select(0)
	var shared: int = Collection.defence_bonus(p.data)
	hud.hover_at(Hud.NOWHERE)
	hud.set_open(true)
	await _hud_looks(main)
	check(hud.worn.visible and hud.worn._weapon == inv.stack_at(1) and hud.worn._worn == ({&"armor": inv.armor, &"hat": null} as Dictionary[StringName, ItemStack]),
		"with a torch in hand: the weapon X takes, the armour, and a place for a hat")
	check(hud.worn._lines.size() > WornPanel.rows(p).size(), "with the usual keys what a death wears is there")
	check(WornPanel.said(p, inv.stack_at(1)).ends_with("내구 43/120"), "the weapon's line: %s" % WornPanel.said(p, inv.stack_at(1)))
	var said: Callable = func() -> String: return "\n".join((WornPanel.rows(p) + WornPanel.death_rows(p, WornPanel.weapon(p))).map(func(row: Array) -> String: return row[0]))
	var text: String = said.call()
	check(text.contains("적의 칼에 맞으면 피해 12→%d" % (9 - shared)) and not text.contains(NamesKo.WORN_HALF), "iron, a knife: %s" % text)
	inv.wear(ItemStack.new(&"hat_t1", 1, 0))
	text = said.call()
	check(text.contains("적의 칼에 맞으면 피해 12→%d" % (8 - shared)), "and its hat: %s" % text)
	check(text.replace("\n", " ").contains("쓰러지면 %s" % NamesKo.item(better)), "a death wears the weapon that fights: %s" % text)
	inv.armor = ItemStack.new(&"armor_t2_ice", 1, 0)
	inv.wear(ItemStack.new(&"hat_t2_ice", 1, 0))
	text = said.call()
	check(text.contains("칼에 맞으면 ") and not text.contains("화살에 맞으면"), "'when struck' before the first of them alone: %s" % text)
	for of: StringName in Element.ALL:
		inv.armor = ItemStack.new(Element.variant(&"armor_t2", of), 1, 0)
		check(WornPanel.rows(p).all(func(row: Array) -> bool: return UiText.width(str(row[0])) <= WornPanel.WIDTH - 2 * WornPanel.PAD - InfoCard.RIM), "%s: in the panel's width" % of)
	inv.armor = ItemStack.new(&"armor_t2_ice", 1, 0)
	check(text.contains("화살 10→5 (얼음 +%d, 절반)" % Config.ELEMENT_ICE_SHOT_DEFENCE), "silver and ice, a bolt: what ice adds, and the half: %s" % text)
	# The numbers add up with the collection lit too: 4 of iron (its hat 1), 1 of the collection, 2 of earth (the hat's) on the knife's line.
	var col_was: Collection = p.data.collection
	p.data.collection = Collection.new()
	p.data.collection.put_test(Config.COLLECTION_BENEFITS[&"all"], 0)
	inv.armor = ItemStack.new(&"armor_t1", 1, 0)
	inv.wear(ItemStack.new(&"hat_t1_earth", 1, 0))
	text = said.call()
	check(text.contains(NamesKo.worn_sum(4, 1)) and text.contains("적의 칼 12→6 (땅 +2, 절반)") and text.contains("화살 10→5"), "iron, earth, the collection: %s" % text)
	p.data.collection = col_was
	# The iron sword in the bag alone, a torch in hand: the panel shows what a death wears; the first sword in hand beside it, the death's line says which.
	inv.armor = null
	inv.put_on(Gear.PART_HAT, null)
	inv.move(1, 15)
	check(WornPanel.weapon(p) == inv.stack_at(15), "the bag's weapon, for want of another")
	text = said.call()
	check(not text.contains("지닌") and text.contains("쓰러지면"), "the one shown wears: %s" % text)
	inv.slots[0] = ItemStack.new(own, 1, 0)
	check(WornPanel.weapon(p) == inv.stack_at(0), "the first weapon in hand")
	text = said.call()
	check(text.replace("\n", " ").contains("지닌 " + NamesKo.item(better)), "another wears: %s" % text)
	inv.armor = ItemStack.new(&"armor_t1", 1, 0)
	text = said.call()
	check(text.replace("\n", " ").contains("쓰러지면 %s과 지닌 %s의" % [NamesKo.WORN_ALL, NamesKo.item(better)]), "the armour on is not told of as carried: %s" % text)
	inv.slots[0] = ItemStack.new(&"torch", 1, 0)
	inv.move(15, 1)
	inv.armor = ItemStack.new(&"armor_t2_ice", 1, 0)
	inv.armor.durability = 0
	text = said.call()
	check(text.contains("적의 칼에 맞으면 피해 " + ("12\n" if shared == 0 else "12→%d" % (12 - shared))), "broken it takes nothing off: %s" % text)
	# Its lines are the hit's own numbers.
	inv.armor = ItemStack.new(&"armor_t2_earth", 1, 0)
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.vitals.invuln_ticks = 0
	var hp: int = p.vitals.hp
	var whole: PlayerSim = p.to_sim()
	p.take_hit(Config.HERETIC_DAMAGE, true, false, Element.Hit.BLOW)
	text = said.call()
	check(text.contains("적의 칼") and text.contains(" 12→%d" % (hp - p.vitals.hp)), "as a real knife lands: %s" % text)
	p.load_sim(whole)
	inv.armor = ItemStack.new(&"armor_t2_ice", 1, 0)
	inv.wear(ItemStack.new(&"hat_t2_ice", 1, 0))
	p.vitals.hp = Config.PLAYER_HP_MAX
	var bolt: int = Config.HERETIC_KINDS[&"crossbow"]["damage"]
	p.take_hit(bolt, true, false, Element.Hit.SHOT)
	text = said.call()
	check(p.vitals.hp < Config.PLAYER_HP_MAX and text.contains("화살 %d→%d" % [bolt, Config.PLAYER_HP_MAX - p.vitals.hp]), "and a real bolt: %s" % text)
	p.load_sim(whole)
	# Not beside another window or under a skill's card.
	for panel: CanvasItem in [hud.shop, hud.chest, hud.collection] as Array[CanvasItem]:
		panel.visible = true
		hud._refresh_worn()
		check(not hud.worn.visible, "%s open: gone" % panel.name)
		panel.visible = false
	hud.hover_at(Vector2(Hud.skill_slot_origin(0, inv.hotbar_size, hud.view_size())) + Vector2(5, 5))
	hud._refresh_worn()
	check(not hud.worn.visible, "under a skill's card: gone")
	hud.hover_at(Hud.NOWHERE)
	p.vitals.life = Vitals.Life.DOWN
	hud._refresh_worn()
	check(not hud.worn.visible, "down: gone")
	p.vitals.life = Vitals.Life.ALIVE
	hud.crafting.visible = true
	hud._refresh_worn()
	check(not hud.worn.visible, "a crafting window open: gone")
	hud.crafting.visible = false
	# Key 3's choice (ui/choice_panel.gd) opens under the collection's panel, which the worn gear's gives way to; closed, it is back.
	var choice_was: bool = main.choice_on
	var door_was: int = p.skills.door
	main.choice_on = true  # --test-choice
	p.skills.door = -1
	main.toggle_collection()
	await _hud_looks(main)
	check(hud.choice.visible and hud.collection.is_open() and not hud.worn.visible, "the collection and key 3's choice open: gone")
	# review: a click on a row of it chooses (Main connects ChoicePanel.chosen to choose_skill as it opens the panel): in the altar's light
	# the skill is his, out of it the panel says why not. Either way Main answered in the panel.
	var choice_before: StringName = p.skills.choice
	var cell_before: int = main.world_collection().chosen_at(Config.CLASSES.find(p.class_id()))
	var choice_row: int = 1 if hud.choice.ids[1] != choice_before and not hud.choice.ids[1].is_empty() else 0
	var clicked: StringName = hud.choice.ids[choice_row]
	var lit: bool = main.arenas[main.current_map].in_light(p.sim_position)
	hud.choice._said_until = 0
	await _mouse_click(Vector2(ChoicePanel.row_rect(choice_row, hud.view_size()).get_center()))
	check(not clicked.is_empty() and clicked != choice_before and hud.choice._said_until > 0, "a click on the choice panel's row %d (%s) reaches Main" % [choice_row, clicked])
	check_eq(p.skills.choice == clicked, lit, "chosen in the altar's light, not out of it (lit %s, in the slot '%s')" % [lit, p.skills.choice])
	main.keep_choice(p, Skills.choice_numbered(p.class_id(), cell_before))  # as it was: the world's cell, then the slot
	p.skills.choice = choice_before
	main.toggle_collection()
	hud.set_open(true)
	await _hud_looks(main)
	check(not hud.choice.visible and hud.worn.visible, "both closed: back, and the choice is not under it")
	main.choice_on = choice_was
	p.skills.door = door_was
	hud._refresh_worn()
	var over: Vector2 = Vector2(hud.worn.rect.get_center())
	check(hud.over_bag(over), "a click on it is no use of what is in hand")
	hud.set_open(false)
	hud._refresh_worn()
	check(not hud.worn.visible and not hud.over_bag(over), "the bag closed: gone")
	# Whatever is on, it stands under all the notes (a boss's bar over them too), clear of the bag, its lines inside: with the usual keys and with
	# the widest names, which lift it the most.
	var view: Vector2i = Config.VIEW_SIZE
	var inside: int = WornPanel.WIDTH - 2 * WornPanel.PAD - InfoCard.RIM
	var ids: Array[StringName] = ItemDB.ids()
	inv.clear()
	inv.select(0)
	hud.set_open(true)
	var at: Vector2i = Hud.worn_at(Config.HOTBAR_SLOTS, view)
	p.data.collection = Collection.new()  # its line too
	p.data.collection.put_test(Config.COLLECTION_BENEFITS[&"all"], 0)
	for wide: bool in [false, true]:
		if wide:
			var rebound: GameSettings = GameSettings.new()
			for row: Array in [[&"skill_1", KEY_SHIFT], [&"skill_2", KEY_SPACE], [&"skill_3", KEY_ENTER], [&"skill_signature", KEY_SHIFT]]:
				var action: StringName = row[0]
				var code: Key = row[1]
				var key_ev: InputEventKey = InputEventKey.new()
				key_ev.physical_keycode = code
				rebound.bind(action, key_ev)
			rebound.apply()
			check(Hud.worn_at(Config.HOTBAR_SLOTS, view).y < at.y, "setup: wide key names lift it")
			at = Hud.worn_at(Config.HOTBAR_SLOTS, view)
		var tallest: int = 0
		var with_death: int = 0
		var looks: int = 0
		for a: StringName in ids:
			if not Gear.is_armor(a):
				continue
			for w: StringName in ids:
				if not Config.WEAPON_ATTACKS.has(Gear.base(w)):
					continue
				inv.wear(ItemStack.new(a, 1, 0))
				inv.slots[0] = ItemStack.new(w, 1, 0)
				hud._refresh_worn()
				tallest = maxi(tallest, hud.worn.rect.size.y)
				check(not wide or hud.worn._lines.size() == WornPanel.rows(p).size(), "what a death wears: never with wide key names")
				with_death += int(hud.worn._lines.size() > WornPanel.rows(p).size())
				looks += 1
				# The first weapon in hand, this one in the bag: "지닌", the longest.
				inv.slots[0] = ItemStack.new(own, 1, 0)
				inv.slots[15] = ItemStack.new(w, 1, 0)
				hud._refresh_worn()
				tallest = maxi(tallest, hud.worn.rect.size.y)
				for row: Array in WornPanel.death_rows(p, WornPanel.weapon(p)):
					var carried: String = row[0]
					check(UiText.width(carried) <= inside, "'%s' fits" % carried)
				inv.slots[15] = null
				inv.slots[0] = ItemStack.new(w, 1, 0)
				for row: Array in WornPanel.rows(p) + WornPanel.death_rows(p, WornPanel.weapon(p)):
					var line: String = row[0]
					check(UiText.width(line) <= inside, "'%s' fits" % line)
				for s: ItemStack in [WornPanel.weapon(p)] as Array[ItemStack]:
					check(maxi(UiText.width(NamesKo.item(s.id)), UiText.width(WornPanel.said(p, s))) <= inside - Hud.SLOT - 4, "%s's lines fit" % s.id)
		note("the worn gear's panel: %d px at the most of %d (wide key names: %s), what a death wears told in %d of %d" % [tallest, at.y - Hud.notes_end(), wide, with_death, looks])
		check(wide or with_death == looks, "what a death wears: always with the usual key names")
		check(at.y - tallest >= Hud.notes_end(), "it leaves the notes their place (wide key names: %s)" % wide)
	p.data.collection = col_was
	hud.set_open(false)
	GameSettings.new().apply()
	at = Hud.worn_at(Config.HOTBAR_SLOTS, view)
	check(UiText.width(NamesKo.worn_sum(5, 1)) <= inside, "and the defence's")
	check(at.x - WornPanel.WIDTH > Hud.slot_origin(Config.HOTBAR_SLOTS - 1, Config.HOTBAR_SLOTS, view).x + Hud.SLOT, "right of the bag")
	inv.clear()
	inv.armor = armor_was
	inv.put_on(Gear.PART_HAT, hat_was)
	inv.load_state(kept, was)


func _hover_armor(main: Main) -> void:
	main.hud.hover_at(Vector2(Hud.armor_slot_origin(main.player.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5))


## A Shift+click on armour in the open bag puts it on where it lies (Main.wear_slot), with anything in hand.
func _check_wear_click(main: Main) -> void:
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var kept: Array[ItemStack] = []
	for s: ItemStack in inv.slots:
		kept.append(s.copy() if s != null else null)
	var was: int = inv.selected
	var worn: ItemStack = inv.armor
	inv.clear()
	inv.armor = null
	inv.slots[0] = ItemStack.new(&"potion_healing", 2, ItemDB.Grade.COMMON)
	inv.slots[13] = ItemStack.new(&"armor_t1", 1, 0, 50)
	inv.slots[14] = ItemStack.new(&"armor_t2", 1, 0, 0)
	inv.select(0)
	p.local_input = true
	main.hud.set_open(true)
	var at: Callable = func(i: int) -> Vector2: return Vector2(Hud.slot_origin(i, inv.hotbar_size, main.hud.view_size())) + Vector2(9, 9)
	var first: Vector2 = at.call(13)
	var second: Vector2 = at.call(14)
	var hand: Vector2 = at.call(0)
	await _mouse_click(first, true)
	check(inv.armor != null and inv.armor.durability == 50 and inv.stack_at(13) == null, "Shift+click in the bag: on")
	check(inv.selected == 0 and inv.stack_at(0).count == 2 and p.action_anim < 0, "the potion stays in hand, undrunk")
	main.hud.hover_at(second)
	check(main.hud.card_now().says(NamesKo.hint("wear")) and main.hud.card_now().says(NamesKo.hint("swap")), "its card tells of both clicks")
	await _mouse_click(second, true)
	check(inv.armor.id == &"armor_t2" and inv.stack_at(14).id == &"armor_t1", "another, broken as it is: they change places")
	await _mouse_click(hand, true)
	check(inv.selected == 0 and inv.armor.id == &"armor_t2", "a Shift+click on anything else is a click")
	inv.armor = null
	_hover_armor(main)
	var from: String = NamesKo.WEAR_FROM_BAG + " " + NamesKo.hint("wear")
	check(main.hud.card_now().says(from) and UiText.width(from) <= InfoCard.row_width(), "the empty armour slot tells of it on one line: %s" % from)
	main.hud.hover_at(second)
	check(main.hud.card_now().says(NamesKo.hint("wear")) and main.hud.card_now().says(NamesKo.hint("swap")), "armour in the bag tells of both clicks")
	main.hud.chest.visible = true
	check(not main.hud.card_now().says(NamesKo.hint("wear")), "beside a chest it does not")
	main.hud.chest.visible = false
	inv.armor = ItemStack.new(&"armor_t2", 1, 0, 0)
	p.prayer_role = Prayer.Role.PRAYING
	main.wear_slot(14)
	check(inv.armor.id == &"armor_t2" and main.hud.refused_now() == NamesKo.refusal(Skills.WHY_PRAYING), "praying: refused, as the host does")
	p.prayer_role = Prayer.Role.NONE
	p.carrying_altar = true
	main.wear_slot(14)
	check(inv.armor.id == &"armor_t2" and main.hud.refused_now() == NamesKo.refusal(AltarMove.WHY_CARRYING), "carrying the altar: refused, and why")
	p.carrying_altar = false
	p.vitals.life = Vitals.Life.DEAD
	main.wear_slot(14)
	check(inv.armor.id == &"armor_t2", "nor dead")
	p.vitals.life = Vitals.Life.ALIVE
	# An action playing; gear off (a session's flag); a session: the hotbar's armour is asked for, the bag's not.
	var whole: PlayerSim = p.to_sim()
	p.action_anim = RigData.Anim.SWORD
	p.action_tick = 0
	check(p.to_sim().busy_next(), "setup: busy")
	main.wear_slot(14)
	check(inv.armor.id == &"armor_t2" and main.hud.refused_now() == NamesKo.refusal(SessionHost.WHY_BUSY), "busy: refused, and why")
	p.load_sim(whole)
	p.gear_on = false
	main.wear_slot(14)
	check(inv.armor.id == &"armor_t2", "no gear in this game: nothing")
	p.gear_on = true
	var role: int = main.net.role
	main.net.role = NetSession.Role.CLIENT
	main.wear_slot(14)
	check_eq([main.net.local_ops.size(), main.net.local_ops[0].op if not main.net.local_ops.is_empty() else -1,
		main.net.local_ops[0].slot if not main.net.local_ops.is_empty() else -1, inv.armor.id],
		[1, NetProtocol.Op.ARMOR, 14, &"armor_t2"], "format-29: in a session the bag's slot is asked for too (the host puts it on)")
	main.net.local_ops.clear()
	inv.move(14, 3)
	main.wear_slot(3)
	check(main.net.local_ops.size() == 1 and main.net.local_ops[0].slot == 3 and inv.armor.id == &"armor_t2", "from the hotbar it is asked for")
	main.net.local_ops.clear()
	main.unequip_armor()
	check_eq([main.net.local_ops.size(), main.net.local_ops[0].slot, main.net.local_ops[0].count], [1, NetProtocol.ARMOR_OFF, Gear.PART_TOP],
		"and taking it off names the top")
	main.net.local_ops.clear()
	main.hud.armor_clicked.emit(Gear.PART_HAT)
	check_eq([main.net.local_ops.size(), main.net.local_ops[0].slot, main.net.local_ops[0].count], [1, NetProtocol.ARMOR_OFF, Gear.PART_HAT],
		"the hat's place names the hat")
	main.net.local_ops.clear()
	main.net.role = role
	p.local_input = false
	main.hud.set_open(false)
	inv.clear()
	inv.armor = worn
	inv.load_state(kept, was)


## A left click at view px `at` through the engine's input: the mouse there, the button down for a few ticks, then up.
func _mouse_click(at: Vector2, shift: bool = false) -> void:
	var w: Vector2 = Aim.view_margin(tree.root.size) + at * float(Aim.view_scale(tree.root.size))
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = w
	m.global_position = w
	Input.parse_input_event(m)
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.shift_pressed = shift
		e.pressed = down
		e.position = w
		e.global_position = w
		Input.parse_input_event(e)
		for i: int in 4:
			await tree.physics_frame


## main.tscn offline, the dungeon: the tier-1 pickaxe mines exactly as the pickaxe (the same swings give the same world)
## and mining wears nothing.
func _check_main_mining() -> void:
	var hashes: Array[String] = []
	for item: StringName in [&"pickaxe", &"pickaxe_t1", &"pickaxe_t2"]:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		add_node(main)
		await await_frames(2)
		main.spawn("miner")
		var p: Player = main.player
		p.local_input = false
		main.travel(Config.MAP_DUNGEON)
		main.arenas[Config.MAP_DUNGEON].spawning = false
		p.inventory.add(item, 1)
		var slot: int = 0
		for i: int in p.inventory.hotbar_size:
			if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == item:
				slot = i
		p.inventory.select(slot)
		var dun: WorldData = main.worlds[Config.MAP_DUNGEON].data
		var target: Vector2i = Walls.NO_CELL
		var feet: Vector2 = p.sim_position
		for dx: int in range(1, 20):
			var c: Vector2i = Aim.feet_cell(feet) + Vector2i(-dx, 0)
			if Walls.owner_of(dun, c) != Walls.NO_CELL:
				target = c
				break
		if not check(target != Walls.NO_CELL, "a wall west of the arrival"):
			main.free()
			return
		p.teleport(Arena.spawn_feet(target + Vector2i(1, 0)))
		for t: int in 240:
			var holding: bool = Walls.owner_of(dun, target) != Walls.NO_CELL  # stop once it broke (a swing at air attacks)
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, Vector2(target * Config.TILE) + Vector2(8, 8), true, false, holding, TICK)
			main.step_combat(TICK)
		check(Walls.owner_of(dun, target) == Walls.NO_CELL, "%s broke the wall" % item)
		hashes.append(dun.content_hash())
		check_eq(p.inventory.stack_at(slot).durability, Gear.max_durability(item), "%s: mining wore nothing" % item)
		main.get_parent().remove_child(main)
		main.free()
	check_eq(hashes[0], hashes[1], "the tier-1 pickaxe mines exactly as the pickaxe (same world after 240 ticks)")
	check_eq(hashes[0], hashes[2], "and the silver one (R79)")


## A session (M7c, changed on purpose: M7a's host swung a tier-1 sword as the basic one, wore nothing and left the armour
## off): a member the host equips (SessionHost._equip) has gear on; its tier-1 sword lands 21 and wears 1 (the owner's
## inventory goes out); the worn armour takes 4 off a knife and wears 1 (the inventory goes out again).
func _check_session() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	var s: NetSession = NetSession.new()
	s.name = &"GearTestNet"
	add_node(s)
	s.world = world
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHostScript.new(s)
	s.host = host
	host.arenas[Config.MAP_SURFACE] = Arena.new()
	host.arenas[Config.MAP_SURFACE].setup(world.data, 1)
	host.arenas[Config.MAP_SURFACE].spawning = false
	var out: Vector2 = world.data.altar_center_px() + Vector2(0, Config.safe_radius_px() + 40.0)
	var m: NetMember = s.add_member(2, 7, "paladin", out, RigData.Dir.EAST)
	m.gate = InputGate.new()
	check(not m.player.gear_on, "a bare member has gear off")
	host._equip(m)
	check(m.player.gear_on, "the host's member has gear on (M7c)")
	m.player.inventory.clear()
	m.player.inventory.add(&"sword_t1", 1)
	m.inventory_dirty = false
	var h: HereticSim = host.arenas[Config.MAP_SURFACE].spawn_heretic(out + Vector2(14, 0))
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(1, Vector2i.ZERO)
	f.op = NetProtocol.Op.USE
	f.slot = 0
	f.cell = Aim.feet_cell(out) + Vector2i(1, 0)
	f.map = Config.MAP_SURFACE
	f.aim = Combat.aim_code(Vector2.RIGHT)
	for t: int in 40:
		m.player.begin_tick()
		host.run_frame(m, f)
		f = NetProtocol.InputFrame.new(t + 2, Vector2i.ZERO)
		f.map = Config.MAP_SURFACE
		if h.hp < Config.HERETIC_HP:
			break
	check_eq(Config.HERETIC_HP - h.hp, 21, "the host's tier-1 sword lands its tier-1 damage (M7c)")
	check_eq(m.player.inventory.stack_at(0).durability, 119, "and wears 1")
	check(m.inventory_dirty, "its owner gets the inventory with the durability")
	m.player.inventory.wear(ItemStack.new(&"armor_t1", 1, 0))
	m.inventory_dirty = false
	m.player.take_hit(Config.HERETIC_DAMAGE, true)
	check_eq(m.player.vitals.hp, 91, "a host player's armour takes 3 off a knife (M7c)")
	check_eq(m.player.inventory.armor.durability, 99, "and wears 1")
	check(m.inventory_dirty, "the owner gets its inventory again")
	m.player.inventory.wear(null)
	m.player.inventory.wear(ItemStack.new(&"hat_t1", 1, 0))
	m.player.vitals.invuln_ticks = 0
	m.inventory_dirty = false
	m.player.take_hit(Config.HERETIC_DAMAGE, true)
	check(m.inventory_dirty and m.player.inventory.piece(Gear.PART_HAT).durability == 99, "a hat alone: worn too, and its owner is told")


## The same armoured fight twice: the same HP, heretic HP and durabilities every 25 ticks.
func _check_determinism() -> void:
	var runs: Array[PackedStringArray] = []
	for run_i: int in 2:
		var out: PackedStringArray = []
		var d: WorldData = open_world()
		var arena: Arena = Arena.new()
		arena.setup(d, 7)
		arena.spawning = false
		var p: Player = player(d, "paladin", Arena.spawn_feet(Vector2i(10, 10)))
		p.gear_on = true
		p.inventory.add(&"sword_t1", 1)
		p.inventory.wear(ItemStack.new(&"armor_t1", 1, 0))
		arena.spawn_heretic(p.sim_position + Vector2(14, 0))
		arena.spawn_heretic(p.sim_position + Vector2(-14, 4))
		var players: Array[Player] = [p]
		for t: int in 600:
			p.begin_tick()
			p.step_frame(NetProtocol.InputFrame.new(), TICK)
			if t % 48 == 0 and p.vitals.alive():
				var dmg: int = Gear.attack_damage(p.inventory.stack_at(0), 14)
				arena.player_attack(p, &"sword_t1", Combat.aim_code(Vector2.RIGHT if t % 96 == 0 else Vector2.LEFT), players, 255, dmg)
				Gear.wear_weapon(p.inventory, 0, &"sword_t1")
			arena.step(players)
			if t % 25 == 0:
				var hs: PackedStringArray = []
				for h: HereticSim in arena.heretics:
					hs.append(str(h.hp))
				out.append("%d %d %d %s" % [p.vitals.hp, p.inventory.stack_at(0).durability, p.inventory.armor.durability, ",".join(hs)])
		runs.append(out)
	check_eq(runs[0], runs[1], "the same armoured fight twice: the same every 25 ticks")
	check(runs[0][runs[0].size() - 1] != runs[0][0], "something happened in it")
