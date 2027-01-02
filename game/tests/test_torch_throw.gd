extends "res://tests/base_test.gd"
## A torch thrown (items/torch_throw.gd, docs/design/gear.md "횃불 던지기").

const C := preload("res://tests/test_combat.gd")
const OPEN: Vector2i = Vector2i(40, 20)
const HERE: Vector2i = Vector2i(10, 10)


func run() -> Array[String]:
	_check_aimed()
	_check_refused()
	_check_as_by_hand()
	_check_room()
	_check_lands()
	_check_keys()
	_check_as_far()
	_check_member()
	await _check_game()
	return failures


static func _feet(c: Vector2i) -> Vector2:
	return Vector2(c.x * Config.TILE + 8, c.y * Config.TILE + 14)


func _check_aimed() -> void:
	var feet: Vector2 = _feet(HERE)
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			check_eq(TorchThrow.aimed(feet, TorchThrow.middle(HERE + Vector2i(x, y))), TorchThrow.NOWHERE, "a hand reaches (%d, %d)" % [x, y])
	for off: Vector2i in [Vector2i(2, 0), Vector2i(-2, 1), Vector2i(3, -4), Vector2i(0, 5)] as Array[Vector2i]:
		check_eq(TorchThrow.aimed(feet, TorchThrow.middle(HERE + off)), HERE + off, "the tile under the mouse (%s)" % off)
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2(1, 1).normalized()] as Array[Vector2]:
		var c: Vector2i = TorchThrow.aimed(feet, feet + way * 900.0)
		var far: float = Combat.body_point(feet).distance_to(TorchThrow.middle(c))
		check_between(far, Config.THROW_RANGE_PX - 12.0, Config.THROW_RANGE_PX + 12.0, "from afar: the last tile a bottle reaches (%s: %.0f px)" % [way, far])


func _check_refused() -> void:
	var d: WorldData = C.open_world(OPEN)
	var feet: Vector2 = _feet(HERE)
	var there: Vector2i = HERE + Vector2i(4, 0)
	check_eq(TorchThrow.refusal(d, feet, there), "", "open ground: it may")
	d.set_value(WorldData.Layer.WALL, there, Walls.pack(Walls.KIND_ROCK, 0))
	check_eq(TorchThrow.refusal(d, feet, there), WorldItems.WHY_NOT_OPEN, "into a wall")
	check_eq(TorchThrow.refusal(d, feet, there + Vector2i(1, 0)), TorchThrow.WHY_IN_THE_WAY, "over a wall")
	check_eq(TorchThrow.refusal(d, feet, Vector2i(-1, 10)), WorldItems.WHY_OUTSIDE, "off the map")
	d = C.open_world(OPEN)
	d.set_value(WorldData.Layer.PLACEABLE, there, WorldData.PLACEABLE_TORCH)
	check_eq(TorchThrow.refusal(d, feet, there), WorldItems.WHY_NOT_OPEN, "onto a torch")
	check_eq(TorchThrow.refusal(d, feet, there + Vector2i(1, 0)), "", "over a torch")
	d.set_value(WorldData.Layer.PLACEABLE, there, WorldData.PLACEABLE_ANVIL)
	check_eq(TorchThrow.refusal(d, feet, there + Vector2i(2, 0)), TorchThrow.WHY_IN_THE_WAY, "over what stops a bottle")
	for why: String in [TorchThrow.WHY_IN_THE_WAY, WorldItems.WHY_NOT_OPEN, WorldItems.WHY_OUTSIDE] as Array[String]:
		check_ne(NamesKo.refusal(why, "use"), NamesKo.REFUSED_ANY, "%s: has its words" % why)


