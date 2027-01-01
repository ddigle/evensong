extends "res://tests/base_test.gd"
## Trying a weapon on the farmer's scarecrow (combat/straw.gd, docs/design/gear.md "시험 베기").

const C := preload("res://tests/test_combat.gd")
const KINDS: Array[StringName] = [&"sword_t2", &"pickaxe_t1", &"sickle_t1", &"bow_t1", &"holy_light_t1"]


func run() -> Array[String]:
	_check_places()
	_check_worth()
	_check_work()
	_check_guest()
	_check_flown_by()
	_check_skills()
	_check_skill_bounds()
	_check_pose()
	_check_guest_skills()
	_check_anew()
	await _check_game()
	return failures


func _village(kind: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.progress.tales[&"farmer"] = VillageTales.ENDS  # his new one stands: with the river village's art and without
	return d


## Each village's that has one: from some place to stand every weapon used by hand reaches it.
func _check_places() -> void:
	for kind: int in [Village.Kind.RIVER, Village.Kind.OAK, Village.Kind.NEAR] as Array[int]:
		var d: WorldData = _village(kind)
		var at: Vector2 = Straw.foot(d)
		var near: float = INF
		for y: int in range(-48, 49, 2):
			for x: int in range(-48, 49, 2):
				if Movement.can_stand(d, at + Vector2(x, y)):
					near = minf(near, Vector2(x, y).length())
		check(at != Vector2.INF and near <= Combat.attack_for(&"sickle").reach + Straw.GIRTH_PX, "village %d: the shortest weapon reaches it (%.0f px)" % [kind, near])
	check_eq(Straw.foot(_village(Village.Kind.FRONT)), Vector2.INF, "the old front village has none")
	var bare: WorldData = _village(Village.Kind.RIVER)
	bare.progress.tales.clear()
	check_eq(Straw.foot(bare) != Vector2.INF, Town3D.is_drawn(Village.Kind.RIVER), "the river village's old one: only in a build that shows it")
	var below: WorldData = C.open_world(Vector2i(40, 20))
	below.map_id = Config.MAP_DUNGEON
	check_eq([Straw.foot(below), Straw.foot(null)], [Vector2.INF, Vector2.INF], "nor has a dungeon")


func _holds(class_id: String, piece: ItemStack) -> Player:
	var p: Player = Player.new()
	p.local_input = false
	p.gear_on = true
	p.setup(C.open_world(Vector2i(40, 20)), class_id, Vector2(160, 160))
	p.inventory.slots[p.inventory.selected] = piece
	add_node(p)
	return p


## The number is the weapon's own.
func _check_worth() -> void:
	var broken: ItemStack = ItemStack.new(&"sword_t2", 1, 0)
	broken.durability = 0
	var plain: int = Combat.attack_for(&"sword").damage
	for row: Array in [[&"sword", null, plain], [&"sword_t1", null, plain * Config.GEAR_DAMAGE_PCT[&"sword_t1"] / 100], [&"sword_t2", null, plain * Config.GEAR_DAMAGE_PCT[&"sword_t2"] / 100],
			[&"sword_t2_fire", null, plain * Config.GEAR_DAMAGE_PCT[&"sword_t2"] / 100], [&"sword_t2", broken, plain], [&"torch", null, 0], [&"axe", null, 0]] as Array[Array]:
		var id: StringName = row[0]
		var piece: ItemStack = row[1]
		var p: Player = _holds("paladin", piece if piece != null else ItemStack.new(id, 1, 0))
		var own: int = row[2]
		check_eq(Straw.worth(p, id), own, "%s%s: its own damage, no element's" % [id, " broken" if piece != null else ""])
		if id == &"sword_t1":
			p.skills.zeal_ticks = 600
			p.skills.zeal_pct = 20
			check_eq(Straw.worth(p, id), Prayer.zeal_damage(own, p), "a prayer's zeal is on every foe, so here")
			check(Straw.worth(p, id) > own, "(it is more)")


## The sickle on a crop and the pickaxe at a wall do their own work.
func _check_work() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var c: Vector2i = Vector2i(11, 10)
	for row: Array in [[&"sickle_t1", WorldData.Layer.VEGETATION, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value(), "a crop"],
			[&"pickaxe_t1", WorldData.Layer.WALL, Walls.pack(Walls.KIND_ROCK, 0), "a wall"]] as Array[Array]:
		var id: StringName = row[0]
		var layer: int = row[1]
		var there: int = row[2]
		var p: Player = _holds("paladin", ItemStack.new(id, 1, 0))
		p.action_item = id
		p.action_cell = c
		p.action_aim = Combat.aim_code(Vector2.RIGHT)
		var at: Vector2 = p.sim_position + Vector2(24, 0)
		check(Straw.reaches(d, p, at), "%s reaches it" % id)
		d.set_value(layer, c, there)
		check(not Straw.reaches(d, p, at), "%s at %s: its work" % [id, row[3]])
		d.set_value(layer, c, 0)
		p.action_item = Skills.PIERCING_ARROW  # a skill's action goes under the skill's own name
		check(not Straw.reaches(d, p, at) and Straw._lets_go_at_it(d, p, at) == 0, "a skill of his is no weapon's blow")


## A guest's machine knows which of the shots is his own.
func _check_guest() -> void:
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_SURFACE, C.open_world(Vector2i(40, 20)))
	nc.local_slot = 1
	nc.bodies = {1: 11, 2: 22}
	for slot: int in [1, 2]:
		var t: NetCombat.ShotTrack = NetCombat.ShotTrack.new()
		t.id = slot
		t.owner = slot
		t.item = &"bow"
		t.tick = 100
		t.origin = Vector2(160, 100 + 20 * slot)
		t.speed = 240.0
		t.life = 60
		nc.shots[slot] = t
	nc.sample(104.0, 0.0)
	var whose: PackedStringArray = []
	for s: Arena.Shot in nc.arena.shots:
		whose.append("%d of %d" % [s.id, s.owner_id])
	check_eq(",".join(whose), "1 of 11,2 of 22", "each with its owner")
	# And told on his machine: one that flies by (the oak village), one the wheat stops (the river village), looked at every tick or every third.
	var feel: Feel = add_node(Feel.new()) as Feel
	for kind: int in [Village.Kind.OAK, Village.Kind.RIVER] as Array[int]:
		for every: int in [1, 3] as Array[int]:
			for owner: int in [1, 2] as Array[int]:
				var d: WorldData = _village(kind)
				var at: Vector2 = Straw.foot(d)
				var p: Player = Player.new()
				p.local_input = false
				p.setup(d, "archer", at + Vector2(0, -80))
				p.inventory.slots[p.inventory.selected] = ItemStack.new(&"bow_t1", 1, 0)
				add_node(p)
				nc = NetCombat.new()
				nc.reset(Config.MAP_SURFACE, d)
				nc.local_slot = 1
				nc.bodies = {1: p.get_instance_id(), 2: 22}
				var a: Combat.Attack = Combat.attack_for(&"bow_t1")
				var t: NetCombat.ShotTrack = NetCombat.ShotTrack.new()
				t.id = 3
				t.owner = owner
				t.item = &"bow_t1"
				t.tick = 100
				t.origin = Combat.body_point(at + Vector2(0, -70))
				t.dir = Vector2.DOWN
				t.speed = a.speed
				t.life = a.life_ticks()
				nc.shots[3] = t
				if kind == Village.Kind.RIVER:
					var steps: int = 1
					while steps < t.life and not Straw._walled(d, t.raw(steps), t.dir):
						steps += 1
					t.ended(100 + steps, t.raw(steps), "wall")
				var straw: Straw = Straw.new()
				feel.played.clear()
				for now: int in range(100, 160, every):
					nc.sample(now, 0.0)
					feel._frame = -1
					straw.look(nc.arena, p)
				check_eq(feel.played.get(&"straw", 0), 1 if owner == 1 else 0, "village %d, a look every %d ticks, the arrow of %d" % [kind, every, owner])
				p.get_parent().remove_child(p)
				p.free()
	feel.get_parent().remove_child(feel)
	feel.free()


