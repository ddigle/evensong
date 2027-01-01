extends "res://tests/base_test.gd"
## Arrows that stay where they stopped (Stuck3D, view only; docs/design/combat.md "박힌 화살"): in what one stays and in what not, on which side of it, how
## it stands in the ground, how long and how many, and that the arena has nothing of it.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

const FRAME: float = 1.0 / 60.0
const HERE: Vector2i = Vector2i(20, 15)

var _a: Arena
var _p: Player
var _s: Stuck3D
var _none: Array[Player] = []


func run() -> Array[String]:
	_check_walls()
	_check_ground()
	_check_standing()
	_check_not()
	_check_foes()
	_check_between()
	_check_many()
	_check_guest()
	_check_under()
	_check_stops()
	_check_light_edge()
	_check_fine()
	_check_all_that_flies()
	return failures


## An open floor with walls round it, an archer in its middle.
func _setup() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 30))
	for i: int in 40:
		for c: Vector2i in [Vector2i(i, 8), Vector2i(i, 22), Vector2i(13, mini(i, 29)), Vector2i(27, mini(i, 29))] as Array[Vector2i]:
			C.wall(d, c)
	_a = K.kind_arena(d)
	_p = Player.new()
	_p.setup(d, "archer", C.feet(HERE))
	add_node(_p)
	_s = add_node(Stuck3D.new()) as Stuck3D
	_s.setup(d, Ground3D.new())
	_s.follow(_a, null, FRAME)


## One arrow along `way`, flown till it stops.
func _shoot(way: Vector2, item: StringName = &"bow") -> void:
	_a.player_attack(_p, item, Combat.aim_code(way))
	for t: int in 200:
		_s.follow(_a, null, FRAME)
		if _a.shots.is_empty():
			break
		_a.step(_none)
	_s.follow(_a, null, FRAME)


func _place(i: int) -> Vector2:
	return Ground3D.px_of(_s.arrows[i].place.origin)


func _check_walls() -> void:
	_setup()
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN] as Array[Vector2]:
		_s.arrows.clear()
		_shoot(way)
		if not check(_s.arrows.size() == 1 and _s.visible and _s.multimesh.visible_instance_count == 1, "%s: one stands in the wall" % way):
			continue
		var s: Stuck3D.Arrow = _s.arrows[0]
		check(s.cell != Stuck3D.NONE and Combat.blocks_line(_a.data, s.cell) and not s.foes and absf(s.high - Config.SHOT_DRAW_LIFT_PX) <= 2.0, "%s: as high as it flew (%s)" % [way, s.cell])
		check((s.at - _p.sim_position).normalized().dot(way) > 0.98, "%s: on that side" % way)
		check(Aim.cell_of(s.at) == s.cell and Aim.cell_of(s.at - way * 1.5) != s.cell, "%s: at the wall's edge (%s)" % [way, s.at])
		if way.x != 0.0:
			check((_place(0).x - s.at.x) * way.x < 0.0, "%s: its middle before the wall" % way)
		check(is_equal_approx(_s.arrows[0].look.r, ShotArt.column_of(way)), "%s: it lies as it flew" % way)
		_a.data.set_value(WorldData.Layer.WALL, s.cell, 0)
		_a.data.set_value(WorldData.Layer.WALL, s.cell + Vector2i.UP, 0)  # whose face it may be
		_s.follow(_a, null, FRAME)
		check(_s.arrows.is_empty() and not _s.visible, "%s: the wall mined, it is gone" % way)
	# A trunk is thinner than its tile: it stands in the trunk, not beside it.
	_setup()
	var tree: Vector2i = HERE + Vector2i(4, 0)
	_a.data.set_value(WorldData.Layer.PLACEABLE, tree, WorldData.PLACEABLE_TREE)
	_shoot(Vector2(1.0, -0.06))
	check(_s.arrows.size() == 1 and _s.arrows[0].cell == tree and absf(_s.arrows[0].at.x - (tree.x + 0.5) * Config.TILE) <= Stuck3D.TRUNK + 0.5, "in a tree's trunk")


func _check_ground() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 40))
	for i: int in 8:
		_setup()
		_a = K.kind_arena(d)
		_p.setup(d, "archer", C.feet(Vector2i(30, 20)))
		_s.setup(d, Ground3D.new())
		_s.follow(_a, null, FRAME)
		var way: Vector2 = Vector2.from_angle(TAU * i / 8.0)
		_shoot(way)
		if not check(_s.arrows.size() == 1 and _s.arrows[0].cell == Stuck3D.NONE, "%s: its way over, it stands in the ground" % way):
			continue
		var s: Stuck3D.Arrow = _s.arrows[0]
		check(s.at.distance_to(Combat.body_point(_p.sim_position)) > Combat.attack_for(&"bow").reach, "%s: where its way was over" % way)
		_s.follow(_a, null, Stuck3D.FALLS)
		var column: int = roundi(_s.arrows[0].look.r - Stuck3D.STANDS)
		check(column >= 0 and column < ShotArt.DIRS and column == posmod(roundi(Stuck3D.lies(s, 1.0) / TAU * ShotArt.DIRS), ShotArt.DIRS), "%s: with the ground's picture, that it fell to (%d)" % [way, column])
		check(sin(TAU * column / ShotArt.DIRS) > 0.5, "%s: it points down (column %d)" % [way, column])
		check(signf(roundf(way.x)) * cos(TAU * column / ShotArt.DIRS) >= -0.01 and (absf(way.x) < 0.1 or cos(TAU * column / ShotArt.DIRS) * way.x > 0.0), "%s: and on the way it came" % way)


