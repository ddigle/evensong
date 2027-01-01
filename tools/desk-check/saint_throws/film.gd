extends SceneTree
## --look=ma --boss2: what the corrupted saint throws (Stuck3D.CLOTS), and a root he calls that comes up out of the ground (SaintView.risen, Burst3D).
## OUT/fall_<left>.png: so many ticks before they land, down out of the dark as the small one's do; hand_<left>.png: the same from a hand HAND from him, as they
## will leave his own figure; root_<age>.png: three roots so many ticks after he called them. The "FILM" lines say what is there.
const LEFT: Array[int] = [28, 20, 14, 8, 3, 1]
const AGES: Array[int] = [0, 3, 6, 9, 14, 20, 34]
const HAND: Vector3 = Vector3(14.0, -6.0, 46.0)  # px from his feet on the map, and over the ground
const STANDS: Vector2 = Vector2(0, 52)  # the player from him (px)
const ROOTS: Array[Vector2] = [Vector2(-44, 40), Vector2(40, 44), Vector2(-6, 84)]
var _out: String = ""
var _blind: bool = false
var _kept: Dictionary[String, Image] = {}  # written at the end: writing one holds the game up, and the ticks it owes then run all at once
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	while View3D.live == null or _main.boss_fight() == null:
		await process_frame
	_main.first_dodge.knows = true
	var f: BossFight = _main.boss_fight()
	var party: Array[Player] = _main.players_on(_main.current_map)
	await _wait(f, 200)
	for from_hand: bool in [false, true]:
		f.circles.clear()
		f.begin_attack(BossSim.Attack.SCATTER, _main.player, party)
		for left: int in LEFT:
			var waited: int = 0
			while waited < 200 and (f.circles.is_empty() or f.circles[0].left() > left):
				waited += 1
				await _wait(f, 1)
				if from_hand:
					_throw(f)
			await _shot("%s_%02d" % ["hand" if from_hand else "fall", left], "in the air %d" % View3D.live.stuck.flying.size())
		await _wait(f, 60)
	_main.arena_here().pools.clear()
	for at: Vector2 in ROOTS:
		f._raise_root(f.sim.home + at)
	var age: int = 0
	for due: int in AGES:
		await _wait(f, due - age)
		age = due
		await _shot("root_%02d" % due, "up %.2f" % SaintView.risen(f, f.sim.home + ROOTS[0]))
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM done")
	quit()


## As if they had left HAND (BossFightView._sync_thrown keeps whence one came).
func _throw(f: BossFight) -> void:
	for c: BossFight.Circle in f.circles:
		if c.age >= BossSim.picture_blow_tick(BossSim.Attack.SCATTER):
			_main._combat_view_of(_main.current_map).boss_view.thrown[c.id] = Vector3(f.sim.pos.x + HAND.x, f.sim.pos.y + HAND.y, HAND.z)


## So many ticks on; he does nothing of his own, and nobody is hurt.
func _wait(f: BossFight, ticks: int) -> void:
	for i: int in ticks:
		f.sim.recover = 200
		f.sim.pos = f.sim.home
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		_main.player.vitals.invuln_ticks = 6
		if _main.player.sim_position.distance_to(f.sim.home + STANDS) > 1.0:
			_main.player.teleport(f.sim.home + STANDS)
		await physics_frame


func _shot(name: String, says: String) -> void:
	await process_frame
	print("FILM %s %s" % [name, says])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	_kept[name] = root.get_texture().get_image()