## The tiles that take a thrown torch are those that take one from the hand: every tile of a dungeon and of a village with its ground.
func _check_as_by_hand() -> void:
	for d: WorldData in [DungeonGen.generate(7), SurfaceGen.generate(5, Config.MAP_SIZE, Village.Kind.RIVER)] as Array[WorldData]:
		var other: int = 0
		var may: int = 0
		for y: int in range(1, d.size.y - 1):
			for x: int in range(1, d.size.x - 1):
				var c: Vector2i = Vector2i(x, y)
				var by_hand: String = WorldItems.place_refusal(d, _feet(c + Vector2i.LEFT), WorldData.PLACEABLE_TORCH, c)
				other += int(WorldItems.tile_refusal(d, c, false) != by_hand)
				may += int(by_hand.is_empty())
		check(other == 0 and may > 100, "map %d: %d tiles take one, %d otherwise than by hand" % [d.map_id, may, other])


## Nobody makes a shelter from outside: a shut one is behind its wall and door, an open one is none.
func _check_room() -> void:
	var d: WorldData = WorldData.new(Vector2i(60, 40))
	d.map_id = Config.MAP_DUNGEON
	var r: Rect2i = Rect2i(10, 11, 5, 3)
	for y: int in range(r.position.y - 1, r.end.y + 1):
		for x: int in range(r.position.x - 1, r.end.x + 1):
			if not r.has_point(Vector2i(x, y)):
				d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(Walls.KIND_STONE, 0))
	var door: Vector2i = Vector2i(12, 14)
	var inside: Vector2i = Vector2i(12, 13)
	d.set_value(WorldData.Layer.WALL, door, Walls.pack(Walls.KIND_DOOR, 0))
	check_eq(Shelter.look(d, inside), Shelter.State.CLOSED_DARK, "setup: only its light is missing")
	var into: int = 0
	for y: int in range(4, 24):
		for x: int in range(4, 24):
			if Movement.can_stand(d, _feet(Vector2i(x, y))) and not r.has_point(Vector2i(x, y)):
				for ty: int in range(r.position.y, r.end.y):
					for tx: int in range(r.position.x, r.end.x):
						into += int(TorchThrow.refusal(d, _feet(Vector2i(x, y)), Vector2i(tx, ty)).is_empty())
	check_eq(into, 0, "no throw goes into a closed room")
	d.set_value(WorldData.Layer.WALL, door, Walls.pack(Walls.KIND_DOOR_OPEN, 0))
	check_eq(TorchThrow.refusal(d, _feet(Vector2i(12, 17)), inside), "", "through its open door one does")
	d.set_value(WorldData.Layer.PLACEABLE, inside, WorldData.PLACEABLE_TORCH)
	check_eq(Shelter.look(d, inside), Shelter.State.NONE, "and with the door open it is no shelter: foes come up there as ever")


func _check_lands() -> void:
	var d: WorldData = C.open_world(OPEN)
	var inv: Inventory = Inventory.new()
	var there: Vector2i = HERE + Vector2i(4, 0)
	var o: WorldItems.Outcome = TorchThrow.land(d, there, _feet(HERE), inv)
	check(o.edits.size() == 1 and o.edits[0].cell == there and inv.count_of(TorchThrow.TORCH) == 0, "it stands where it came down")
	d.set_value(WorldData.Layer.PLACEABLE, there, WorldData.PLACEABLE_ANVIL)
	o = TorchThrow.land(d, there, _feet(HERE), inv)
	check(o.edits.is_empty() and inv.count_of(TorchThrow.TORCH) == 1, "something is there by now: he has it back")
	for i: int in inv.size():
		inv.slots[i] = ItemStack.new(&"sword", 1, 0)
	o = TorchThrow.land(d, there, _feet(HERE), inv)
	check(o.edits.size() == 1 and o.edits[0].drop != null and o.edits[0].drop.item == TorchThrow.TORCH, "his bag full by now: it lies at his feet")