## Its own picture for the ground, whichever way it points: whole within its cell, on the slope its fall ends at, never upright.
func _check_standing() -> void:
	var im: Image = Stuck3D.standing().get_image()
	var side: int = int(Stuck3D.SIDE)
	for k: int in ShotArt.DIRS:
		var points: Vector2 = Stuck3D._leans(Vector2.from_angle(TAU * k / ShotArt.DIRS))
		var foot: Vector2i = Vector2i.ONE * (side / 2) + Vector2i((Vector2.from_angle(TAU * k / ShotArt.DIRS) * Stuck3D.BACK).round())
		var up: Vector2i = foot - Vector2i((points / maxf(absf(points.x), absf(points.y)) * 6.0).round())
		check(absf(points.x) > 0.4 and Stuck3D._leans(points).is_equal_approx(points), "column %d: it leans, and by as much when asked again" % k)
		for row: int in 2:
			var feathers: int = 0
			var cut: bool = false
			for y: int in side:
				for x: int in side:
					var c: Color = im.get_pixel(k * side + x, row * side + y)
					if c.a < 1.0:
						continue
					cut = cut or mini(x, y) == 0 or maxi(x, y) == side - 1
					if c in (Stuck3D.FEATHERS_FOE if row == 1 else Stuck3D.FEATHERS):
						feathers += 1
			check(not cut and feathers == 12, "column %d, row %d: three pairs of barbs, whole in its cell (%d)" % [k, row, feathers])
			for at: Vector2i in [foot, up] as Array[Vector2i]:
				check(im.get_pixel(k * side + at.x, row * side + at.y).is_equal_approx(Stuck3D.WOOD[0]), "column %d, row %d: its shaft at %s" % [k, row, at])


## What it hit has it no more, nor what no arrow stands in; a bolt of light leaves nothing.
func _check_not() -> void:
	_setup()
	var h: HereticSim = _a.spawn_heretic(C.feet(HERE + Vector2i(4, 0)))
	_shoot(Vector2.RIGHT)
	check(h.hp < Config.HERETIC_HP and _s.arrows.is_empty(), "not in whom it hit")
	_a.heretics.clear()
	_shoot(Vector2.RIGHT, &"holy_light")
	check(_s.arrows.is_empty(), "no bolt of light")
	_a.data.set_value(WorldData.Layer.PLACEABLE, HERE + Vector2i(4, 0), WorldData.PLACEABLE_WORKBENCH)
	_shoot(Vector2.RIGHT)
	check(_s.arrows.is_empty(), "not over a workbench")
	for why: String in ["shrine", "bulwark", "light", "player", "creature", "quiet", ""]:
		_s.ended(_p.sim_position, Vector2.RIGHT, why, true)
	check(_s.arrows.is_empty(), "nor by anything else")
	_a.data.set_value(WorldData.Layer.PLACEABLE, HERE, WorldData.PLACEABLE_VILLAGE_WATER)
	_s.ended(Vector2(HERE) * Config.TILE + Vector2(2, 8), Vector2.RIGHT, "spent", false)
	check(_s.arrows.is_empty(), "nor in water")


## A crossbow's: the same, darker, and its own picture, turned.
func _check_foes() -> void:
	_setup()
	var b: BossFight.Bolt = BossFight.Bolt.new()
	b.id = _a.next_id
	b.pos = Combat.body_point(_p.sim_position)
	b.dir = Vector2.RIGHT
	b.speed = 170.0
	b.left = 400
	_a.bolts.append(b)
	for t: int in 200:
		_s.follow(_a, null, FRAME)
		if _a.bolts.is_empty():
			break
		_a.step(_none)
	_s.follow(_a, null, FRAME)
	if check(_s.arrows.size() == 1 and _s.arrows[0].foes, "a crossbow's bolt stays in the wall too (%s)" % b.stopped_by):
		var its: Color = _s.arrows[0].look
		check(its.r == Stuck3D.ENEMY and its.b == Stuck3D.FOES and Stuck3D.FOES < Stuck3D.MINE and Stuck3D.MINE < 1.0, "darker than the player's, and both than what flies")
	_setup()
	_s.ended(_p.sim_position, Vector2.DOWN, "spent", true)
	_s.follow(_a, null, Stuck3D.FALLS + FRAME)  # past it, or it still falls by a rounding
	if check(_s.arrows.size() == 1, "and in the ground"):
		check(roundi(_s.arrows[0].look.r - Stuck3D.STANDS) / ShotArt.DIRS == 1, "with the red feathers")


