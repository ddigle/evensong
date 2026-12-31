extends "res://tests/base_test.gd"
## The light of a torch in his hand (Player.torch_glow, TorchLight.set_body_light; docs/design/gear.md "횃불 던지기"): what he sees himself, no rule's.

const T := preload("res://tests/test_torch_throw.gd")
const C := preload("res://tests/test_combat.gd")


func run() -> Array[String]:
	_check_widths()
	_check_hand()
	_check_friend()
	_check_bearers()
	_check_deep()
	_check_rules()
	await _check_thrown()
	return failures


static func _reach(l: PointLight2D) -> float:
	return l.texture.get_width() * l.texture_scale / 2.0


func _check_widths() -> void:
	var l: PointLight2D = TorchLight.body_light()
	var bare: float = _reach(l)
	TorchLight.set_body_light(l, false, 1.0)
	var held: Vector2 = Vector2(_reach(l), l.energy)
	check(l.range_item_cull_mask & Config.LIGHT_LAYER_WORLD != 0, "it falls on the ground")
	var last: float = bare
	for i: int in 9:
		TorchLight.set_body_light(l, false, (i + 1) / 10.0)
		check(_reach(l) > last and _reach(l) < held.x, "step by step (%.1f)" % _reach(l))
		last = _reach(l)
	TorchLight.set_body_light(l, true)
	var fire: Vector2 = Vector2(_reach(l), l.energy)
	var stands: float = TorchLight.texture_for(Config.TORCH_LIGHT_RADIUS_PX).get_width() / 2.0
	check(bare * 1.3 < held.x and held.x <= fire.x and fire.x < stands and fire.y < held.y and held.y < Config.TORCH_LIGHT_ENERGY, "bare %.0f, a torch in hand %.0f, fire armour %.0f, a torch on the ground %.0f" % [bare, held.x, fire.x, stands])
	for share: float in [0.0, 0.3, 1.0]:
		TorchLight.set_body_light(l, true, share)
		check_eq(Vector2(_reach(l), l.energy), fire if share < 1.0 else held, "with fire armour the two are not added up (%.1f)" % share)
	TorchLight.set_body_light(l, false, 0.5)
	check_between(TorchLight.wider(l), 1.35, 1.5, "a wide dungeon's picture has it half up too (DeepLamps.own_wide; the rest needs the art: test_deep3d)")
	TorchLight.set_body_light(l, false)
	check_eq(TorchLight.wider(l), 1.0, "and as it was")
	check(is_equal_approx(_reach(l), bare) and is_equal_approx(l.energy, Config.BODY_LIGHT_ENERGY) and l.range_item_cull_mask == Config.LIGHT_LAYER_ACTORS, "and back to his own")
	l.free()
	check(View3D.NEAR_REACH.y > View3D.NEAR_REACH.x and View3D.NEAR_REACH.y < stands * Ground3D.PX * 1.4, "above ground less far than one on the ground too (View3D._lamp)")


func _one(map: int = Config.MAP_DUNGEON) -> Player:
	var p: Player = Player.new()
	p.local_input = false
	p.controls = true
	p.gear_on = true
	var d: WorldData = C.open_world(Vector2i(40, 20))
	d.map_id = map
	p.setup(d, "paladin", T._feet(Vector2i(10, 10)))
	add_node(p)
	p.set_physics_process(false)
	return p


static func _hold(p: Player, id: StringName) -> void:
	p.inventory.slots[p.inventory.selected] = ItemStack.new(id, 1, ItemDB.normalize_grade(id)) if not id.is_empty() else null
	p.inventory.changed.emit()


static func _lamps_of(n: Node) -> int:
	return n.find_children("*", "Light2D", true, false).size()