## Shift is the throw's only while no action is on it, and Ctrl then; a controller's is the stick that aims, pushed out.
func _check_keys() -> void:
	var torch: String = NamesKo.item(TorchThrow.TORCH)
	var use: String = GameSettings.action_label(&"use_item")
	check(TorchThrow.offered() and TorchThrow.key() == KEY_SHIFT, "the keys as they come have a throw")
	check_eq(NamesKo.torch_tip(torch), "%s · 서서 Shift+%s: 던지기" % [torch, use], "Shift, standing: it is the walk's too")
	var on: Array[InputEventKey] = []
	for k: Key in [KEY_SHIFT, KEY_CTRL] as Array[Key]:
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = k
		on.append(e)
	InputMap.action_add_event(&"dash", on[0])
	check(TorchThrow.offered() and TorchThrow.key() == KEY_CTRL, "who dashes with Shift throws with Ctrl")
	check_eq(NamesKo.torch_tip(torch), "%s · Ctrl+%s: 던지기" % [torch, use], "and is told so")
	_key(KEY_SHIFT, true)
	check(not TorchThrow.wanted(), "his Shift throws nothing")
	_key(KEY_SHIFT, false)
	_key(KEY_CTRL, true)
	check(TorchThrow.wanted() and TorchThrow.wanted(Vector2i.LEFT), "his Ctrl does, as he goes too")
	InputMap.action_add_event(&"interact", on[1])
	check(not TorchThrow.offered() and not TorchThrow.wanted(), "something on both: none")
	InputMap.action_erase_event(&"interact", on[1])
	InputMap.action_erase_event(&"dash", on[0])
	check(not TorchThrow.wanted(), "Shift is free again: Ctrl is nothing")
	_key(KEY_CTRL, false)
	Pad.on = true
	check(TorchThrow.offered() and not TorchThrow.wanted(), "a controller has one; its stick is at rest")
	for row: Array in [[0.5, false], [0.66, false], [0.7, true], [1.0, true]] as Array[Array]:
		var out: float = row[0]
		_stick(Vector2.ZERO)
		_stick(Vector2.RIGHT * out)
		check_eq(TorchThrow.wanted(), row[1], "the stick %.2f of its way out" % out)
	_stick(Vector2.ZERO)
	check(not TorchThrow.wanted(), "let go: he puts it down")
	check(NamesKo.torch_tip(torch).contains(Pad.label_of(&"use_item")), "the tip names its button (%s)" % NamesKo.torch_tip(torch))
	check(UiText.width(NamesKo.torch_tip(torch)) <= 200, "and is short (%d px)" % UiText.width(NamesKo.torch_tip(torch)))
	Pad.on = false


func _stick(v: Vector2) -> void:
	Pad.right = v
	Pad._turned = true
	for i: int in Pad.SPRING_TICKS + 1:
		Pad.step(false)