## Through a camera of whole dots (MapCam.dotted) it draws what flies as well, each its cell of the fine sheet and none turned, and CombatView does not.
func _check_fine() -> void:
	var was: MapCam = MapCam.now
	MapCam.now = MapCam.MA
	_setup()
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var entities: Node2D = Node2D.new()
	root.add_child(entities)
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(_a, entities)
	_a.player_attack(_p, &"bow", Combat.aim_code(Vector2.RIGHT))
	_a.player_attack(_p, &"holy_light", Combat.aim_code(Vector2.RIGHT))
	var b: BossFight.Bolt = BossFight.Bolt.new()
	b.id = _a.next_id
	_a.next_id += 1
	b.pos = _p.sim_position + Vector2(0, 60)
	b.dir = Vector2.LEFT
	b.speed = 170.0
	b.left = 400
	_a.bolts.append(b)
	view.sync([_p] as Array[Player])
	_s.follow(_a, null, FRAME, view)
	if check(_a.shots.size() == 2 and _s.flying.size() == 3 and _s.visible, "the arrow, the light and the crossbow's (%d, of %d his)" % [_s.flying.size(), _a.shots.size()]):
		var foe: Stuck3D.Arrow = _s.flying[0]
		var own: Stuck3D.Arrow = _s.flying[1]
		check(roundi(own.look.r) == ShotArt.column_of(Vector2.RIGHT) and roundi(foe.look.r - Stuck3D.ENEMY) == ShotArt.column_of(Vector2.LEFT), "each on its way, the foe's first")
		check(own.trail == Stuck3D.Trail.NONE and foe.trail == Stuck3D.Trail.NONE and foe.place.basis.is_equal_approx(own.place.basis), "nothing behind them, and neither turned")
		check(foe.place.origin.is_equal_approx(_s._ground.at(b.pos, Config.SHOT_DRAW_LIFT_PX / MapCam.now.rise)), "over where it is (%s)" % foe.place.origin)
		check(_s.material_override == Stuck3D._fine and _s._air.multimesh.visible_instance_count == 3 and _s.multimesh.visible_instance_count == 0, "in the air, none standing")
	for s: Arena.Shot in _a.shots:
		check(not (view.shots[s.id].get_node(^"Sprite") as Sprite2D).visible, "drawn once (kind %d)" % s.kind)
	check(view.kinds_view != null and not (view.kinds_view.bolts[b.id].get_node(^"Sprite") as Sprite2D).visible, "the crossbow's too")
	_a.bolts.clear()
	_check_charmed(view)
	_shoot(Vector2.RIGHT)
	check(_s.flying.is_empty() and _s.arrows.any(func(s: Stuck3D.Arrow) -> bool: return s.cell != Stuck3D.NONE), "over, it stands in the wall")
	_s.arrows.clear()
	_s.ended(_p.sim_position, Vector2.LEFT, "spent", true)
	_s.follow(_a, null, Stuck3D.FALLS + FRAME)  # past it, or it still falls by a rounding
	var its: Stuck3D.Arrow = _s.arrows[0]
	check(roundi(its.look.r - Stuck3D.STANDS) / ShotArt.DIRS == 1 and its.look.b == Stuck3D.FOES, "a crossbow's in the ground")
	MapCam.now = was
	_a.player_attack(_p, &"bow", Combat.aim_code(Vector2.RIGHT))
	view.sync([_p] as Array[Player])
	_s.follow(_a, null, FRAME, view)
	check(_a.shots.size() == 1 and _s.flying.is_empty() and _s.material_override == null and _s._air.multimesh.visible_instance_count == 0, "through any other camera it draws none that flies")
	check((view.shots[_a.shots[0].id].get_node(^"Sprite") as Sprite2D).visible, "but the card there was")
	view.clear()


