extends "res://tests/base_test.gd"
## A blow by hand that meets nobody, its blade at a wall or a tree (combat/blade_wall.gd, docs/design/combat.md "벽에 닿은 칼").

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const HERE: Vector2i = Vector2i(12, 10)
const WAYS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
const FIELD: Vector2i = Vector2i(60, 74)

var _heard: Sfx


func run() -> Array[String]:
	_heard = add_node(Sfx.new()) as Sfx
	_heard.open = true
	_heard.clock_ms = 0
	_check_touches()
	_check_wood()
	_check_spoken_for()
	_check_looks()
	_check_others()
	_heard.get_parent().remove_child(_heard)
	_heard.free()
	await _check_game()
	return failures


func _heard_now() -> Array[int]:
	var out: Array[int] = [_heard.played.get(&"blade_stone", 0), _heard.played.get(&"shot_wall", 0)]
	_heard.played.clear()
	_heard.clock_ms += 5000  # each swing by itself
	return out


## Where the blade meets it: on that side, inside its tile, no farther than the drawn blade comes.
func _check_touches() -> void:
	for id: StringName in [&"sword", &"pickaxe", &"sickle"] as Array[StringName]:
		check(BladeWall.TIP_PX < Combat.attack_for(id).reach, "%s: no farther than it reaches" % id)
	for way: Vector2i in WAYS:
		var d: WorldData = C.open_world(Vector2i(30, 20))
		var from: Vector2 = Combat.body_point(C.feet(HERE))
		check_eq(BladeWall.touches(d, from, way), Vector2.INF, "%s: open ground, nothing" % way)
		C.wall(d, HERE + way * (2 if way == Vector2i.UP else 1))  # one to the north has its face on the tile before it
		var at: Vector2 = BladeWall.touches(d, from, way)
		check(at != Vector2.INF and Aim.cell_of(at) == HERE + way and Aim.cell_of(at - Vector2(way) * 1.5) == HERE, "%s: the wall's edge (%s)" % [way, at])
		check_eq(BladeWall.touches(d, from, -way), Vector2.INF, "%s: his back to it" % way)
		check_eq(BladeWall.touches(d, from - Vector2(way) * Config.TILE, way), Vector2.INF, "%s: a tile farther off" % way)
	var d: WorldData = C.open_world(Vector2i(30, 20))
	var from: Vector2 = Combat.body_point(C.feet(HERE))
	d.set_value(WorldData.Layer.PLACEABLE, HERE + Vector2i.RIGHT, WorldData.PLACEABLE_TREE)
	check_eq(BladeWall.touches(d, from - Vector2(8, 0), Vector2.RIGHT), Vector2.INF, "a trunk is thinner than its tile: not yet")
	var at: Vector2 = BladeWall.touches(d, from + Vector2(3, 0), Vector2.RIGHT)
	check(at != Vector2.INF and Aim.cell_of(at) == HERE + Vector2i.RIGHT, "the trunk (%s)" % at)
	d.set_value(WorldData.Layer.PLACEABLE, HERE + Vector2i.RIGHT, WorldData.PLACEABLE_WORKBENCH)
	C.wall(d, HERE + Vector2i.RIGHT * 2)
	check_eq(BladeWall.touches(d, from + Vector2(5, 0), Vector2.RIGHT), Vector2.INF, "a workbench, nor the wall behind it")
	check_eq(BladeWall.touches(d, Vector2(8, 8), Vector2.LEFT), Vector2.INF, "the map's edge")


func _check_wood() -> void:
	var d: WorldData = C.open_world(Vector2i(30, 20))
	d.set_value(WorldData.Layer.PLACEABLE, HERE, WorldData.PLACEABLE_TREE)
	d.set_value(WorldData.Layer.WALL, HERE + Vector2i(3, 0), Walls.pack(Walls.KIND_DOOR, 0))
	d.set_value(WorldData.Layer.WALL, HERE + Vector2i(6, 0), Walls.pack(Walls.KIND_STONE, 0))
	d.set_value(WorldData.Layer.WALL, HERE + Vector2i(9, 0), Walls.pack(Walls.KIND_ROCK, 0))
	check_eq([0, 3, 6, 9].map(func(x: int) -> bool: return BladeWall.is_wood(d, HERE + Vector2i(x, 0))), [true, true, false, false], "a tree, a door, a built wall, a rock")