func _key(k: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## A controller's goes as far along the stick's way as it may: to the wall of a small room, over nothing that stands in its way.
func _check_as_far() -> void:
	var d: WorldData = C.open_world(OPEN)
	var feet: Vector2 = _feet(HERE)
	var point: Vector2 = feet + Vector2(Pad.AIM_FAR_PX, 0)
	var open: Vector2i = TorchThrow.as_far(d, feet, point)
	check_eq(open, TorchThrow.aimed(feet, point), "nothing in the way: where the mouse would send it")
	check(open.x - HERE.x >= 5 and open.y == HERE.y, "the whole way, in his row (%s)" % (open - HERE))
	for far: int in range(5, 1, -1):
		d.set_value(WorldData.Layer.WALL, HERE + Vector2i(far, 0), Walls.pack(Walls.KIND_STONE, 0))
		var c: Vector2i = TorchThrow.as_far(d, feet, point)
		if far > 2:
			check(c == HERE + Vector2i(far - 1, 0) and TorchThrow.refusal(d, feet, c).is_empty(), "a wall %d tiles off: before it (%s)" % [far, c - HERE])
			check(TorchThrow.reaches(feet, c), "the host takes it")
		else:
			check(c == open and not TorchThrow.refusal(d, feet, c).is_empty(), "a wall two tiles off: nowhere, and it says why")


## A session's player (no input of his own is read there): what throws is said to him (throws_far, SessionBots.Action.far), not read off the keys.
func _check_member() -> void:
	var p: Player = Player.new()
	p.local_input = false
	p.setup(C.open_world(OPEN), "paladin", _feet(HERE))
	add_node(p)
	p.inventory.slots[p.inventory.selected] = ItemStack.new(TorchThrow.TORCH, 2, ItemDB.normalize_grade(TorchThrow.TORCH))
	_shift(true)
	var far: Vector2 = TorchThrow.middle(HERE + Vector2i(4, 0))
	var f: NetProtocol.InputFrame = p.make_frame(Vector2i.ZERO, far, true, true, true)
	check_eq([f.op, f.anim, f.cell, p.throw_cell], [NetProtocol.Op.USE, -1, HERE + Vector2i.RIGHT, TorchThrow.NOWHERE], "unsaid: beside him")
	p.throws_far = true
	f = p.make_frame(Vector2i.ZERO, far, true, true, true)
	check_eq([f.op, f.anim, f.cell], [NetProtocol.Op.THROW, RigData.Anim.THROW, HERE + Vector2i(4, 0)], "the same press thrown: the bottle's request, with the tile")
	f = p.make_frame(Vector2i.ZERO, far, true, false, true)
	check_eq(f.anim, -1, "one a press: held down it throws no other")
	check_eq(Player.impact_tick_of(TorchThrow.TORCH, RigData.Anim.THROW), Potions.impact_tick(RigData.Anim.THROW), "it leaves the hand on the bottle's frame")
	_shift(false)


# --- the game --------------------------------------------------------------------------------------------------------------------------

func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(2)
	main._apply_test_options(CliOptions.parse(PackedStringArray(["--test-no-spawns", "--test-no-creatures", "--time=9000"])))
	await _check_by_day(main)
	main.travel(Config.MAP_DUNGEON)
	await _ticks(2)
	var p: Player = main.player
	var d: WorldData = p.data
	var way: Vector2i = _open_way(d, p)
	if check(d.map_id == Config.MAP_DUNGEON and way != Vector2i.ZERO, "setup: in the dungeon, with room to throw"):
		await _check_throw(main, way)
		await _check_not_thrown(main, way)
		await _check_saved(main, way)
		await _check_leader_sleeps(main)
	_shift(false)
	main.get_parent().remove_child(main)
	main.free()


## Four tiles off from him that take one, and he stands in the middle of his tile.
func _open_way(d: WorldData, p: Player) -> Vector2i:
	var here: Vector2i = Aim.feet_cell(p.sim_position)
	p.teleport(_feet(here))
	for off: Vector2i in [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(3, 3), Vector2i(-3, 3), Vector2i(3, 0), Vector2i(-3, 0)] as Array[Vector2i]:
		if TorchThrow.refusal(d, p.sim_position, here + off).is_empty():
			return off
	return Vector2i.ZERO


func _hold_torches(p: Player, n: int) -> void:
	for i: int in p.inventory.size():
		var s: ItemStack = p.inventory.stack_at(i)
		if s != null and s.id == TorchThrow.TORCH:
			p.inventory.slots[i] = null  # what he starts with
	p.inventory.slots[p.inventory.selected] = ItemStack.new(TorchThrow.TORCH, n, ItemDB.normalize_grade(TorchThrow.TORCH))
	p.inventory.changed.emit()


func _aim_at(p: Player, c: Vector2i) -> void:
	p.test_aim = TorchThrow.middle(c) - p.sim_position


## Its lights: those of torches that stand and of the one in the air.
static func _lights(w: GameWorld) -> int:
	var n: int = 0
	for l: Node in w.lighting.torches.get_children():
		n += int(l.name.begins_with("TorchLight_") or l.name == &"ThrownTorchLight")
	return n


func _check_throw(main: Main, off: Vector2i) -> void:
	var p: Player = main.player
	var w: GameWorld = main.current_world()
	var c: Vector2i = Aim.feet_cell(p.sim_position) + off
	var other: int = _lights(w)
	_hold_torches(p, 3)
	_aim_at(p, c)
	await _ticks(2)
	main.marker.refresh()  # it is set as a frame is drawn: under load none is in two ticks
	check_eq([main.marker.look, Vector2i(main.marker.position) / Config.TILE], [TargetMarker.Look.AIM, p.aim_cell], "no Shift: the tile beside him")
	_shift(true)
	await _ticks(2)
	main.marker.refresh()
	check_eq([main.marker.look, Vector2i(main.marker.position) / Config.TILE], [TargetMarker.Look.THROW, c], "Shift: the tile it goes to")
	var before: Vector2 = p.sim_position
	await _click()
	_shift(false)
	check_eq([p.action_anim, p.action_cell], [RigData.Anim.THROW, c], "a click: he throws")
	var release: int = Potions.impact_tick(RigData.Anim.THROW)
	var ticks: int = 0
	var left: int = -1
	var low: float = -INF
	var seen: Array[int] = []
	var moved: float = 0.0
	var last: Vector2 = Vector2.INF
	while p.action_anim >= 0 or main.torch_out != null:
		if main.torch_out != null:
			var at: Vector2 = main.torch_out.light.position
			var picture: Sprite2D = main.torch_out.node.get_child(0) as Sprite2D
			low = maxf(low, picture.position.y + picture.texture.get_height() / 2.0)
			moved += at.distance_to(last) if last != Vector2.INF else 0.0
			last = at
			if not seen.has(_lights(w)):
				seen.append(_lights(w))
			if left < 0:
				left = ticks
				check_eq(p.inventory.count_of(TorchThrow.TORCH), 2, "in the air: one is gone from the bag")
		ticks += 1
		await _ticks(1)
		if ticks > 200:
			break
	check_between(ticks, PlayerSim.action_ticks(RigData.Anim.THROW) - 3, PlayerSim.action_ticks(RigData.Anim.THROW) + 20, "as long as a bottle's throw (%d ticks)" % ticks)
	check_between(left, release - 4, release + 1, "it leaves the hand when a bottle does (tick %d of %d)" % [left, release])
	check_eq(seen, [other + 1] as Array[int], "in the air it has one light")
	check(low <= 0.0, "never under the ground it is over (%.0f px)" % low)
	check(moved > 24.0, "which goes with it (%.0f px)" % moved)
	check_eq([_lights(w), w.data.get_value(WorldData.Layer.PLACEABLE, c)], [other + 1, WorldData.PLACEABLE_TORCH], "there it stands, one light still")
	check_eq([p.inventory.count_of(TorchThrow.TORCH), main.torches_thrown], [2, 1], "one torch used")
	check_eq(w.fixtures.verify()["mismatches"], 0, "drawn like one put down")
	check(p.sim_position.is_equal_approx(before), "he stood still")
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	check(not a.kept_quiet(_feet(c)) and not a.in_light(_feet(c)), "foes may come up in its light as before")
	_hold_torches(p, 3)
	var beside: Vector2i = Aim.feet_cell(p.sim_position) + Vector2i(signi(off.x), signi(off.y))
	_shift(true)
	_aim_at(p, beside)
	await _click()
	check_eq([p.action_anim, w.data.get_value(WorldData.Layer.PLACEABLE, beside)], [-1, WorldData.PLACEABLE_TORCH], "Shift and the tile beside him: put down by hand")
	_shift(false)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, beside, WorldData.PLACEABLE_NONE))
	_aim_at(p, c)
	await _click()
	check_eq([p.action_anim, w.data.get_value(WorldData.Layer.PLACEABLE, p.aim_cell)], [-1, WorldData.PLACEABLE_TORCH], "no Shift, the mouse far off: beside him as ever")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, p.aim_cell, WorldData.PLACEABLE_NONE))
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE))