## What a weapon with an element on it lets go: an arrow has a wisp behind it then, the light its own tail, and which element it is the shader is told, in the
## colours of its sparks. What was in the air is over.
func _check_charmed(view: CombatView) -> void:
	_a.shots.clear()
	for row: Array in [[&"bow_t1", 0, Stuck3D.Trail.NONE], [&"bow_t1_fire", 1, Stuck3D.Trail.WISP], [&"bow_t2_earth", 3, Stuck3D.Trail.WISP], [&"holy_light_t1", 0, Stuck3D.Trail.LIGHT],
			[&"holy_light_t1_ice", 2, Stuck3D.Trail.LIGHT]] as Array[Array]:
		var id: StringName = row[0]
		_a.player_attack(_p, id, Combat.aim_code(Vector2.RIGHT))
		_a.step(_none)
		_s.follow(_a, null, FRAME, view)
		if not check(_s.flying.size() == 1, "%s: it flies (%d)" % [id, _s.flying.size()]):
			return
		var one: Stuck3D.Arrow = _s.flying[0]
		check_eq([one.trail, roundi(one.look.a)], [row[2], row[2] + Stuck3D.CHARMED * row[1]], "%s: what is behind it" % id)
		check(one.trail == Stuck3D.Trail.NONE or one.flown > 0.0 and is_equal_approx(one.angle, Ground3D.lies_at(Vector2.RIGHT)), "%s: along its way" % id)
		_a.shots[0].pierce = true
		_s.follow(_a, null, FRAME, view)
		check_eq(roundi(_s.flying[0].look.a) / Stuck3D.CHARMED, 0, "%s: a piercing one has its own fire alone" % id)
		_a.shots.clear()
	view.sync([_p] as Array[Player])
	var code: String = (load("res://view3d/fine_tail.gdshaderinc") as ShaderInclude).code
	var its: PackedStringArray = []
	for c: Color in Feel.SPARK_ELEMENT:
		its.append("vec3(%.3f, %.3f, %.3f)" % [c.r, c.g, c.b])
	var at: PackedInt32Array = [code.find("CHARMS[9]")]
	for c: String in its:
		at.append(code.find(c, at[-1]))
		check(at[-1] > at[-2], "the sparks' colours, in the elements' order (%s)" % c)
	check(Stuck3D.Trail.WISP < Stuck3D.CHARMED, "both fit in the one number")


