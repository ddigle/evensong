extends "res://tests/base_test.gd"
## docs/design/gear.md "세계의 모루와 솥도": the light at the station while there is something hot in its window (Glints3D.heat).

const FRAME: float = 1.0 / 60.0

var _hour: float = 0.0


func run() -> Array[String]:
	var ground: Ground3D = Ground3D.new()
	var glints: Glints3D = Glints3D.new()
	add_node(glints)
	glints.setup(ground, func() -> float: return _hour)
	var panel: CraftingPanel = CraftingPanel.new()
	add_node(panel)
	glints.heat(panel, FRAME)
	check(not glints.ember.visible, "no window: no light")
	panel.station = _at(Crafting.ANVIL, Rect2i(10, 20, 2, 1))
	check_eq(Crafting.foot_of(panel.station), Vector2(11 * Config.TILE, 21 * Config.TILE), "where the station stands")
	glints.heat(panel, FRAME)
	check(not glints.ember.visible, "nothing hot: none")
	# As bright as the row, and brightest all through the moment of the blow.
	var h: Hammer = Hammer.new(Crafting.recipe(&"repair_sword_t1"), ItemStack.new(&"sword_t1", 1, 0))
	panel.hammer = h
	var most: float = 0.0
	var at_hit: PackedFloat32Array = []
	while h.blow == Hammer.Blow.NONE:
		glints.heat(panel, FRAME)
		most = maxf(most, glints.ember.light_energy)
		if h.ticks > 0 and h.glow() > 0.0:
			check(glints.ember.visible and is_equal_approx(glints.ember.light_energy, Glints3D.HEAT.x * h.glow()), "tick %d: as bright as the row" % h.ticks)
		if Hammer.judge(h.ticks) == Hammer.Blow.HIT:
			at_hit.append(glints.ember.light_energy)
		h.step()
	at_hit.sort()
	check(at_hit.size() > 0 and at_hit[0] == most, "never brighter than in the moment (%d ticks)" % at_hit.size())
	check(Glints3D.warmth(h) == 0.0, "left alone: cold")
	# In time it fades with the row; missed, or with the window closed on it, it is out soon but not from one frame to the next.
	h = _hot(panel)
	check(h.strike() == Hammer.Blow.HIT, "setup: in time")
	var was: float = INF
	while h.step():
		glints.heat(panel, FRAME)
		check(glints.ember.light_energy < was, "struck: less and less")
		was = glints.ember.light_energy
	for closed: bool in [true, false]:
		h = _hot(panel)
		glints.heat(panel, FRAME)
		var there: Vector3 = glints.ember.position
		if closed:
			panel.hammer = null
			panel.station = null
		else:
			h.blow = Hammer.Blow.EARLY
		glints.heat(panel, FRAME)
		check(glints.ember.visible and glints.ember.position == there, "closed %s: it goes out where it was" % closed)
		for i: int in ceili(1.0 / (Glints3D.HEAT_PACE * FRAME)):
			glints.heat(panel, FRAME)
		check(not glints.ember.visible, "and is out")
		panel.station = _at(Crafting.ANVIL, Rect2i(10, 20, 2, 1))
	# The pot in its potion's colour, and the night's light is not the day's.
	panel.station = _at(Crafting.ALCHEMY, Rect2i(10, 20, 3, 1))
	var seen: Array[Color] = []
	for id: StringName in [&"potion_healing_common", &"potion_buff_common", &"potion_poison_common"] as Array[StringName]:
		panel.hammer = Brew.new(Crafting.recipe(id))
		panel.hammer.ticks = Config.HAMMER_FROM_TICKS
		glints.heat(panel, FRAME)
		check(glints.ember.light_color == CraftingPanel.pot_ink(panel.hammer) and not seen.has(glints.ember.light_color), "%s: its own colour" % id)
		seen.append(glints.ember.light_color)
	_hour = 1.0
	glints.heat(panel, FRAME)
	check(is_equal_approx(glints.ember.light_energy, Glints3D.HEAT.y), "at night")
	_check_others(glints)
	# Stirred in time the pot is as bright by day as the struck metal, at night half as bright.
	for night: bool in [false, true]:
		_hour = float(night)
		var lit: PackedFloat32Array = []
		for cap: float in [INF, Feel.STIR_MOST] as Array[float]:
			glints._left.fill(0.0)
			glints.flash(Vector2(100.0, 100.0), 8.0, Color.WHITE, Feel.HAMMER_LIGHT, Glints3D.SEC, cap)
			lit.append(glints._most[glints._left.find(1.0)])
		check(is_equal_approx(lit[1], lit[0] * (0.5 if night else 1.0)), "the pot beside the anvil, night %s: %s" % [night, lit])
	panel.free()
	glints.free()
	await _check_picture()
	return failures