## Where nothing shuts its place (the oak village) a shot flies by it: told as it does, once, his own and basic ones alone.
func _check_flown_by() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	var d: WorldData = _village(Village.Kind.OAK)
	var at: Vector2 = Straw.foot(d)
	var p: Player = Player.new()
	p.local_input = false
	p.setup(d, "archer", at + Vector2(0, 60))
	p.inventory.slots[p.inventory.selected] = ItemStack.new(&"bow_t1", 1, 0)
	add_node(p)
	var a: Arena = Arena.new()
	a.setup(d, 5)
	var straw: Straw = Straw.new()
	for row: Array in [[&"bow_t1", p.get_instance_id(), 1, "his arrow"], [&"bow_t1", 77, 0, "another's"], [Skills.PIERCING_ARROW, p.get_instance_id(), 1, "a skill's"]] as Array[Array]:
		feel.played.clear()
		for i: int in 20:
			var s: Arena.Shot = Arena.Shot.new()  # a new object every frame, as a guest has them
			s.id = 5
			s.item = row[0]
			s.owner_id = row[1]
			s.dir = Vector2.UP
			s.origin = at + Vector2(0, 50)
			s.pos = s.origin + s.dir * 5.0 * i
			a.shots.assign([s])
			feel._frame = -1
			straw.look(a, p)
		a.shots.clear()
		straw.look(a, p)
		check_eq(feel.played.get(&"straw", 0), row[2], "%s, over it and away" % row[3])
	# In the river village's wheat it ends right before it: told when it is gone; one let go there was told as it was let go (_lets_go_at_it).
	var river: WorldData = _village(Village.Kind.RIVER)
	var shut: Arena = Arena.new()
	shut.setup(river, 5)
	at = Straw.foot(river)
	for from: int in [70, 30] as Array[int]:
		feel.played.clear()
		for i: int in 2:
			var s: Arena.Shot = Arena.Shot.new()
			s.id = 6
			s.item = &"bow_t1"
			s.owner_id = p.get_instance_id()
			s.dir = Vector2.DOWN
			s.origin = Combat.body_point(at + Vector2(0, -from))
			s.pos = Combat.body_point(at + Vector2(0, -30))
			shut.shots.assign([s])
			feel._frame = -1
			straw.look(shut, p)
		check_eq(feel.played.get(&"straw", 0), 0, "let go %d px north, still flying: nothing yet" % from)
		shut.shots.clear()
		straw.look(shut, p)
		check_eq(feel.played.get(&"straw", 0), 1 if from == 70 else 0, "let go %d px north of it and gone" % from)
	for n: Node in [p, feel]:
		n.get_parent().remove_child(n)
		n.free()