## The piercing arrow, the holy light, the bottles and what falls out of the sky: each by its own cells of the fine sheet, over the place the rules have it at,
## with what it leaves behind it; and none of them on a card as well.
func _check_all_that_flies() -> void:
	var was: MapCam = MapCam.now
	for look: MapCam in [MapCam.MA, MapCam.OLD] as Array[MapCam]:
		MapCam.now = look
		_setup()
		var root: Node2D = add_node(Node2D.new()) as Node2D
		var entities: Node2D = Node2D.new()
		root.add_child(entities)
		var view: CombatView = CombatView.new()
		root.add_child(view)
		view.setup(_a, entities)
		var one: Array[Player] = [_p]
		_a.player_attack(_p, &"bow", Combat.aim_code(Vector2.DOWN))
		_a.shots[0].pierce = true
		_a.player_attack(_p, &"holy_light", Combat.aim_code(Vector2.LEFT))
		for i: int in 5:
			_a.step(_none)
		_a.throw_potion(_p, &"potion_poison", 0, _p.sim_position + Vector2(60, 0))
		_a.throw_potion(_p, &"torch", 0, _p.sim_position + Vector2(60, 0))
		var bomb: Arena.Flask = Arena.Flask.new()
		bomb.id = 9001
		bomb.item = &"firebomb"
		bomb.origin = _p.sim_position + Vector2(0, -60)
		bomb.pos = bomb.origin + Vector2(Stuck3D.BURN_STEP_PX * 3.5, 0)
		bomb.target = bomb.origin + Vector2(Stuck3D.BURN_STEP_PX * 7.0, 0)
		_a.bombs.append(bomb)
		var spit: BossFight.Bolt = BossFight.Bolt.new()
		spit.id = 9002
		spit.dir = Vector2.LEFT
		spit.origin = _p.sim_position + Vector2(80, 0)
		spit.pos = spit.origin + Vector2(-Stuck3D.SPIT_STEP_PX * 2.5, 0)
		_a.spits.append(spit)
		var rain: Arena.Strike = _a.add_strike(Arena.StrikeKind.ARROWS, _p.sim_position + Vector2(40, 40), 32.0, Config.SKILL_FALL_TICKS, 1, 0, 0)
		var rocks: Arena.Strike = _a.add_strike(Arena.StrikeKind.ROCKS, _p.sim_position + Vector2(-40, 40), 28.0, Config.SKILL_FALL_TICKS / 2, 1, 0, 0)
		var later: Arena.Strike = _a.add_strike(Arena.StrikeKind.ROCKS, _p.sim_position, 28.0, Config.SKILL_FALL_TICKS + 1, 1, 0, 0)
		view.sync(one)
		_s.follow(_a, null, FRAME, view)
		var cards: Array[bool] = []
		for id: int in view.shots:
			cards.append((view.shots[id].get_node(^"Sprite") as Sprite2D).visible)
		for f: Arena.Flask in _a.flasks:
			if f.item == &"potion_poison":
				cards.append((view.flasks[f.id].get_node(^"Sprite") as Sprite2D).visible)
			else:
				check((view.flasks[f.id].get_node(^"Sprite") as Sprite2D).visible, "what is no potion keeps its item's picture")
		var glows: Sprite2D = view.kinds_view.bombs[9001].get_node_or_null(^"Glow") as Sprite2D
		check(glows == null or glows.visible == (look == MapCam.OLD), "nor its flame twice")
		cards.append((view.kinds_view.spits[9002].get_node(^"Sprite") as Sprite2D).visible)
		cards.append_array([(view.kinds_view.bombs[9001].get_node(^"Sprite") as Sprite2D).visible, view.strike_falls[rain.id].visible, view.strike_falls[rocks.id].visible])
		check_eq(cards, [look == MapCam.OLD, look == MapCam.OLD, look == MapCam.OLD, look == MapCam.OLD, look == MapCam.OLD, look == MapCam.OLD, look == MapCam.OLD], "each drawn once")
		check(not view.strike_falls[later.id].visible, "and nothing before it falls")
		if look == MapCam.OLD:
			check(_s.flying.is_empty(), "none of them here")
			view.clear()
			continue
		var seen: Dictionary[int, Stuck3D.Arrow] = {}  # by the first of its kind's cells
		var count: Dictionary[int, int] = {}
		for s: Stuck3D.Arrow in _s.flying:
			var first: int = 0
			for from: int in [Stuck3D.FLASKS, Stuck3D.BOMBS, Stuck3D.LIGHTS, Stuck3D.ROCKS, Stuck3D.SPITS] as Array[int]:
				if s.picture >= from:
					first = from
			if first == 0 and s.trail == Stuck3D.Trail.RAIN:
				first = -1
			count[first] = count.get(first, 0) + 1
			seen[first] = s
			check(s.look.is_equal_approx(Color(s.picture, s.flown, s.angle, float(s.trail))), "the shader is told (%s)" % s.look)
		check_eq(count, {0: 1, Stuck3D.LIGHTS: 1, Stuck3D.FLASKS: 1, Stuck3D.BOMBS: 1, -1: CombatView.STRIKE_SHAPES, Stuck3D.ROCKS: CombatView.STRIKE_SHAPES, Stuck3D.SPITS: 1}, "one of each, and what a strike brings")
		if count.size() < 7:
			continue
		var up: float = 1.0 / look.rise
		var arrow: Arena.Shot = _a.shots[0]
		check(roundi(seen[0].picture) == ShotArt.column_of(Vector2.DOWN) and seen[0].trail == Stuck3D.Trail.FLAME and seen[0].at == arrow.pos, "the piercing arrow burns")
		check(is_equal_approx(seen[0].angle, Ground3D.lies_at(Vector2.DOWN)) and seen[0].flown > 0.0
			and is_equal_approx(seen[0].flown, Ground3D.on_screen(look.in_picture(arrow.pos - arrow.origin)).length() * MapCam.DOTS_PX), "as far as it is seen to have come (%s)" % seen[0].flown)
		check(seen[Stuck3D.LIGHTS].trail == Stuck3D.Trail.LIGHT and seen[Stuck3D.LIGHTS].picture < Stuck3D.LIGHTS + Stuck3D.LIGHT_FRAMES, "the light's")
		check_eq(int(seen[Stuck3D.FLASKS].picture - Stuck3D.FLASKS) / ShotArt.FLASK_FRAMES, Potions.Effect.POISON, "the poison's bottle")
		check(int(seen[Stuck3D.BOMBS].picture) == Stuck3D.BOMBS + 3 and seen[Stuck3D.BOMBS].place.origin.is_equal_approx(_s._ground.at(bomb.pos, CombatView.flask_lift(0.5) * up)), "the fire's, at the top of its way")
		var slime: Stuck3D.Arrow = seen[Stuck3D.SPITS]
		check(int(slime.picture) == Stuck3D.SPITS + 2 and slime.trail == Stuck3D.Trail.SLIME and slime.at == spit.pos and is_equal_approx(slime.angle, Ground3D.lies_at(Vector2.LEFT)), "what the root spat, and its slime behind it")
		for s: Stuck3D.Arrow in _s.flying:
			if s.trail == Stuck3D.Trail.RAIN:
				check(s.at.distance_to(rain.pos) <= rain.radius and s.high >= CombatView.fall_offset(rain.left()) and int(s.picture) == ShotArt.DIRS / 4, "straight down into the circle")
			elif s.trail == Stuck3D.Trail.ROCK:
				check(s.at.distance_to(rocks.pos) <= rocks.radius and s.high > Stuck3D.ROCK_HALF and s.picture < Stuck3D.ROCKS + Stuck3D.ROCK_SHAPES * Stuck3D.ROCK_TURNS, "and the rocks into theirs")
		rain.age = rain.delay
		rocks.age = rocks.delay
		_s.follow(_a, null, FRAME, view)
		for s: Stuck3D.Arrow in _s.flying:
			if s.trail == Stuck3D.Trail.RAIN or s.trail == Stuck3D.Trail.ROCK:
				check_eq(s.high, Stuck3D.ARROW_HALF if s.trail == Stuck3D.Trail.RAIN else Stuck3D.ROCK_HALF, "all on the ground at once")
		view.clear()
		for i: int in Stuck3D.FLYING:
			_a.add_strike(Arena.StrikeKind.ROCKS, _p.sim_position, 28.0, 2, 1, 0, 0)
		_s.follow(_a, null, FRAME)
		check(_s.flying.size() == Stuck3D.FLYING and _s.flying[0] != null, "no more than there is room for")
	MapCam.now = was