## What the others have hot (BenchWork): each at its own station, as bright as in his own window, and out when his is.
func _check_others(glints: Glints3D) -> void:
	_hour = 0.0
	var anvil: Vector2 = Vector2(400, 300)
	var table: Vector2 = Vector2(480, 300)
	glints.light_up(anvil, -1)
	glints.light_up(table, Potions.Effect.POISON)
	var metal: Hammer = Hammer.new(null, null)
	check(glints.others.size() == 2 and glints.others[0].lamp != glints.others[1].lamp and glints.others[0].lamp != glints.ember, "a lamp each, and none of them his own")
	check(glints.others[0].tint == Feel.SPARK_BURN and glints.others[1].tint == Glints3D.SPLASHES[Potions.Effect.POISON], "the metal's colour, and the potion's")
	for t: int in Config.HAMMER_UNTIL_TICKS + 8:
		glints.cool(FRAME)
		metal.step()
		if t % 7 == 3:
			check(absf(glints.others[0].lamp.light_energy - Glints3D.HEAT.x * metal.glow()) < 0.2 and glints.others[0].lamp.visible, "%d ticks on: as bright as his row (%.2f)" % [t, glints.others[0].lamp.light_energy])
	check(glints.others[1].lamp.visible and glints.others[1].lamp.light_energy < Glints3D.HEAT.x, "nobody strikes it: it fades")
	glints.cool(0.0, table)
	check(not glints.others[1].lamp.visible and glints.others[0].lamp.visible, "the pot in the local player's own window has his light")
	glints.light_up(anvil, -1)
	check(glints.others.size() == 2 and glints.others[0].metal.ticks == 0, "one more at the same anvil: from the start")
	for i: int in Config.HAMMER_TICKS + 2:  # a tick may end a frame later
		glints.cool(FRAME)
	check(glints.others.is_empty(), "and out")
	for i: int in Glints3D.HEAT_OTHERS + 1:
		glints.light_up(anvil + Vector2(64 * i, 0), -1)
	check_eq(glints.others.size(), Glints3D.HEAT_OTHERS, "no more than so many at once")
	for o: Glints3D.Hot in glints.others:
		o.metal.ticks = Config.HAMMER_FROM_TICKS
		o.metal.blow = Hammer.Blow.HIT
	var was: float = INF
	for i: int in Config.HAMMER_REST_TICKS - 2:
		glints.cool(FRAME)
		check(glints.others.is_empty() or glints.others[0].lamp.light_energy <= was, "struck: less and less")
		was = glints.others[0].lamp.light_energy if not glints.others.is_empty() else 0.0
	glints.cool(0.2)
	check(glints.others.is_empty(), "and over")
	glints.light_up(anvil, 0)
	check(glints.others.size() == 1, "the lamps are free again")
	glints.cool(2.0)


## The view asks for it every frame: the lamp stands over the anvil that is open in the game's own window, and goes out with it.
func _check_picture() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--no-village"]))
	add_node(main)
	await await_frames(2)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(2)
	check(View3D.live == view and not view.glints.ember.visible, "setup: drawn, nothing hot")
	var panel: CraftingPanel = main.hud.crafting
	panel.station = _at(Crafting.ANVIL, Rect2i(Aim.feet_cell(main.player.sim_position) + Vector2i(1, 0), Vector2i(2, 1)))
	_hot(panel)
	view.glints.heat(panel, 0.0)
	var due: Vector3 = view.glints.ember.position
	view.glints.ember.position = Vector3.ZERO
	view._process(FRAME)
	check(view.glints.ember.visible and view.glints.ember.position == due, "the open anvil is lit")
	panel.hammer = null
	panel.station = null
	for i: int in 20:
		view._process(FRAME)
	check(not view.glints.ember.visible, "closed: dark again")
	var told: Array[float] = []
	Feel._live.glow = func(_feet: Vector2, _up: float, _tint: Color, _size: float, _sec: float, cap: float) -> void: told.append(cap)
	main.player.inventory.add(&"wild_healing", 2)
	panel.hammer = Brew.new(Crafting.recipe(&"potion_healing_common"))
	var pot: Brew = panel.hammer
	pot.ticks = Config.HAMMER_FROM_TICKS
	panel.station = _at(Crafting.ALCHEMY, Rect2i(Aim.feet_cell(main.player.sim_position) + Vector2i(1, 0), Vector2i(3, 1)))
	main._stir(pot)
	var theirs: Arena.Burst = Arena.Burst.new()
	theirs.kind = Arena.BurstKind.WORKED
	theirs.pos = main.player.sim_position
	theirs.radius = float(BenchWork.Did.STIRRED)
	BenchWork.show(main.player, theirs)
	check_eq(told, [Feel.STIR_MOST, Feel.STIR_MOST] as Array[float], "his own and a friend's: no brighter than that")
	# A friend's anvil beside him, hot, then struck in time.
	panel.hammer = null
	panel.station = null
	theirs.radius = float(BenchWork.Did.HEATED)
	theirs.aim = BenchWork.HEARD.find(&"")
	BenchWork.show(main.player, theirs)
	for i: int in 30:
		view._process(FRAME)
	var hot: Glints3D.Hot = view.glints.others[0] if view.glints.others.size() == 1 else null
	check(hot != null and hot.lamp.visible and not view.glints.ember.visible and hot.foot == theirs.pos, "a friend's metal is lit")
	theirs.radius = float(BenchWork.Did.STRUCK)
	BenchWork.show(main.player, theirs)
	check(hot != null and hot.metal.blow == Hammer.Blow.HIT, "struck: it fades")
	for i: int in 60:
		view._process(FRAME)
	check(view.glints.others.is_empty(), "and is out")
	main.get_parent().remove_child(main)
	main.free()
	Combat.look_from(null)
	MapCam.asked = false


static func _at(kind: StringName, rect: Rect2i) -> Crafting.StationAt:
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = kind
	at.rect = rect
	return at


static func _hot(panel: CraftingPanel) -> Hammer:
	panel.hammer = Hammer.new(Crafting.recipe(&"repair_sword_t1"), ItemStack.new(&"sword_t1", 1, 0))
	panel.hammer.ticks = Config.HAMMER_FROM_TICKS
	return panel.hammer