func _check_hand() -> void:
	var p: Player = _one()
	_hold(p, &"sword")
	p._step_torch_glow()
	var bare: float = _reach(p.body_light)
	var lamps: int = _lamps_of(p)
	_hold(p, TorchThrow.TORCH)
	var ticks: int = 0
	while p.torch_glow < 1.0 and ticks < 100:
		p._step_torch_glow()
		ticks += 1
	check_between(ticks / float(Config.NET_TICK_RATE), 0.15, 0.25, "it comes up in a moment (%d ticks)" % ticks)
	check(_reach(p.body_light) > bare * 1.3 and _lamps_of(p) == lamps, "his own light, wider: no other is made")
	p._sync_view()
	check(_reach(p.body_light) > bare * 1.3, "and stays so as he is drawn")
	_hold(p, &"sword")
	p._step_torch_glow()
	check(_reach(p.body_light) > bare * 1.2, "put away it goes down, not out")
	for i: int in 20:
		p._step_torch_glow()
	check(is_equal_approx(_reach(p.body_light), bare), "till it is his own again")
	_hold(p, TorchThrow.TORCH)
	p.start_action(RigData.Anim.THROW, TorchThrow.TORCH)
	p.torch_glow = 1.0
	p.action_tick = Player.impact_tick_of(TorchThrow.TORCH, RigData.Anim.THROW) - 1
	p._step_torch_glow()
	check_eq(p.torch_glow, 1.0, "it burns till it leaves the hand")
	p.action_tick += 1
	p._step_torch_glow()
	check_eq(p.torch_glow, 0.0, "thrown: at once none")
	for i: int in 20:
		p._step_torch_glow()
	check_eq(p.torch_glow, 0.0, "while the throw goes on")
	p.start_action(RigData.Anim.THROW, TorchThrow.TORCH)
	for i: int in 20:
		p._step_torch_glow()
	check_eq(p.torch_glow, 1.0, "and one thrown straight after it burns in his hand first")
	p.action_anim = -1
	for row: Array in [["carrying the altar", func() -> void: p.carrying_altar = true, func() -> void: p.carrying_altar = false],
			["down", func() -> void: p.vitals.life = Vitals.Life.DOWN, func() -> void: p.vitals.life = Vitals.Life.ALIVE]]:
		var on: Callable = row[1]
		var off: Callable = row[2]
		p.torch_glow = 1.0
		on.call()
		for i: int in 20:
			p._step_torch_glow()
		check_eq(p.torch_glow, 0.0, "none: %s" % row[0])
		off.call()


## A friend's as this machine sees him (held_from_state): his torch lights the place here too, above ground as well, where he has no other light; his
## fire armour is not known here.
func _check_friend() -> void:
	for map: int in [Config.MAP_DUNGEON, Config.MAP_SURFACE] as Array[int]:
		var p: Player = _one(map)
		p.controls = false
		p.held_from_state = true
		p.state_held = &"sword"
		p._sync_view()
		check_eq([p.body_light.enabled, p.torch_glow], [map != Config.MAP_SURFACE, 0.0], "map %d: a friend with a sword" % map)
		var bare: float = _reach(p.body_light)
		p.state_held = TorchThrow.TORCH
		p._step_torch_glow()
		check(p.body_light.enabled and p.body_light.energy < (Config.HELD_TORCH_LIGHT_ENERGY if map != Config.MAP_SURFACE else 0.1), "map %d: it comes up (%.2f)" % [map, p.body_light.energy])
		for i: int in 20:
			p._step_torch_glow()
		check(_reach(p.body_light) > bare * 1.3 and is_equal_approx(p.body_light.energy, Config.HELD_TORCH_LIGHT_ENERGY), "map %d: his torch lights the place" % map)
		p.state_held = &"potion_healing"  # the drink key's (Player.seen_id): the bottle is what is told of his hand meanwhile
		for i: int in 36:
			p.show_state(p.sim_position, p.facing, false, false, Config.DRINK_ANIM, i)
			p._step_torch_glow()
		check_eq(p.torch_glow, 1.0, "map %d: it burns on while he drinks" % map)
		p.state_held = TorchThrow.TORCH
		p.show_state(p.sim_position, p.facing, false, false, RigData.Anim.THROW, Player.impact_tick_of(TorchThrow.TORCH, RigData.Anim.THROW) + 1)
		p._step_torch_glow()
		check_eq(p.torch_glow, 0.0, "map %d: thrown, his hand is dark" % map)
		p.state_held = &"sword"
		for i: int in 20:
			p._step_torch_glow()
		check_eq(p.body_light.enabled, map != Config.MAP_SURFACE, "map %d: put away" % map)
	var me: Player = _one(Config.MAP_SURFACE)
	_hold(me, TorchThrow.TORCH)
	for i: int in 20:
		me._step_torch_glow()
	check(not me.body_light.enabled and me.torch_glow == 1.0, "his own above ground is the picture's (View3D.near_lamp): not two")
	me.data.map_id = Config.MAP_DUNGEON
	_hold(me, &"")
	for i: int in 20:
		me._step_torch_glow()
	check(me.body_light.enabled and is_equal_approx(me.body_light.energy, Config.BODY_LIGHT_ENERGY), "and down the stairs he has his own faint one")