## On a screen of more frames than ticks: between two of them what flies is on its way from the one to the other, where its tail begins too; where the tick has it when it is
## first seen, when nothing goes on, on a guest's machine (his are where they are in every frame) and on another map.
func _check_between() -> void:
	var was: MapCam = MapCam.now
	MapCam.now = MapCam.MA
	_setup()
	_a.player_attack(_p, &"holy_light", Combat.aim_code(Vector2.RIGHT))
	while _a.shots.is_empty() or _a.shots[0].pos == _a.shots[0].origin:
		_a.step(_none)
	var s: Arena.Shot = _a.shots[0]
	var first: Vector2 = s.pos
	TickWay.part = 0.5
	_s.follow(_a, null, FRAME)
	check_eq(_s.flying[0].at, first, "first seen: where it is")
	_a.step(_none)
	var step: Vector2 = s.pos - first
	check(step.x > 1.0, "setup: it flies on (%s)" % step)
	for part: float in [0.0, 0.5, 1.0] as Array[float]:
		TickWay.part = part
		_next_tick(1 if part == 0.0 else 0)
		_s.follow(_a, null, FRAME)
		var one: Stuck3D.Arrow = _s.flying[0]
		check(one.at.is_equal_approx(first + step * part), "%.1f of the way to the next tick's place (%s)" % [part, one.at - first])
		check(is_equal_approx(one.flown, Ground3D.on_screen(MapCam.now.in_picture(one.at - s.origin)).length() * MapCam.DOTS_PX), "and its tail begins in the hand")
	_a.step(_none)
	_a.step(_none)
	TickWay.part = 0.0
	_next_tick(2)
	_s.follow(_a, null, FRAME)
	check(_s.flying[0].at.is_equal_approx(first + step * 2.0), "two ticks in a frame: from the last of them (%s)" % (_s.flying[0].at - first))
	_next_tick(1)
	_s.follow(_a, null, FRAME)
	check(_s.flying[0].at.is_equal_approx(s.pos), "a tick in which nothing goes on: it stands")
	_a.step(_none)
	_a.casts.mirror = true
	_next_tick(1)
	_s.follow(_a, null, FRAME)
	check_eq(_s.flying[0].at, s.pos, "a guest's: where it is in this frame")
	_a.casts.mirror = false
	_a.step(_none)
	_s._arena = null
	_next_tick(1)
	_s.follow(_a, null, FRAME)
	check_eq(_s.flying[0].at, s.pos, "another map: nothing of the last one's")
	MapCam.now = was
	TickWay.part = -1.0


## The next follow() is `n` ticks after the last.
func _next_tick(n: int) -> void:
	for w: TickWay in _s._ways.values():
		w.tick = Engine.get_physics_frames() - n
		w._first = mini(w._first, w.tick)


func _check_many() -> void:
	_setup()
	var was: int = _a.next_id
	for i: int in Stuck3D.MOST + 5:
		_s.ended(_p.sim_position + Vector2(i, 0), Vector2.RIGHT, "spent", i % 2 == 0)
		_s.follow(_a, null, FRAME)
	check_eq(_s.arrows.size(), Stuck3D.MOST, "no more than so many")
	check_eq(_s.multimesh.visible_instance_count, Stuck3D.MOST, "all drawn at once")
	check(is_equal_approx(_s.arrows[0].from.x, _p.sim_position.x + 5), "the oldest went")
	var stay: float = Stuck3D.stay_of(_s.arrows[0])
	check(stay < Stuck3D.stays, "in the ground not as long as in a wall")
	_s.follow(_a, null, stay - Stuck3D.FADE)
	var last: Color = _s.arrows[0].look
	check(last.g < 1.0 and last.g > 0.0, "the last second it fades (%.2f)" % last.g)
	_s.follow(_a, null, Stuck3D.FADE + 1.0)
	check(_s.arrows.is_empty() and not _s.visible, "then they are gone, and nothing is drawn")
	check(_a.next_id == was and _a.shots.is_empty() and _a.bolts.is_empty(), "the arena has nothing of it")