const HANDS: Dictionary[String, StringName] = {"paladin": &"sword_t1", "archer": &"bow_t1", "cleric": &"holy_light_t1", "miner": &"pickaxe_t1", "herbalist": &"sickle_t1"}
const SKILLS: Dictionary[String, Array] = {
	"paladin": [Skills.CRUSHING_BLOW, Skills.JUDGEMENT, Skills.BULWARK], "archer": [Skills.PIERCING_ARROW, Skills.FAN_SHOT, Skills.ARROW_RAIN, Skills.SPIRIT_HERD],
	"cleric": [Skills.HOLY_BURST, Skills.EVENING_BELL, Skills.ROSE_WINDOW], "miner": [Skills.GROUND_SLAM, Skills.HEAVY_STRIKE, Skills.ROCKFALL, Skills.UPHEAVAL, Skills.BRIGHT_VEIN],
	"herbalist": [Skills.SWEEP, Skills.NIGHT_FOREST],
}


## Every skill that strikes shows what it does to a foe who stands in the scarecrow's place: as much, and as often.
func _check_skills() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	var d: WorldData = _village(Village.Kind.OAK)
	for class_id: String in SKILLS:
		for id: StringName in SKILLS[class_id]:
			var lost: int = _strikes(d, class_id, id, true)
			feel.played.clear()
			var shown: int = _strikes(d, class_id, id, false)
			check(lost > 0 and shown == lost, "%s %s: %d on a foe, %d on the scarecrow" % [class_id, id, lost, shown])
	for row: Array in [["paladin", Skills.TAUNT], ["herbalist", Skills.MOON_CAPS], ["archer", Skills.STAR_RAIN]] as Array[Array]:
		var class_id: String = row[0]
		var id: StringName = row[1]
		check_eq(_strikes(d, class_id, id, false), 0, "%s: it strikes nobody, or not at once" % id)
	feel.get_parent().remove_child(feel)
	feel.free()