## In a wide dungeon only the nearest few of his friends' torches are lamps (Deep3D.burn; the picture itself: test_deep3d, with the art).
func _check_bearers() -> void:
	var all: Array[Player] = []
	for i: int in 8:
		var p: Player = Player.new()
		p.position = Vector2(100.0 - 10.0 * i, 0.0)
		p.torch_glow = float(i != 7)
		all.append(p)
	var lit: Array[Player] = Deep3D.bearers(all, Vector2.ZERO)
	check_eq(lit.map(func(p: Player) -> int: return all.find(p)), [6, 5, 4], "the nearest, and none whose hand holds no torch")
	check_eq(Deep3D.bearers(all.slice(6), Vector2.ZERO).size(), 1, "one of two")
	for p: Player in all:
		p.free()


## In a wide dungeon's lamps (they need no art), where nothing else burns: more of it on the floor under it than of his own, less than under a torch on the
## ground. Its bare force is no measure: the second dungeon's own is the stronger one, but hangs higher and falls faster.
func _check_deep() -> void:
	for second: bool in [false, true] as Array[bool]:
		var lamps: DeepLamps = DeepLamps.new(second)
		add_node(lamps)
		var l: PointLight2D = TorchLight.body_light()
		var far: Array[float] = []
		var under: Array[float] = []
		for held: float in [0.0, 1.0] as Array[float]:
			TorchLight.set_body_light(l, false, held)
			lamps.own_wide = TorchLight.wider(l)
			lamps.follow(Vector3.ZERO, Vector3.ZERO, ShaderMaterial.new(), false)
			under.append(_under(lamps.own.light_energy, lamps.own.omni_attenuation, lamps.own.omni_range, lamps.own.position.y))
			far.append(_floor_at(lamps.own, 4.0))
		var stands: PointLight2D = TorchLight.make(Config.TORCH_LIGHT_RADIUS_PX, Config.TORCH_LIGHT_ENERGY, Vector2.ZERO)
		lamps.begin()
		lamps.also(stands, Vector3(0.0, View3D.LAMP_UP_PX * Ground3D.PX, 0.5))  # as Deep3D.burn has it
		lamps.done(DeepLamps.OUT_SEC)
		var it: DeepLamps.Lamp = lamps.others[0]
		var ground: float = _under(it.force, DeepLamps.FADE, it.reach, it.at.y)
		check(under[0] < under[1] and under[1] < ground * 0.8, "second %s: on the floor under it bare %.2f, held %.2f, a torch on the ground %.2f" % [second, under[0], under[1], ground])
		check(far[1] > far[0] * 1.3, "second %s: and four tiles off more than bare (%.3f, %.3f)" % [second, far[0], far[1]])
		l.free()
		stands.free()


## What a light so strong, falling so fast and reaching so far gives the floor `up` units right under it.
static func _under(force: float, fade: float, reach: float, up: float) -> float:
	return force * pow(1.0 - pow(up / reach, 4.0), 2.0) * pow(up, -fade)


## And the one light `l` gives it `off` units aside.
static func _floor_at(l: OmniLight3D, off: float) -> float:
	var d: float = Vector2(off, l.position.y).length()
	return 0.0 if d >= l.omni_range else _under(l.light_energy, l.omni_attenuation, l.omni_range, d) * l.position.y / d