## A guest is told of a shot's start and end as ever, and has the same of it: heard in time, heard late, and not at all before its range was over.
func _check_guest() -> void:
	var life: int = Combat.attack_for(&"bow").life_ticks()
	for how: String in ["in time", "late", "of itself"]:
		_setup()
		var nc: NetCombat = NetCombat.new()
		nc.reset(Config.MAP_DUNGEON, _a.data)
		nc.local_slot = 2
		var wall: float = 27.0 * Config.TILE
		var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
		e.kind = NetProtocol.ShotEvent.Kind.SPAWN
		e.id = 70
		e.item = &"bow"
		e.owner = 2
		e.tick = 900
		e.pos = Vector2(wall - 60.0 if how != "of itself" else 15.0 * Config.TILE, HERE.y * Config.TILE + 4.0)
		e.aim = Combat.aim_code(Vector2.RIGHT)
		_tell(nc, e)
		var step: float = Combat.attack_for(&"bow").speed / Config.NET_TICK_RATE
		var end: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
		end.kind = NetProtocol.ShotEvent.Kind.END
		end.id = 70
		end.tick = 900 + ceili(60.0 / step)
		end.pos = Vector2(wall + 1.0, e.pos.y)
		end.why = NetProtocol.SHOT_STOPS.find("wall")
		var hears: int = end.tick - 2 if how == "in time" else end.tick + 5
		for t: int in range(900, 900 + life + 4):
			if t == hears and how != "of itself":
				_tell(nc, end)
			nc.sample(t, 0.0)
			_s.follow(nc.arena, null, FRAME)
		if check(_s.arrows.size() == 1, "a guest's, its end heard %s: one stands" % how):
			var s: Stuck3D.Arrow = _s.arrows[0]
			if how == "of itself":
				check(s.cell == Stuck3D.NONE, "in the ground, its way over")
			else:
				check(s.cell.x == 27 and absf(s.at.x - wall) <= 1.0, "heard %s: at the wall's edge (%s)" % [how, s.at])
	# A crossbow's: by the guest's own flight of it, or by the host's word.
	for told: bool in [false, true]:
		_setup()
		var nc: NetCombat = NetCombat.new()
		nc.reset(Config.MAP_DUNGEON, _a.data)
		var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
		e.kind = NetProtocol.ShotEvent.Kind.FOE_BOLT
		e.sub = NetProtocol.FoeShot.BOLT
		e.id = 71
		e.tick = 900
		e.pos = Combat.body_point(C.feet(HERE))
		_tell(nc, e)
		for t: int in range(900, 1100):
			if told and t == 905:
				var end: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
				end.kind = NetProtocol.ShotEvent.Kind.FOE_BOLT_END
				end.id = 71
				end.tick = 906
				end.pos = e.pos + Vector2(12, 0)
				end.why = NetProtocol.FOE_BOLT_STOPS.find("player")
				_tell(nc, end)
			nc.sample(t, 0.0)
			_s.follow(nc.arena, null, FRAME)
		check(_s.arrows.is_empty() if told else _s.arrows.size() == 1 and _s.arrows[0].foes and _s.arrows[0].cell.x == 27,
			"a guest's crossbow bolt %s" % ("that hit somebody leaves nothing" if told else "stays in the wall"))


func _tell(nc: NetCombat, e: NetProtocol.ShotEvent) -> void:
	nc.on_shots(NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_DUNGEON, [e] as Array[NetProtocol.ShotEvent])))


## A wide dungeon's warnings are drawn after them and look through none of them.
func _check_under() -> void:
	var warn: DeepWarn = DeepWarn.new()
	check((warn.material_override as ShaderMaterial).render_priority > Stuck3D._look.render_priority and warn.under.render_priority > Stuck3D._look.render_priority
			and Stuck3D._look.shader.code.contains("depth_draw_never"), "a wide dungeon's warnings lie over them")
	warn.free()