## `class_id` uses skill `id` on what stands at the scarecrow's foot from 20 px off: what a foe there loses (`foe`), or the numbers over the scarecrow.
## `aside`: its point so far from there (px).
func _strikes(d: WorldData, class_id: String, id: StringName, foe: bool, off: float = 20.0, aside: float = 0.0) -> int:
	var at: Vector2 = Straw.foot(d)
	var a: Arena = Arena.new()
	a.setup(d, 5)
	a.spawning = false
	var p: Player = Player.new()
	p.local_input = false
	p.gear_on = true
	p.skills_on = true
	p.setup(d, class_id, at + Vector2(0, off))
	p.inventory.slots[p.inventory.selected] = ItemStack.new(HANDS[class_id], 1, 0)
	add_node(p)
	p.skills.resource = Skills.resource_cap(class_id)
	p.skills.zeal_ticks = 6000
	p.skills.zeal_pct = 20
	p.action_item = id
	p.action_slot = p.inventory.selected
	p.action_anim = Skills.num_i(id, "anim")
	p.action_aim = Combat.aim_code(Vector2.UP)
	p.action_target = at + Vector2(aside, 0)
	p.action_tick = 0
	var full: int = 100000
	var h: HereticSim = null
	if foe:
		h = a.spawn_heretic(at)
		h.hp = full
		h.stun_ticks = 6000
	var straw: Straw = Straw.new()
	straw.look(a, p)
	p.action_tick = Player.impact_tick_of(id, p.action_anim)
	Skills.land(p, id, a, [p] as Array[Player])
	for i: int in 260:
		Feel._live._frame = -1
		straw.look(a, p)
		a.step([p] as Array[Player])
		p.action_tick += 1
	var sum: int = full - h.hp if foe else 0
	for n: Node in Feel._live.get_children():
		if n is Feel.Number and not foe:
			sum += (n as Feel.Number).text.to_int()
		n.free()
	check(straw.shown == 0, "%s: the farmer is told nothing of it" % id)
	p.get_parent().remove_child(p)
	p.free()
	return sum


## His pose holds on it for as long as on a foe: for a blade, longer for a skill of the hand, and not for what he shoots or calls down.
func _check_pose() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	for row: Array in [["paladin", &"sword_t1", HereticSim.Struck.BY_HAND], ["miner", &"pickaxe_t1", HereticSim.Struck.BY_HAND], ["herbalist", &"sickle_t1", HereticSim.Struck.BY_HAND],
			["archer", &"bow_t1", HereticSim.Struck.AFAR], ["cleric", &"holy_light_t1", HereticSim.Struck.AFAR], ["paladin", Skills.CRUSHING_BLOW, HereticSim.Struck.HAND_SKILL],
			["miner", Skills.HEAVY_STRIKE, HereticSim.Struck.HAND_SKILL], ["miner", Skills.GROUND_SLAM, HereticSim.Struck.HAND_SKILL], ["herbalist", Skills.SWEEP, HereticSim.Struck.HAND_SKILL],
			["miner", Skills.ROCKFALL, HereticSim.Struck.AFAR], ["cleric", Skills.HOLY_BURST, HereticSim.Struck.AFAR], ["archer", Skills.FAN_SHOT, HereticSim.Struck.AFAR]] as Array[Array]:
		var class_id: String = row[0]
		var id: StringName = row[1]
		var how: HereticSim.Struck = row[2]
		var p: Player = _holds(class_id, null)
		check_eq(Straw.struck(p, id), how, "%s: how he strikes" % id)
		p.action_item = id
		p.action_anim = RigData.Anim.SWORD
		p.action_tick = 12
		Feel.straw_hit(p, p.sim_position, 10, &"", id, Straw.struck(p, id))
		check_eq(p._hold, Config.BLOW_WEIGHTS[how][3], "%s: ticks his pose holds" % id)
		p.get_parent().remove_child(p)
		p.free()
	feel.get_parent().remove_child(feel)
	feel.free()


