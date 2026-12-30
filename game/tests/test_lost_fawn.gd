extends "res://tests/base_test.gd"
## The young deer that stays behind the herd (world/lost_fawn.gd): on which days and where, how it is brought to them and what they do then, that nothing comes
## of leaving it, and what F is for beside it.

const DAY: int = LostFawn.FIRST_DAY
const PACE: float = Config.WALK_SPEED / Config.NET_TICK_RATE

var _h: Creatures
var _fawn: LostFawn
var _parent: Node2D
var _me: Player
var _t: int = 0
var _words: Array[LostFawn.Word] = []


func run() -> Array[String]:
	check_eq(range(1, 50).filter(func(d: int) -> bool: return LostFawn.comes_on(d)), [28, 35, 42, 49], "from the third herd on, with each")
	_check_brought(Village.Kind.OAK, 3)
	_check_brought(Village.Kind.RIVER, 5)
	_check_left()
	_check_none_left()
	_check_sheets()
	_check_words()
	await _check_main()
	return failures


func _world(kind: Village.Kind, s: int, day: int = DAY) -> void:
	var d: WorldData = SurfaceGen.generate(s, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	d.progress.altar_tier = 1
	_h = Creatures.new()
	_h.setup(d, s)
	_h.list.clear()
	_h.waiting.clear()
	_fawn = LostFawn.new()
	_parent = add_node(Node2D.new()) as Node2D
	_me = Player.new()
	_me.setup(d, "paladin", d.altar_center_px() + Vector2(0.0, 40.0))
	_t = 0
	_words.clear()
	_h.deer.tell(day, 0)


func _step(n: int = 1, day: int = DAY) -> void:
	for i: int in n:
		_h.deer.tell(day, _t)
		_h.step([_me] as Array[Player])
		var w: LostFawn.Word = _fawn.step(_parent, _h.data, _h, _me.sim_position, false, [_me] as Array[Player])
		if w != LostFawn.Word.NONE:
			_words.append(w)
		_t += 1


## He walks to `to()`, a new way looked for now and then, till `done()`; he stands while it is farther than so far behind (px).
func _walk(to: Callable, done: Callable, waits: float = INF) -> int:
	var way: PackedVector2Array = []
	var ticks: int = 0
	while not done.call() and ticks < 60 * 90:
		if ticks % 60 == 0:
			var goal: Vector2 = to.call()
			way = LostHare._way(_h.data, Aim.feet_cell(_me.sim_position), Aim.feet_cell(goal))
		if not way.is_empty() and _me.sim_position.distance_to(_fawn._at) <= waits:
			_me.sim_position = _me.sim_position.move_toward(way[0], PACE)
			if _me.sim_position == way[0]:
				way.remove_at(0)
		_step()
		ticks += 1
	return ticks


func _mine() -> Array[CreatureSim]:
	return DeerHerd.members(_h)


func _check_brought(kind: Village.Kind, s: int) -> void:
	var name: String = "%s %d" % [Village.Kind.keys()[kind], s]
	_world(kind, s)
	var off_them: int = 0
	while not _fawn.alone and _t < DeerHerd.LAST_LEG:
		_step()
		off_them += 1 if _fawn.home and _own().pos.distance_to(_fawn._at) > 4.0 * Config.TILE else 0
	check(off_them == 0, "%s: till then it goes with them (%d)" % [name, off_them])
	if not check(_fawn.me != null and _words == [LostFawn.Word.STAYED], "%s: it stayed behind, and he is told once" % name):
		return
	var seat: Vector2 = _fawn.seat
	check(DeerHerd.leg_at(_t) == 2 and seat.distance_to(Villagers.feet(_h.deer._stops[1])) <= 6.0 * Config.TILE, "%s: where they grazed" % name)
	check(LostHare._is_open(_h.data, Aim.feet_cell(seat)) and _fawn._at == seat, "%s: on open ground" % name)
	_step(60)
	check_eq(_fawn._facing, RigData.facing_toward(seat, _h.deer.at), "%s: it looks the way they are" % name)
	_me.sim_position = seat + Vector2(16.0, 0.0)
	_step(30)
	check(_fawn.near(_me.sim_position, Vector2.LEFT) and _fawn._at == seat, "%s: it sits there to be stroked" % name)
	_fawn.stroke(DAY)
	check_eq(_fawn.does, LostHare.Does.COMES, "%s: it comes" % name)
	var took: int = _walk(func() -> Vector2: return _h.deer.at, func() -> bool: return _fawn.home, 4.0 * Config.TILE)
	if not check(_fawn.home and _h.deer.trusts and _words.count(LostFawn.Word.HOME) == 1, "%s: he brought it to them (%d s): %s" % [name, took / 60, _words]):
		return
	check(took > 60 * 2 and _me.sim_position.distance_to(seat) > 4.0 * Config.TILE, "%s: some way on (%d s, %d px)" % [name, took / 60, _me.sim_position.distance_to(seat)])
	_step(DeerHerd.LONG_RUN + Config.CREATURES[DeerHerd.KIND]["rest_ticks"] + 60)
	# among them now, for a while
	_walk(func() -> Vector2: return _h.deer.at, func() -> bool: return _me.sim_position.distance_to(_h.deer.at) < 1.5 * Config.TILE)
	var ran: int = 0
	var off: int = 0
	for i: int in 900:
		_step()
		ran += 1 if _mine().any(func(c: CreatureSim) -> bool: return c.state == CreatureSim.State.FLEE) else 0
		off += 1 if _own().pos.distance_to(_fawn._at) > 4.0 * Config.TILE else 0
	check(ran == 0 and _mine().size() == DeerHerd.MANY, "%s: he walks among them, none runs (%d)" % [name, ran])
	check(off == 0 and _fawn.me.shown == 1.0, "%s: and it stays by its own (%d)" % [name, off])
	# a weapon raised near them, before it has hit anybody
	_me.action_item = Combat.class_weapon("paladin")
	_me.action_anim = RigData.Anim.SWORD
	_me.sim_position = _own().pos + Vector2(24.0, 0.0)
	_step()
	check(not _h.deer.trusts and _mine().all(func(c: CreatureSim) -> bool: return c.state == CreatureSim.State.FLEE and c.hp == c.hp_max()), "%s: he raises a weapon: all of them run" % name)
	check_eq(_h.deer.run_ticks(), DeerHerd.LONG_RUN, "%s: and farther than from one they never trusted" % name)
	_me.action_anim = -1
	_step(120)
	check(_own().pos.distance_to(_fawn._at) <= 5.0 * Config.TILE, "%s: and it runs with them (%d px off)" % [name, _own().pos.distance_to(_fawn._at)])
	# what is hit is one of them, never it
	var struck: int = _h.list.filter(func(c: CreatureSim) -> bool: return c.kind == CreatureView.FAWN).size()
	check(struck == 0 and not Config.CREATURES.has(CreatureView.FAWN), "%s: it is none of the creatures" % name)
	_h.hit(_own(), 999, 0)
	_step(5)
	check(_fawn.home and _own() != null, "%s: its own is dead: it goes with another" % name)
	_me.sim_position = _h.data.altar_center_px()
	_t = DeerHerd.UNTIL
	_step(4000)
	check(_mine().is_empty() and _fawn.me == null, "%s: by the dusk they are gone, and it is" % name)
	check_eq(_words, [LostFawn.Word.STAYED, LostFawn.Word.HOME] as Array[LostFawn.Word], "%s: that is all there was to say" % name)
	_step(1, DAY + 1)
	check(_fawn.me == null, "%s: nor is it there the day after" % name)
	_me.free()


func _own() -> CreatureSim:
	for c: CreatureSim in _mine():
		if c.id == _fawn._own:
			return c
	return null


## Nobody goes to it, or he leaves it on the way: it is gone with them, and nothing is said of that.
func _check_left() -> void:
	_world(Village.Kind.OAK, 3)
	while not _fawn.alone and _t < DeerHerd.LAST_LEG:
		_step()
	_t = DeerHerd.UNTIL
	_step(1500)
	check(_fawn.me == null and _words == [LostFawn.Word.STAYED], "nobody went there: gone with them, not a word: %s" % [_words])
	# led when they leave: it goes after them
	_world(Village.Kind.OAK, 3)
	while not _fawn.alone and _t < DeerHerd.LAST_LEG:
		_step()
	_me.sim_position = _fawn.seat + Vector2(16.0, 0.0)
	_step(30)
	_fawn.stroke(DAY)
	_step(60)
	_t = DeerHerd.UNTIL
	var at: Vector2 = _fawn._at
	_step(90)
	check(_words.has(LostFawn.Word.GOES_ON) and _fawn._at.distance_to(at) > Config.TILE, "they leave while he leads it: it runs after them, he is told")
	_step(60 * 20)
	check(_fawn.me == null, "and is gone from his sight")
	_me.free()


## None left to bring it to; and another day.
func _check_none_left() -> void:
	_world(Village.Kind.OAK, 3)
	while not _fawn.alone and _t < DeerHerd.LAST_LEG:
		_step()
	_me.sim_position = _fawn.seat + Vector2(16.0, 0.0)
	_step(30)
	_fawn.stroke(DAY)
	_step(30)
	_h.list.clear()
	_step(60 * 20)
	check(_fawn.me == null and not _words.has(LostFawn.Word.GOES_ON), "all of them killed: it runs off, not a word: %s" % [_words])
	_me.free()
	_world(Village.Kind.OAK, 3, DAY - 7)
	for t: int in range(0, DeerHerd.LAST_LEG, 1):
		_step(1, DAY - 7)
	check(_fawn.me == null, "none with the herd before")
	_me.free()
	# he was away as they went on
	_world(Village.Kind.OAK, 3)
	for t: int in DeerHerd.LAST_LEG:
		_h.deer.tell(DAY, _t)
		_h.step([] as Array[Player], Config.HERD_EMPTY_STRIDE)
		_t += 1
		if DeerHerd.leg_at(_t) == 2 and _t > DeerHerd.LAST_LEG * 5 / 8:
			break
	while not _fawn.alone and _t < DeerHerd.LAST_LEG:
		_step()
	check(_fawn.alone, "he comes up later: it stays behind then")
	_me.free()


func _check_sheets() -> void:
	var cell: Vector2i = CreatureView.cell_size(DeerHerd.KIND)
	check_eq(CreatureView.cell_size(CreatureView.FAWN), cell, "a deer's cell")
	check_eq(Vector2i(CreatureView.ROTATIONS[CreatureView.FAWN].get_size()), Vector2i(cell.x * CreatureView.ROTATION_CELLS, cell.y), "one row of standing cells")
	for tex: Texture2D in [CreatureView.WALKS[CreatureView.FAWN], CreatureView.RUNS[CreatureView.FAWN], CreatureView.IDLES[CreatureView.FAWN]] as Array[Texture2D]:
		check_eq(Vector2i(tex.get_size()), Vector2i(cell.x * CreatureView.WALK_FRAMES, cell.y * 3), "%s: three rows" % tex.resource_path.get_file())
	check(CreatureView.height_of(CreatureView.FAWN) < CreatureView.height_of(DeerHerd.KIND) * 0.75, "smaller than a deer")
	var c: CreatureSim = LostFawn.new()._body()
	for facing: int in 4:
		c.facing = facing
		var grazes: bool = range(0, 26 * CreatureView.IDLE_STEP_TICKS, CreatureView.IDLE_STEP_TICKS).any(func(t: int) -> bool:
			c.clock = t
			return CreatureView.idle_of(c) in [3, 4])
		check_eq(grazes, facing != RigData.Dir.SOUTH, "facing %d: it grazes, but not seen from before" % facing)


func _check_words() -> void:
	for text: String in [NamesKo.fawn_stayed(Vector2.LEFT), NamesKo.FAWN_COMES, NamesKo.FAWN_WAITS, NamesKo.FAWN_HOME, NamesKo.FAWN_GOES_ON] as Array[String]:
		check(not text.contains("{") and text.length() <= 48, "one line: %s" % text)
	check_eq(NamesKo.beast(CreatureView.FAWN), "새끼 사슴", "its name")


## F beside it: a door, a chest, the merchant and what lies there go first; else it is stroked, comes, and he is told.
func _check_main() -> void:
	Village.new_kind = Village.Kind.OAK
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	Village.new_kind = Village.Kind.NONE
	main.set_physics_process(false)
	main.ensure_combat(Config.MAP_SURFACE)
	var d: WorldData = main.world.data
	var h: Creatures = main.arenas[Config.MAP_SURFACE].herd
	h.spawning = true
	main.day_clock.pinned = false
	main.world_progress().day = DAY
	var t: int = 0
	while not main.fawn.alone and t < DeerHerd.LAST_LEG:
		main.day_clock.set_ticks(t)
		main.step_creatures()
		main.step_fawn()
		t += 1
	if not check(main.fawn.alone, "played alone it stays behind"):
		return
	var kept: Array = main.hud._kept_back.map(main.hud._words_of)
	check(kept.has(NamesKo.fawn_stayed(main.fawn.seat - main.player.sim_position)), "he is told where: %s" % [kept])
	main.player.teleport(main.fawn.seat + Vector2(16.0, 0.0))
	main.player.aim_sector = Aim.sector(Vector2.LEFT)
	for i: int in 30:
		main.step_fawn()
	var c: Vector2i = Aim.target_cell(main.player.sim_position, main.player.aim_sector)
	check_eq(main._pressed(main.player, c), FKey.Does.BEAST, "nothing else there: F strokes it")
	check(main._f_name() == main.fawn.me.tag, "its name is shown")
	d.set_value(WorldData.Layer.VEGETATION, c, WorldItems.value_of(&"mushroom_a"))
	check_eq(main._pressed(main.player, c), FKey.Does.PICK_UP, "a mushroom there: that")
	d.set_value(WorldData.Layer.VEGETATION, c, 0)
	d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_DOOR, 0))
	check_eq(main._pressed(main.player, c), FKey.Does.DOOR, "a door there: that")
	d.set_value(WorldData.Layer.WALL, c, 0)
	d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_CHEST)
	check_eq(main._pressed(main.player, c), FKey.Does.CHEST, "a chest there: that")
	d.set_value(WorldData.Layer.PLACEABLE, c, 0)
	var shop: Vector2i = Merchant.tile_of(d)
	if check(shop != Walls.NO_CELL and d.shop != null, "the merchant is in the village"):
		var feet: Vector2 = main.player.sim_position
		main.player.teleport(Villagers.feet(shop) + Vector2(18.0, 0.0))
		main.fawn._at = main.player.sim_position + Vector2(-16.0, 4.0)
		check(FKey.strokes_hare(main.player, Aim.target_cell(main.player.sim_position, main.player.aim_sector), main.fawn), "it stands by the merchant")
		check_eq(main._pressed(main.player, Aim.target_cell(main.player.sim_position, main.player.aim_sector)), FKey.Does.SHOP, "the merchant there: him")
		main.player.teleport(feet)
		main.fawn._at = main.fawn.seat
	check(main.pick_up() and main.fawn.is_out() and main.hud._note_texts.has(NamesKo.FAWN_COMES), "it comes, and he is told: %s" % [main.hud._note_texts])
	main.hud._note_texts.clear()
	h.deer.at = main.fawn._at + Vector2(6.0 * Config.TILE, 0.0)
	var own: CreatureSim = DeerHerd.members(h)[0]
	own.pos = h.deer.at
	for i: int in 60:
		main.step_fawn()
	check(main.fawn.home and h.deer.trusts and main.hud._note_texts.has(NamesKo.FAWN_HOME), "and as it is with them: %s" % [main.hud._note_texts])
	main.player.teleport(main.fawn._at + Vector2(16.0, 0.0))
	for i: int in 60:
		main.step_fawn()
		main._name_one()
	check(main.fawn.me.shown == 1.0 and not main.fawn.me.tag.visible, "it has no name over it there")
	var was: NetSession.Role = main.net.role
	main.net.role = NetSession.Role.HOST
	main.step_fawn()
	check(main.fawn.me == null and not h.deer.trusts, "opened to others: it is gone, and they take fright as ever")
	main.net.role = was
	main.queue_free()
	await await_frames(1)