## It is light to see by: what asks whether a place is lit, safe or a shelter answers as with a sword in his hand.
func _check_rules() -> void:
	var said: Array[Array] = []
	for id: StringName in [&"sword", TorchThrow.TORCH] as Array[StringName]:
		var p: Player = _one()
		var d: WorldData = p.data
		var here: Vector2i = Aim.feet_cell(p.sim_position)
		for y: int in range(here.y - 2, here.y + 3):
			for x: int in range(here.x - 2, here.x + 3):
				if maxi(absi(x - here.x), absi(y - here.y)) == 2:
					d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
		d.set_value(WorldData.Layer.WALL, here + Vector2i(0, 2), Walls.pack(Walls.KIND_DOOR, 0))
		_hold(p, id)
		for i: int in 20:
			p._step_torch_glow()
		var a: Arena = Arena.new()
		a.setup(d, 1)
		var before: int = hash(d.layers)
		a.step([p] as Array[Player])
		said.append([Shelter.look(d, here), a.in_light(p.sim_position), a.kept_quiet(p.sim_position), Farming.in_light(d, here), Storage.in_light(d, Rect2i(here, Vector2i.ONE)),
			Purify.pools_on(d, [here] as Array[Vector2i]), hash(d.layers) == before])
	check_eq(said[1], said[0], "the rules see no light in his hand")
	check_eq(said[1][0], Shelter.State.CLOSED_DARK, "a closed room he stands in with it is dark still")


# --- the game --------------------------------------------------------------------------------------------------------------------------

func _check_thrown() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-no-spawns", "--test-no-creatures", "--time=9000"])))
	main.travel(Config.MAP_DUNGEON)
	await _ticks(2)
	var p: Player = main.player
	var here: Vector2i = Aim.feet_cell(p.sim_position)
	p.teleport(T._feet(here))
	var to: Vector2i = TorchThrow.NOWHERE
	for off: Vector2i in [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(3, 3), Vector2i(-3, 3)] as Array[Vector2i]:
		if TorchThrow.refusal(p.data, p.sim_position, here + off).is_empty():
			to = here + off
			break
	if check(to != TorchThrow.NOWHERE, "setup: room to throw"):
		for left: int in [1, 0] as Array[int]:
			for i: int in p.inventory.size():
				var s: ItemStack = p.inventory.stack_at(i)
				if s != null and s.id == TorchThrow.TORCH:
					p.inventory.slots[i] = null
			p.inventory.slots[p.inventory.selected] = ItemStack.new(TorchThrow.TORCH, left + 1, ItemDB.normalize_grade(TorchThrow.TORCH))
			p.inventory.changed.emit()
			await _throw(main, to, left)
			main.current_world().apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, to, WorldData.PLACEABLE_NONE))
	main.get_parent().remove_child(main)
	main.free()


func _throw(main: Main, to: Vector2i, left: int) -> void:
	var p: Player = main.player
	p.test_aim = TorchThrow.middle(to) - p.sim_position
	await _ticks(20)
	check_eq(p.torch_glow, 1.0, "%d left: it burns in his hand" % left)
	T._shift(true)
	Input.action_press(&"use_item")
	await _ticks(2)
	Input.action_release(&"use_item")
	T._shift(false)
	var before: Array[float] = []
	var after: Array[float] = []
	var waited: int = 0
	while (p.action_anim >= 0 or waited == 0) and waited < 100:
		(before if main.torches_thrown == main.get_meta(&"thrown", 0) else after).append(p.torch_glow)
		await _ticks(1)
		waited += 1
	main.set_meta(&"thrown", main.torches_thrown)
	check(before.size() > 5 and before.count(1.0) == before.size(), "%d left: and as he swings it" % left)
	check(after.size() > 5 and after.count(0.0) == after.size(), "%d left: gone with the torch, till the throw is over" % left)
	await _ticks(20)
	check_eq(p.torch_glow, float(left), "%d left: then %s" % [left, "the next one burns" if left > 0 else "none"])


func _ticks(n: int) -> void:
	for i: int in n:
		await tree.physics_frame