## As far as it comes and no farther, once a blow, and only his own.
func _check_skill_bounds() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	var d: WorldData = _village(Village.Kind.OAK)
	var slam: float = Skills.num_f(Skills.GROUND_SLAM, "radius_px")
	check(_strikes(d, "miner", Skills.GROUND_SLAM, false, slam - 1.0) > 0 and _strikes(d, "miner", Skills.GROUND_SLAM, false, slam + 1.0) == 0, "the slam's circle")
	var burst: float = Skills.num_f(Skills.HOLY_BURST, "radius_px")
	check(_strikes(d, "cleric", Skills.HOLY_BURST, false, 20.0, burst - 1.0) > 0 and _strikes(d, "cleric", Skills.HOLY_BURST, false, 20.0, burst + 1.0) == 0, "the holy burst's")
	var crush: float = Skills.num_f(Skills.CRUSHING_BLOW, "reach_px") + Straw.GIRTH_PX
	check(_strikes(d, "paladin", Skills.CRUSHING_BLOW, false, crush - 1.0) > 0 and _strikes(d, "paladin", Skills.CRUSHING_BLOW, false, crush + 1.0) == 0, "the blow's arc")
	var p: Player = _holds("paladin", ItemStack.new(&"sword_t1", 1, 0))
	var a: Arena = Arena.new()
	a.setup(d, 5)
	var straw: Straw = Straw.new()
	for row: Array in [[p.get_instance_id(), false, false, 1, "his"], [77, false, false, 0, "another's"], [p.get_instance_id(), true, false, 0, "the third hit's light"],
			[p.get_instance_id(), false, true, 0, "what it threw against a wall"]] as Array[Array]:
		var whose: int = row[0]
		feel.played.clear()
		var b: Arena.Burst = a.add_burst(Arena.BurstKind.SLAM, Straw.foot(d), 40.0, 0, whose)
		b.blow = row[1]
		b.walled = row[2]
		for i: int in 5:
			feel._frame = -1
			straw.look(a, p)
		check_eq(feel.played.get(&"straw", 0), row[3], "%s: %d" % [row[4], row[3]])
		a.bursts.clear()
	p.get_parent().remove_child(p)
	p.free()
	feel.get_parent().remove_child(feel)
	feel.free()


