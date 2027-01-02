extends "res://tests/base_test.gd"
## The hares of one morning in the farmer's field (world/field_hares.gd): when they are there, that there is room for them in every village with a farmer, that
## they keep off who walks and come to who stands still, and the farmer's word.

const PACE: float = Config.WALK_SPEED / Config.NET_TICK_RATE
const KINDS: Array[int] = [Village.Kind.RIVER, Village.Kind.OAK, Village.Kind.NEAR]

var _parent: Node2D
var _tick: int = FieldHares.FROM


func run() -> Array[String]:
	_check_when()
	_check_places()
	_check_him()
	_check_half_cells()
	_check_by_him()
	_check_alarm()
	await _check_main()
	return failures


func _surface(world_seed: int, kind: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(world_seed, Config.MAP_SIZE, kind as Village.Kind)
	d.progress = WorldProgress.new()
	return d


func _check_when() -> void:
	check(FieldHares.is_time(FieldHares.DAY, FieldHares.FROM) and FieldHares.is_time(FieldHares.DAY, FieldHares.UNTIL - 1), "that morning")
	check(not FieldHares.is_time(FieldHares.DAY, FieldHares.FROM - 1) and not FieldHares.is_time(FieldHares.DAY, FieldHares.UNTIL), "neither before the farmer is out nor at midday")
	check(not FieldHares.is_time(FieldHares.DAY - 1, FieldHares.FROM) and not FieldHares.is_time(FieldHares.DAY + 1, FieldHares.FROM), "on no other day")
	check(not FieldHares.field(_surface(1, Village.Kind.NONE)).is_finite(), "no village: no farmer's field")


func _check_places() -> void:
	for kind: int in KINDS:
		var fewest: int = 1000
		var short: int = 0
		var most_ms: float = 0.0
		for world_seed: int in range(1, 9):
			var d: WorldData = _surface(world_seed, kind)
			var from: int = Time.get_ticks_usec()
			var h: FieldHares = _morning(d)
			most_ms = maxf(most_ms, (Time.get_ticks_usec() - from) / 1000.0)
			fewest = mini(fewest, h.places.size())
			short += int(h.hares.size() != FieldHares.MANY)
			for a: FieldHares.Hare in h.hares:
				for b: FieldHares.Hare in h.hares:
					short += int(a != b and a.at().distance_to(b.at()) < 2.0 * Config.TILE)
			h.rest()
		check(short == 0 and fewest >= FieldHares.PLACES, "village %d: three of them, apart, in every world (%d places at the fewest)" % [kind, fewest])
		note("village %d: %d places at the fewest, the first tick %.1f ms at the most" % [kind, fewest, most_ms])


func _morning(d: WorldData) -> FieldHares:
	_parent = add_node(Node2D.new()) as Node2D
	_tick = FieldHares.FROM
	var h: FieldHares = FieldHares.new()
	h.step(_parent, d, FieldHares.DAY, _tick, Vector2.INF, false)
	return h


func _goes(h: FieldHares, d: WorldData, feet: Vector2, ticks: int, alarm: bool = false) -> int:
	var words: int = 0
	for i: int in ticks:
		_tick += 1
		h.step(_parent, d, FieldHares.DAY, _tick, feet, alarm)
		if h.has_word(FieldHares.DAY):
			h.tells(FieldHares.DAY)
			words += 1
	return words


## He walks up to each of them and they are off; he stands, and all three are by him soon, wherever in the field that is; he walks on, and they keep off again.
func _check_him() -> void:
	for kind: int in KINDS:
		for world_seed: int in [1, 2, 3] as Array[int]:
			var d: WorldData = _surface(world_seed, kind)
			var h: FieldHares = _morning(d)
			var label: String = "village %d, world %d" % [kind, world_seed]
			var feet: Vector2 = h.hares[0].at() + Vector2(0.0, 5.0 * Config.TILE)
			_goes(h, d, feet, 1)
			var got: int = 0
			for i: int in 600:
				var to: Vector2 = h.hares[0].at()
				feet = feet.move_toward(to, PACE)
				_goes(h, d, feet, 1)
				got += int(feet.distance_to(h.hares[0].at()) < 12.0)
			check(got <= (150 if kind == Village.Kind.NEAR else 75), "%s: ten seconds he walks after it, and is at it for %d ticks" % [label, got])
			note("%s: ten seconds after one, at it for %d ticks" % [label, got])
			feet = _open_by(d, h)
			_goes(h, d, feet, 60)  # he stands somewhere in the field
			check(not h.by_him(), "%s: they take their time" % label)
			var took: int = 0
			var words: int = 0
			while not h.by_him() and took < 1200:
				words += _goes(h, d, feet, 1)
				took += 1
			check(h.by_him() and words == 1, "%s: all three sit by him (%d ticks, %d words)" % [label, took + 60, words])
			check(h.hares.all(func(a: FieldHares.Hare) -> bool: return a.at().distance_to(feet) <= FieldHares.BY_PX + 1.0), "%s: near enough to stroke" % label)
			note("%s: %.1f s till all three are by him" % [label, (took + 60) / 60.0])
			for i: int in 60:
				feet.x += PACE
				words += _goes(h, d, feet, 1)
			check(not h.by_him(), "%s: he walks on, and they are off" % label)
			_goes(h, d, feet, 1200)
			check_eq(words + _goes(h, d, feet, 1), 1, "%s: one word a day" % label)
			h.rest()


## Where a house or a fence leaves half a cell free he can stand, and they come to him there as well, if on his open side.
func _check_half_cells() -> void:
	for kind: int in KINDS:
		var d: WorldData = _surface(1, kind)
		var h: FieldHares = _morning(d)
		var tried: int = 0
		var came: int = 0
		var at: Vector2i = Aim.feet_cell(FieldHares.field(d))
		for y: int in range(-5, 6):
			for x: int in range(-5, 6):
				var feet: Vector2 = Vector2.INF
				for n: int in 16:
					var p: Vector2 = Vector2((at + Vector2i(x, y)) * Config.TILE) + Vector2(2 + 4 * (n % 4), 3 + 4 * (n / 4))
					if not LostHare._is_open(d, Aim.feet_cell(p)) and Movement.can_stand(d, p):
						feet = p
				if not feet.is_finite() or tried >= 12:
					continue
				tried += 1
				_goes_quiet(h, d, feet + Vector2(0.01, 0.0), 1)
				_goes_quiet(h, d, feet, 1200)
				came += int(h.by_him())
				if not h.by_him():
					note("village %d: not at %s, %s by him" % [kind, feet - Vector2(at * Config.TILE), h.hares.map(func(a: FieldHares.Hare) -> bool: return a.comes)])
		check(came * 10 >= tried * 8, "village %d: they come to one on a half shut cell (%d of %d)" % [kind, came, tried])
		note("village %d: on half shut cells they came %d times of %d" % [kind, came, tried])
		h.rest()


## All three by him: F is for the one he looks at; what is built where one sits moves it; and the word is his till it is said.
func _check_by_him() -> void:
	var d: WorldData = _surface(1, Village.Kind.RIVER)
	var h: FieldHares = _morning(d)
	var feet: Vector2 = _open_by(d, h)
	for i: int in 1200:
		_tick += 1
		h.step(_parent, d, FieldHares.DAY, _tick, feet, false)
	if not check(h.by_him() and h.has_word(FieldHares.DAY), "they sit by him, and the farmer has a word"):
		return
	for a: FieldHares.Hare in h.hares:
		a.put(feet + Vector2.from_angle(0.7 * a.n) * FieldHares.BY_PX)  # side by side: each is in F's reach whichever he looks at
	for a: FieldHares.Hare in h.hares:
		check_eq(h.stroked(feet, feet.direction_to(a.at())), a, "F is for number %d, whom he looks at" % a.n)
	h.rest()
	_goes_quiet(h, d, feet + Vector2(0.01, 0.0), 1)
	_goes_quiet(h, d, feet, 1200)
	check(h.by_him() and h.has_word(FieldHares.DAY), "down and up again before it was said: he has it still")
	h.tells(FieldHares.DAY)
	check(not h.has_word(FieldHares.DAY), "once said, no more today")
	var one: FieldHares.Hare = h.hares[1]
	var cell: Vector2i = Aim.feet_cell(one.at())
	if cell != Aim.feet_cell(feet):
		d.set_value(WorldData.Layer.WALL, cell, 1)
		_goes_quiet(h, d, feet, LostHare.LOOK_TICKS + 1)
		check(LostHare._is_open(d, Aim.feet_cell(one.at())), "a wall built where one sat: it is not in it")
	h.rest()


func _goes_quiet(h: FieldHares, d: WorldData, feet: Vector2, ticks: int) -> void:
	for i: int in ticks:
		_tick += 1
		h.step(_parent, d, FieldHares.DAY, mini(_tick, FieldHares.UNTIL - 1), feet, false)


## A place in the field one stands on with room about it.
func _open_by(d: WorldData, h: FieldHares) -> Vector2:
	for p: Vector2 in h.places:
		if DungeonGen.STEPS.all(func(s: Vector2i) -> bool: return h.places.has(p + Vector2(s * Config.TILE))):
			return p
	return h.places[0]


func _check_alarm() -> void:
	var d: WorldData = _surface(1, Village.Kind.RIVER)
	var h: FieldHares = _morning(d)
	var feet: Vector2 = h.hares[0].at() + Vector2(0.0, 30.0 * Config.TILE)
	_goes(h, d, feet, 60, true)
	check_eq(h.hares.size(), FieldHares.MANY, "a fight far from the field is none of theirs")
	feet = h.hares[0].at() + Vector2(0.0, 5.0 * Config.TILE)
	_goes(h, d, feet, 1, true)
	_goes(h, d, feet, 600)
	check_eq(h.hares.size(), 0, "a blow by the field: they are off, and come no more today")
	h = _morning(d)
	_goes(h, d, feet, 30)
	_tick = FieldHares.UNTIL - 1
	_goes(h, d, feet, 600)
	check_eq(h.hares.size(), 0, "at midday they go by themselves")


## The whole game: the flag's morning, he walks up to the farmer and stands, and the farmer has his word; F strokes one.
func _check_main() -> void:
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.put_test_field_hares(40)
	main.step_folk()
	main.step_field_hares()
	if not check_eq(main.field_hares.hares.size(), FieldHares.MANY, "they are there"):
		return
	var farmer: VillagerView = main.folk.views[0]
	main.player.teleport(_open_by(main.world.data, main.field_hares))
	check(farmer.visible and farmer.position.distance_to(main.player.sim_position) <= FieldHares.CALLS_PX, "the farmer is about")
	var said: String = ""
	for i: int in 1200:
		main.step_folk()
		main.step_field_hares()
		if farmer.bubble.words == NamesKo.HARES_BY_HIM:
			said = farmer.bubble.words
			break
	check_eq(said, NamesKo.HARES_BY_HIM, "the farmer's word")
	var one: FieldHares.Hare = main.field_hares.hares[0]
	main.player.aim_sector = Aim.sector(one.at() - main.player.sim_position)
	var cell: Vector2i = Aim.target_cell(main.player.sim_position, main.player.aim_sector)
	if main._pressed(main.player, cell) != FKey.Does.VILLAGER:
		check_eq(main._pressed(main.player, cell), FKey.Does.BEAST, "F is a hare's")
		check(main.pick_up() and main.field_hares.hares.any(func(h: FieldHares.Hare) -> bool: return h._minds > 0), "and strokes it")
	main.travel(Config.MAP_DUNGEON)
	main.step_field_hares()
	check_eq(main.field_hares.hares.size(), 0, "down: gone from the picture")