func _hand(d: WorldData, item: StringName, class_id: String = "paladin") -> Player:
	var p: Player = Player.new()
	p.local_input = false
	p.setup(d, class_id, C.feet(HERE))
	add_node(p)
	_swings(p, item)
	return p


## The first tick of a blow with `item` to the right.
func _swings(p: Player, item: StringName) -> void:
	p.action_item = item
	p.action_anim = RigData.Anim.SWORD
	p.action_tick = 0
	p.action_aim = Combat.aim_code(Vector2.RIGHT)
	p.action_cell = HERE + Vector2i.RIGHT


func _check_spoken_for() -> void:
	var d: WorldData = C.open_world(Vector2i(30, 20))
	C.wall(d, HERE + Vector2i.RIGHT)
	var a: Arena = K.kind_arena(d)
	var p: Player = _hand(d, &"sword")
	check(not BladeWall.spoken_for(a, p), "a sword at a wall")
	for id: StringName in [&"bow", &"holy_light", Skills.CRUSHING_BLOW, Forest.AXE, &"torch", &""] as Array[StringName]:
		p.action_item = id
		check(BladeWall.spoken_for(a, p), "%s: no blow by hand" % id)
	p.action_item = &"pickaxe"
	check(BladeWall.spoken_for(a, p), "a pickaxe at a wall mines")
	p.action_cell = HERE + Vector2i.DOWN
	check(not BladeWall.spoken_for(a, p), "a pickaxe that is aimed at open ground")
	p.action_item = &"sickle"
	d.set_value(WorldData.Layer.VEGETATION, HERE + Vector2i.DOWN, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value())
	check(BladeWall.spoken_for(a, p), "a sickle at a crop")
	_swings(p, &"sword")
	var reach: float = Combat.attack_for(&"sword").reach
	for row: Array in [[Vector2(reach, 0), true, "in reach"], [Vector2(reach + BladeWall.SPARE_PX - 1.0, 0), true, "a little farther (a guest sees him late)"],
			[Vector2(reach + BladeWall.SPARE_PX + 2.0, 0), false, "farther than that"], [Vector2(-20, 0), false, "behind him"]] as Array[Array]:
		var off: Vector2 = row[0]
		var foe: HereticSim = a.spawn_heretic(p.sim_position + off)
		check_eq(BladeWall.spoken_for(a, p), row[1], "a foe %s" % row[2])
		foe.hp = 0
		foe.state = HereticSim.State.DEAD
		check(not BladeWall.spoken_for(a, p), "one that lies dead there")
		a.heretics.clear()
	p.get_parent().remove_child(p)
	p.free()


## Look after look: once a swing, and by what was there before the blow as well as after it.
func _check_looks() -> void:
	var d: WorldData = C.open_world(Vector2i(30, 20))
	C.wall(d, HERE + Vector2i.RIGHT)
	var a: Arena = K.kind_arena(d)
	var p: Player = _hand(d, &"sword")
	var b: BladeWall = BladeWall.new()
	_heard_now()
	_swing(a, p, b)
	check_eq([b.shown, _heard_now()], [1, [1, 0]], "at the wall: once, stone")
	check(Aim.cell_of(b.at) == HERE + Vector2i.RIGHT, "there (%s)" % b.at)
	_swing(a, p, b)
	check_eq([b.shown, _heard_now()], [2, [1, 0]], "the next swing: again")
	d.set_value(WorldData.Layer.WALL, HERE + Vector2i.RIGHT, Walls.pack(Walls.KIND_DOOR, 0))
	_swing(a, p, b)
	check_eq([b.shown, _heard_now()], [3, [0, 1]], "a door: wood")
	C.wall(d, HERE + Vector2i.RIGHT)
	b.shown = 2
	var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(18, 0))
	_swing(a, p, b, func() -> void: foe.state = HereticSim.State.DEAD)
	check_eq(b.shown, 2, "the blow that killed him: nothing")
	a.heretics.clear()
	foe = a.spawn_heretic(p.sim_position + Vector2(18, 0))
	_swing(a, p, b, func() -> void: foe.pos.x += 60.0)
	check_eq(b.shown, 2, "one it threw far off: nothing")
	a.heretics.clear()
	p.action_cell = HERE + Vector2i.RIGHT
	C.wall(d, HERE + Vector2i.RIGHT * 2)
	p.sim_position.x += 5.0
	_swing(a, p, b, func() -> void: d.set_value(WorldData.Layer.WALL, HERE + Vector2i.RIGHT, 0), &"pickaxe")
	check_eq(b.shown, 2, "the wall it mined away, and one behind it: nothing")
	var other: WorldData = C.open_world(Vector2i(30, 20))
	other.map_id = Config.MAP_SURFACE
	C.wall(other, HERE + Vector2i.RIGHT)
	_swing(K.kind_arena(other), p, b)
	check_eq([b.shown, _heard_now()], [2, [0, 0]], "a map he is not on: nothing")
	p.get_parent().remove_child(p)
	p.free()