## On a guest's machine: the blows he is told of (new objects every frame), his own alone, each once.
func _check_guest_skills() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	var d: WorldData = _village(Village.Kind.OAK)
	var at: Vector2 = Straw.foot(d)
	for every: int in [1, 3] as Array[int]:
		for owner: int in [1, 2] as Array[int]:
			var p: Player = _holds("cleric", ItemStack.new(&"holy_light_t1", 1, 0))
			var nc: NetCombat = NetCombat.new()
			nc.reset(Config.MAP_SURFACE, d)
			nc.local_slot = 1
			nc.bodies = {1: p.get_instance_id(), 2: 22}
			var b: NetCombat.BurstTrack = NetCombat.BurstTrack.new()
			b.id = 4
			b.kind = Arena.BurstKind.HOLY
			b.owner = owner
			b.pos = at
			b.radius = 24.0
			b.tick = 100
			nc.bursts[4] = b
			var bell: NetCombat.CastTrack = NetCombat.CastTrack.new()
			bell.owner = owner
			bell.tick = 100
			bell.cast = ChoiceCasts.Cast.new()
			bell.cast.id = 5
			bell.cast.skill = Skills.EVENING_BELL
			ChoiceCasts._measure(bell.cast)
			for i: int in 3:
				bell.cast.spots.append(at)
			nc.casts_on[5] = bell
			var straw: Straw = Straw.new()
			feel.played.clear()
			for now: int in range(100, 320, every):
				nc.sample(now, 0.0)
				feel._frame = -1
				straw.look(nc.arena, p)
			check_eq(feel.played.get(&"straw", 0), 4 if owner == 1 else 0, "a look every %d ticks: the burst and three tolls of %d" % [every, owner])
			p.get_parent().remove_child(p)
			p.free()
	feel.get_parent().remove_child(feel)
	feel.free()


## A view set up anew remembers none of the shots of the arena before: its shots count from the start again.
func _check_anew() -> void:
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var view: CombatView = CombatView.new()
	root.add_child(view)
	var a: Arena = Arena.new()
	a.setup(C.open_world(Vector2i(40, 20)), 5)
	view.setup(a, root)
	var was: Straw = view.straw
	view.setup(a, root)
	check(view.straw != was, "a new one with the view")
	view.clear()
	root.get_parent().remove_child(root)
	root.free()


## The game itself, in a new map's village: he stands north of the wheat and uses what he holds.
func _check_game() -> void:
	var was: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--look=old", "--test-no-spawns", "--test-no-creatures"]))  # he aims due south
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-no-spawns", "--test-no-creatures", "--time=9000"])))
	await await_frames(3)
	var p: Player = main.player
	main.world.data.progress.tales[&"farmer"] = VillageTales.ENDS
	var at: Vector2 = Straw.foot(main.world.data)
	var north: Vector2 = at + Vector2(0, -30)
	if check(at != Vector2.INF and Movement.can_stand(main.world.data, north), "he can stand north of it"):
		await _check_uses(main, at, north)
	main.get_parent().remove_child(main)
	main.free()
	Village.new_kind = was


func _check_uses(main: Main, at: Vector2, north: Vector2) -> void:
	var p: Player = main.player
	for id: StringName in KINDS:
		await _use(main, id, north, Vector2(0, 24))
		check_eq(_numbers(), [str(Straw.worth(p, id))], "%s: one number, its own damage" % id)
		check_eq([Feel._live.played.get(&"straw", 0), Feel._live.played.get(&"foe_hit", 0)], [1, 0], "%s: told once, and no foe was struck" % id)
		check_eq(p._hold_from, p.landing_tick() if Combat.attack_for(id).kind == Combat.Kind.MELEE else -1, "%s: his pose holds as it comes down, what is shot holds nothing" % id)
	await _use(main, &"sword_t2", north, Vector2(0, -24))
	check_eq(_numbers(), [], "his back to it: nothing")
	await _use(main, &"sword_t2", north + Vector2(0, -16), Vector2(0, 24))
	check_eq(_numbers(), [], "a tile farther off: nothing")
	for id: StringName in [&"bow_t1", &"holy_light_t1"] as Array[StringName]:
		for tiles: int in [1, 2] as Array[int]:  # three off there is a fence
			await _use(main, id, north + Vector2(0, -Config.TILE * tiles), Vector2(0, 60))
			check_eq(_numbers(), [str(Straw.worth(p, id))], "%s from %d tiles farther: the wheat stops it right before the scarecrow: told once" % [id, tiles])
	await _check_arrows(main, north)
	var south: Vector2 = at
	while not Movement.can_stand(main.world.data, south):
		south.y += 4.0
	await _use(main, &"bow_t1", south + Vector2(0, 8), Vector2(0, -24))
	check_eq(_numbers(), [], "an arrow from the south ends in the wheat, far from it")
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	var foe: HereticSim = HereticSim.new()
	foe.id = 901
	for id: StringName in [&"sword_t2", &"bow_t1"] as Array[StringName]:
		for tiles: int in [Straw.FOES_TILES - 1, Straw.FOES_TILES + 3] as Array[int]:
			await _use(main, id, north, Vector2(0, 24), func() -> void:  # held there: it would come, or go from the light
				foe.hp = 1000
				foe.pos = north + Vector2(-Config.TILE * tiles, 0)
				if not a.heretics.has(foe):
					a.heretics.append(foe))
			check_eq(_numbers().size(), 0 if tiles < Straw.FOES_TILES else 1, "%s: a living foe %d tiles off" % [id, tiles])
	a.heretics.erase(foe)