## What flies as a shot stops: bits of the wall off an arrow, a few shards of a light that broke, fewer where its way was over; nothing in the ground.
func _check_stops() -> void:
	_setup()
	var bits: Debris3D = add_node(Debris3D.new()) as Debris3D
	bits.ground = _s._ground
	bits.ready_all()
	_s.debris = bits
	for row: Array in [[&"bow", true, Debris3D.CHIPS], [&"holy_light", true, Debris3D.SHARDS], [&"bow", false, 0], [&"holy_light", false, Debris3D.SHARDS_SPENT]]:
		var item: StringName = row[0]
		var walled: bool = row[1]
		if not walled:
			_a = K.kind_arena(C.open_world(Vector2i(90, 40)))
			_p.setup(_a.data, "archer", C.feet(Vector2i(45, 20)))
			_s.setup(_a.data, _s._ground)
			_s.follow(_a, null, FRAME)
		var had: Array[Node] = bits.get_children()
		_shoot(Vector2.RIGHT, item)
		var new: Array[Node] = bits.get_children().filter(func(n: Node) -> bool: return not had.has(n))
		var n: int = 0
		for p: Node in new:
			n += (p as GPUParticles3D).amount
		var most: int = row[2]
		check_eq(n, most, "%s, %s" % [item, "on a wall" if walled else "its way over"])
		for p: Node in new:
			check((p as GPUParticles3D).lifetime <= (0.3 if item == &"holy_light" else 0.4), "%s: soon gone" % item)
			if walled:
				check(absf(Ground3D.px_of((p as GPUParticles3D).position).x - 27.0 * Config.TILE) <= 1.0, "%s: at the wall's edge" % item)
	check(Debris3D.SHARDS <= 5 and Debris3D.SHARDS_SPENT < Debris3D.SHARDS, "few")
	var d: WorldData = C.open_world(Vector2i(10, 10))
	d.set_value(WorldData.Layer.WALL, Vector2i(3, 3), Walls.pack(Walls.KIND_STONE, 0))
	d.set_value(WorldData.Layer.WALL, Vector2i(6, 3), Walls.pack(Walls.KIND_ROCK, 0))
	d.set_value(WorldData.Layer.PLACEABLE, Vector2i(8, 3), WorldData.PLACEABLE_TREE)
	check(Debris3D.made_of(d, Vector2i(3, 3)) == Debris3D.BUILT and Debris3D.made_of(d, Vector2i(3, 4)) == Debris3D.BUILT and Debris3D.made_of(d, Vector2i(6, 4)) == Debris3D.ROCK
			and Debris3D.made_of(d, Vector2i(8, 3)) == Debris3D.WOOD, "of what it went into, a wall's face too")


## A crossbow's bolt at the edge of the altar's light: shards along that edge, and nothing stands there.
func _check_light_edge() -> void:
	_setup()
	var bits: Debris3D = add_node(Debris3D.new()) as Debris3D
	bits.ground = _s._ground
	bits.ready_all()
	_s.debris = bits
	var middle: Vector2 = C.feet(HERE)
	_a.safe = SafeZone.new(middle, 60.0)
	for way: Vector2 in [Vector2.RIGHT, Vector2(0.6, 0.8)] as Array[Vector2]:
		bits._frame = -1
		var had: int = bits.get_child_count()
		var b: BossFight.Bolt = BossFight.Bolt.new()
		b.id = _a.next_id
		_a.next_id += 1
		b.pos = middle - way * 100.0
		b.dir = way
		b.speed = 170.0
		b.left = 400
		_a.bolts.append(b)
		for t: int in 60:
			_s.follow(_a, null, FRAME)
			_a._step_bolt(b, _none)
			if b.done:
				break
		_a.bolts.clear()
		_s.follow(_a, null, FRAME)
		if not check(b.stopped_by == "light" and _s.arrows.is_empty() and bits.get_child_count() == had + 2, "%s: the light stops it (%s)" % [way, b.stopped_by]):
			continue
		var p: GPUParticles3D = bits.get_child(-1) as GPUParticles3D
		check(p.amount * 2 <= 5 and absf(Ground3D.px_of(p.position).distance_to(middle) - 60.0) <= 2.0, "%s: at its edge" % way)
		var thrown: Vector3 = p.basis * Vector3.BACK
		check(absf(Vector2(thrown.x, thrown.z * Ground3D.A).normalized().dot(way)) < 0.05, "%s: along the edge, not back (%s)" % [way, thrown])
		var other: Vector3 = (bits.get_child(-2) as GPUParticles3D).basis * Vector3.BACK
		check(other.is_equal_approx(-thrown), "%s: to both sides" % way)
	check(Debris3D._along.initial_velocity_min > 1.0, "none of them stays where it began")
	bits._frame = -1
	var had: int = bits.get_child_count()
	var h: HereticSim = _a.spawn_heretic(middle, HereticSim.FLAGELLANT)
	for lit: bool in [false, true]:
		h.state = HereticSim.State.ATTACK
		h.state_ticks = h.telegraph() + 1
		h.attack_dir = Vector2.LEFT if lit else Vector2.RIGHT
		h.charge_px = 0.0
		h.pos = middle + Vector2(90.0, 0.0)
		for t: int in 200:
			_s.follow(_a, null, FRAME)
			if not h.charging():
				break
			_a._charge(h, _none)
			h.state_ticks += 1
			if h.charge_px >= 60.0 and not lit:
				_a._end_charge(h, false, _none)
		h.attack_dir = Vector2.DOWN  # as a guest's copy has it then
		_s.follow(_a, null, FRAME)
		check(not h.charging() and bits.get_child_count() == had + 2 * int(lit), "a charge that ended %s (%s)" % ["at the light goes to shards there" if lit else "of itself does not", h.pos])
	check(absf(Ground3D.px_of((bits.get_child(-1) as Node3D).position).distance_to(middle) - 60.0) <= 2.0, "at its edge too")