## The others of a session: as a host sees them, and as a guest does, who is told less.
func _check_others() -> void:
	var d: WorldData = C.open_world(Vector2i(30, 20))
	C.wall(d, HERE + Vector2i.RIGHT)
	var a: Arena = K.kind_arena(d)
	var me: Player = _hand(d, &"sword")
	me.action_anim = -1
	me.sim_position = C.feet(Vector2i(5, 5))
	for told: bool in [false, true] as Array[bool]:
		var p: Player = _hand(d, &"sword")
		p.held_from_state = told
		p.facing = RigData.Dir.EAST
		p.shown.aims(Vector2.RIGHT, p.facing)
		if told:
			p.action_item = &""
			p.action_aim = Combat.aim_code(Vector2.LEFT)  # nobody tells
		var b: BladeWall = BladeWall.new()
		var who: String = "a guest sees another" if told else "a host sees another"
		_heard_now()
		_other(a, me, p, b)
		check_eq([b.shown, b.others, _heard_now()], [0, 1, [1, 0]], "%s at the wall" % who)
		check(Aim.cell_of(b.at) == HERE + Vector2i.RIGHT, "%s: there (%s)" % [who, b.at])
		check(_heard._voices.any(func(v: Sfx.Voice) -> bool: return v.ev == &"blade_stone" and is_equal_approx(v.world.volume_db,
			SfxTable.gain_db(v.ev, SfxTable.files(v.ev)[0]) + Sfx.MIDDLE_DB + BladeWall.OTHERS_DB) or v.ev == &"blade_stone" and is_equal_approx(v.world.volume_db,
			SfxTable.gain_db(v.ev, SfxTable.files(v.ev)[1]) + Sfx.MIDDLE_DB + BladeWall.OTHERS_DB)), "%s: half as loud" % who)
		p.visible = false
		_other(a, me, p, b)
		check_eq(b.others, 1, "%s who is not to be seen: nothing" % who)
		p.visible = true
		_other(a, me, p, b, &"pickaxe", RigData.Anim.PICKAXE)
		check_eq(b.others, 1, "%s mine: nothing" % who)
		_other(a, me, p, b, &"sword", RigData.Anim.MAGIC)
		check_eq(b.others, 1 if told else 2, "%s, a sword in his hand, drink" % who)  # a host has the drink's own name
		b.others = 1
		var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(12, 14))
		_other(a, me, p, b)
		check_eq(b.others, 1, "%s at a foe by the wall: nothing" % who)
		a.heretics.clear()
		if told:
			var burst: Arena.Burst = Arena.Burst.new()
			burst.owner_id = p.get_instance_id()
			burst.kind = Arena.BurstKind.CRUSH
			a.bursts.append(burst)
			_other(a, me, p, b)
			check_eq(b.others, 1, "%s crush: the skill answers for itself" % who)
			a.bursts.clear()
			p.shown.told(RigData.Dir.SOUTH, 0)
			_other(a, me, p, b)
			check_eq(b.others, 1, "%s strike along the wall: nothing" % who)
			p.shown.told(RigData.Dir.EAST, 0)
		_other(a, me, p, b, &"bow", RigData.Anim.BOW)
		check_eq(b.others, 1, "%s shoot: nothing" % who)
		p.get_parent().remove_child(p)
		p.free()
		b.look(a, me)
		check_eq(b._seen.size(), 1, "%s go: forgotten" % who)
	me.get_parent().remove_child(me)
	me.free()


## One blow of `p`'s, with a look of `me`'s every tick.
func _other(a: Arena, me: Player, p: Player, b: BladeWall, item: StringName = &"sword", anim: int = RigData.Anim.SWORD) -> void:
	if p.held_from_state:
		p._shown_item = item
	else:
		p.action_item = item
	p.action_anim = anim
	for t: int in 40:
		p.action_tick = t
		b.look(a, me, [me, p])
	p.action_anim = -1
	for t: int in 10:
		b.look(a, me, [me, p])