func _check_not_thrown(main: Main, off: Vector2i) -> void:
	var p: Player = main.player
	var w: GameWorld = main.current_world()
	var c: Vector2i = Aim.feet_cell(p.sim_position) + off
	var was: int = w.data.get_value(WorldData.Layer.WALL, c)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, 0)))
	_hold_torches(p, 3)
	_shift(true)
	_aim_at(p, c)
	await _ticks(2)
	main.marker.refresh()
	check_eq(main.marker.look, TargetMarker.Look.REFUSED, "a wall: the mark is red")
	var brick: float = Color8(64, 44, 28).srgb_to_linear().get_luminance() + 0.05  # a dungeon's, as the desktop showed it
	var red: float = TargetMarker.color_of(TargetMarker.Look.REFUSED).srgb_to_linear().get_luminance() + 0.05
	check(red / brick > 2.5, "and shows on dark brick (%.1f to 1)" % (red / brick))
	var torches: int = w.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TORCH)
	await _click()
	check_eq([p.action_anim, p.inventory.count_of(TorchThrow.TORCH), w.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TORCH)], [-1, 3, torches],
		"refused: no throw, none used, none put beside him")
	check_eq(main.hud.refused_now(), NamesKo.refusal(WorldItems.WHY_NOT_OPEN), "and it says why")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, was))
	# the tile is taken while he swings his arm: he keeps it
	await _click()
	check_eq(p.action_anim, RigData.Anim.THROW, "setup: he throws")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_ANVIL))
	var flew: bool = false
	while p.action_anim >= 0:
		await _ticks(1)
		flew = flew or main.torch_out != null
	check(not flew and p.inventory.count_of(TorchThrow.TORCH) == 3, "taken before it left the hand: he keeps it")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE))
	# another thing in hand: Shift is nothing
	p.inventory.slots[p.inventory.selected] = ItemStack.new(&"sword", 1, 0)
	p.inventory.changed.emit()
	await _ticks(2)
	check_eq(p.throw_cell, TorchThrow.NOWHERE, "a sword is not thrown")
	_shift(false)
	# a controller's stick: pushed out it throws, as far as a wall lets it; leaned it puts the torch down beside him
	_hold_torches(p, 3)
	Pad.on = true
	var way: Vector2 = Vector2(c - Aim.feet_cell(p.sim_position)).normalized()
	p.test_aim = null
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, 0)))
	for out: float in [1.0, 0.55] as Array[float]:
		_stick(MapCam.now.in_picture(way).normalized() * out)
		await _ticks(3)
		var at: Vector2i = p.throw_cell
		check_eq(at != TorchThrow.NOWHERE, out == 1.0, "the stick %.2f out (%s)" % [out, at])
		check(out < 1.0 or at != c and TorchThrow.refusal(w.data, p.sim_position, at).is_empty(), "before the wall (%s of %s)" % [at, c])
		torches = w.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TORCH)
		await _click()
		check_eq(p.action_anim == RigData.Anim.THROW, out == 1.0, "and what the button does")
		await _ticks(60)
		check_eq(w.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TORCH), torches + 1, "it stands")
		for y: int in range(-7, 8):
			for x: int in range(-7, 8):
				var cell: Vector2i = Aim.feet_cell(p.sim_position) + Vector2i(x, y)
				if w.data.get_value(WorldData.Layer.PLACEABLE, cell) == WorldData.PLACEABLE_TORCH:
					w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, cell, WorldData.PLACEABLE_NONE))
	_stick(Vector2.ZERO)
	Pad.on = false
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, was))
	# the tip
	check_eq(main.hud.torch_tip.call(), true, "a torch in hand tells of the throw")
	main.torches_thrown = TorchThrow.TIPS
	check_eq(main.hud.torch_tip.call(), false, "after %d throws no more" % TorchThrow.TIPS)
	main.torches_thrown = 0
	check(UiText.width(NamesKo.torch_tip(NamesKo.item(TorchThrow.TORCH))) <= 200, "its words are short (%d px)" % UiText.width(NamesKo.torch_tip(NamesKo.item(TorchThrow.TORCH))))