## An archer's skills at the wheat's edge, where the shot is over in the step it begins in, and from farther off: every arrow of theirs that comes there.
func _check_arrows(main: Main, north: Vector2) -> void:
	var p: Player = main.player
	var was: String = p.class_id()
	p.character.class_id = "archer"
	p.skills_on = true
	for tiles: int in 2:
		for id: StringName in [Skills.PIERCING_ARROW, Skills.FAN_SHOT] as Array[StringName]:
			p.skills.cooldowns.fill(0)
			await _use(main, &"bow_t1", north + Vector2(0, -Config.TILE * tiles), Vector2(0, 40), func() -> void: pass, &"skill_1" if id == Skills.PIERCING_ARROW else &"skill_2")
			var one: int = Straw.skill_worth(p, id)
			var sum: int = 0
			for n: String in _numbers():
				sum += n.to_int()
			check(one > 0 and sum >= one and sum % one == 0 and (id == Skills.FAN_SHOT or sum == one), "%s, %d tiles off the wheat: %d of %d" % [id, tiles, sum, one])
	# What is aimed into the wheat falls at its edge, and what runs there ends there: it counts, with its own circle or without.
	for row: Array in [["cleric", Skills.HOLY_BURST, &"skill_2"], ["miner", Skills.UPHEAVAL, &"skill_3"], ["archer", Skills.SPIRIT_HERD, &"skill_3"]] as Array[Array]:
		var id: StringName = row[1]
		var key: StringName = row[2]
		p.character.class_id = row[0]
		p.skills.choice = id if key == &"skill_3" else &""
		p.skills.cooldowns.fill(0)
		await _use(main, HANDS[p.class_id()], north, Vector2(0, 40), func() -> void: pass, key)
		check_eq(_numbers(), [str(Straw.skill_worth(p, id))], "%s at the wheat: told once" % id)
	p.skills.choice = &""
	p.character.class_id = was


## He uses `id` once from `feet` toward `way`, and what he let go is gone after it.
func _use(main: Main, id: StringName, feet: Vector2, way: Vector2, each: Callable = func() -> void: pass, key: StringName = &"use_item") -> void:
	var p: Player = main.player
	p.inventory.slots[p.inventory.selected] = ItemStack.new(id, 1, 0)
	p.inventory.changed.emit()
	p.teleport(feet)
	p.test_aim = way
	main.camera.follow()
	for i: int in 40:
		await tree.physics_frame
	for n: Node in Feel._live.get_children():
		n.free()
	Feel._live.played.clear()
	Input.action_press(key)
	for i: int in 4:
		each.call()
		await tree.physics_frame
	Input.action_release(key)
	for i: int in 70:  # the bow lets go late
		each.call()
		await tree.physics_frame
		if not _numbers().is_empty():
			for k: int in 8:  # told once, however long the landing is a fresh one
				await tree.physics_frame
			break


func _numbers() -> Array:
	return Feel._live.get_children().filter(func(n: Node) -> bool: return n is Feel.Number).map(func(n: Node) -> String: return (n as Feel.Number).text)