## One blow with a look every tick; `lands`: what it does, done before the look that sees it land.
func _swing(a: Arena, p: Player, b: BladeWall, lands: Callable = Callable(), item: StringName = &"sword") -> void:
	_swings(p, item)
	var land: int = Player.impact_tick_of(item, p.action_anim)
	for t: int in 40:
		p.action_tick = t
		if t == land and lands.is_valid():
			lands.call()
		b.look(a, p)
	p.action_anim = -1
	for t: int in 10:
		b.look(a, p)


## The game itself: his own weapon at a wall, at a tree, in the open, and the miner's work.
func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-no-spawns", "--test-no-creatures", "--time=9000"])))
	await await_frames(3)
	var p: Player = main.player
	var d: WorldData = main.world.data
	var here: Vector2i = _open(d, Aim.feet_cell(p.sim_position))
	if check(here != Walls.NO_CELL, "open ground near him"):
		var b: BladeWall = main.combat_views[Config.MAP_SURFACE].blade
		for id: StringName in [&"sword_t1", &"sickle_t1"] as Array[StringName]:
			check_eq(await _use(main, id, here), 0, "%s, open ground: nothing" % id)
			d.set_value(WorldData.Layer.WALL, here + Vector2i.RIGHT, Walls.pack(Walls.KIND_STONE, 0))
			check_eq(await _use(main, id, here), 1, "%s at a wall: once" % id)
			check(Aim.cell_of(b.at) == here + Vector2i.RIGHT, "%s: there" % id)
			d.set_value(WorldData.Layer.WALL, here + Vector2i.RIGHT, 0)
		var a: Arena = main.arenas[Config.MAP_SURFACE]
		for i: int in 3:
			d.set_value(WorldData.Layer.WALL, here + Vector2i(1 + i, 0), Walls.pack(Walls.KIND_ROCK, 1))
		check_eq(await _use(main, &"pickaxe_t1", here), 0, "the pickaxe digs: nothing")
		for i: int in 3:
			d.set_value(WorldData.Layer.WALL, here + Vector2i(1 + i, 0), 0)
		d.set_value(WorldData.Layer.WALL, here + Vector2i.RIGHT, Walls.pack(Walls.KIND_STONE, 0))
		var foe: HereticSim = a.spawn_heretic(C.feet(here) + Vector2(4, 16))
		foe.hp = 1
		foe.stun_ticks = 600
		check_eq(await _use(main, &"sword_t1", here, Vector2(20, 16)), 0, "a blow that kills a foe by the wall: nothing")
		check(not foe.alive(), "it killed him")
	main.get_parent().remove_child(main)
	main.free()


## A tile near `c` with nothing round it.
func _open(d: WorldData, c: Vector2i) -> Vector2i:
	for r: int in range(3, 40):
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var free: bool = true
				for dy: int in range(-2, 3):
					for dx: int in range(-3, 5):
						free = free and d.in_bounds(c + Vector2i(x + dx, y + dy)) and not Movement.is_blocked(d, c + Vector2i(x + dx, y + dy)) \
							and d.get_value(WorldData.Layer.VEGETATION, c + Vector2i(x + dx, y + dy)) == 0
				if free:
					return c + Vector2i(x, y)
	return Walls.NO_CELL


## He uses `id` once from the middle of tile `c`: how many the view has shown by it.
func _use(main: Main, id: StringName, c: Vector2i, way: Vector2 = Vector2(24, 0)) -> int:
	var p: Player = main.player
	var b: BladeWall = main.combat_views[Config.MAP_SURFACE].blade
	p.inventory.slots[p.inventory.selected] = ItemStack.new(id, 1, 0)
	p.inventory.changed.emit()
	p.teleport(C.feet(c))
	p.vitals.stamina = Config.STAMINA_MAX
	p.test_aim = way
	main.camera.follow()
	for i: int in 40:
		await tree.physics_frame
	var before: int = b.shown
	Input.action_press(&"use_item")
	for i: int in 4:
		await tree.physics_frame
	Input.action_release(&"use_item")
	for i: int in 40:
		await tree.physics_frame
	return b.shown - before