## No file is written without the one in the air.
func _check_saved(main: Main, off: Vector2i) -> void:
	var p: Player = main.player
	var w: GameWorld = main.current_world()
	var c: Vector2i = Aim.feet_cell(p.sim_position) + off
	_hold_torches(p, 1)
	_aim_at(p, c)
	_shift(true)
	await _click()
	_shift(false)
	var waited: int = 0
	while main.torch_out == null and waited < 60:
		waited += 1
		await _ticks(1)
	if check(main.torch_out != null, "setup: one is in the air"):
		main._save_files("test", false, false)
		check_eq([main.torch_out == null, w.data.get_value(WorldData.Layer.PLACEABLE, c)], [true, WorldData.PLACEABLE_TORCH], "written: it stands there already")
	while p.action_anim >= 0:
		await _ticks(1)


## Above ground its lamp has the hour's share, as one put down by hand has.
func _check_by_day(main: Main) -> void:
	var w: GameWorld = main.world
	var there: Vector2i = Aim.feet_cell(main.player.sim_position)
	var cells: Array[Vector2i] = []
	for y: int in range(-14, 15):
		for x: int in range(-14, 15):
			if cells.size() < 2 and WorldItems.tile_refusal(w.data, there + Vector2i(x, y), false).is_empty():
				cells.append(there + Vector2i(x, y))
	if not check(cells.size() == 2, "setup: ground for two torches"):
		return
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, cells[0], WorldData.PLACEABLE_TORCH))
	await _ticks(3)
	main.torch_out = TorchThrow.Flight.new(w, TorchThrow.middle(cells[1]) + Vector2(20, 0), cells[1])
	await _ticks(20)
	var by_hand: PointLight2D = w.fixtures.light_nodes[cells[0]]
	var thrown: PointLight2D = w.fixtures.light_nodes.get(cells[1], null)
	if check(main.torch_out == null and thrown != null, "setup: it stands"):
		check_eq([thrown.enabled, thrown.energy], [by_hand.enabled, by_hand.energy], "its lamp burns as the hour has it")
		check(by_hand.energy < Config.TORCH_LIGHT_ENERGY, "setup: by day (%.2f)" % by_hand.energy)
	for c: Vector2i in cells:
		w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE))


func _check_leader_sleeps(main: Main) -> void:
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	if not check(a.boss != null and a.boss.sim != null and a.boss.sim.state == BossSim.State.SLEEP, "setup: the leader sleeps"):
		return
	var there: Vector2i = Aim.feet_cell(a.boss.sim.pos) + Vector2i(1, 1)
	var stand: Vector2i = TorchThrow.NOWHERE
	for off: Vector2i in [Vector2i(0, 5), Vector2i(4, 2), Vector2i(-4, 2), Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 3)] as Array[Vector2i]:
		if TorchThrow.refusal(main.player.data, _feet(there + off), there).is_empty() and Movement.can_stand(main.player.data, _feet(there + off)):
			stand = there + off
			break
	if not check(stand != TorchThrow.NOWHERE, "setup: his room takes one"):
		return
	main.torch_out = TorchThrow.Flight.new(main.current_world(), Combat.body_point(_feet(stand)), there)
	var ticks: int = 0
	while main.torch_out != null and ticks < 100:
		ticks += 1
		await _ticks(1)
	await _ticks(30)
	check_eq([main.current_world().data.get_value(WorldData.Layer.PLACEABLE, there), a.boss.sim.state, a.boss.sim.hp], [WorldData.PLACEABLE_TORCH, BossSim.State.SLEEP, a.boss.sim.hp_max],
		"one comes down beside the leader: he sleeps on, unhurt")


func _ticks(n: int) -> void:
	for i: int in n:
		await tree.physics_frame


func _click() -> void:
	Input.action_press(&"use_item")
	await _ticks(2)
	Input.action_release(&"use_item")
	await _ticks(1)


static func _shift(down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_SHIFT
	e.physical_keycode = KEY_SHIFT
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
