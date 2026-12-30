extends SceneTree
## The arrow rain (--class=archer) and the rockfall (--class=miner) on three who walk up: does whoever pressed read where it comes down, now that the mark is
## there for 15 and 30 ticks? Aimed at where the middle one will be. For list.txt.
## --late: without the light on the place from the press on (Casts3D.FROM_PRESS). --in=dungeon: in a room of the first dungeon.
## Pictures: OUT/<class>_<on | late>_<0 press | 1 mark | 2 halfway | 3 falling | 4 down | 5 a flagellant's run over the place>.png, each of a cast of its own;
## words on stdout: the ticks from the press, whether the light is there.

const FROM: float = 104.0  ## near enough to see him
const WHEN: Array[String] = ["0_press", "1_mark", "2_halfway", "3_falling", "4_down", "5_run"]

var _main: Main


func _initialize() -> void:
	Casts3D.from_press = not OS.get_cmdline_user_args().has("--late")
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var deep: bool = OS.get_cmdline_user_args().has("--in=dungeon")
	if deep:
		_main.travel(Config.MAP_DUNGEON)
	var p: Player = _main.player
	Main.ready_kit(p)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	SkillAim.on = false
	_main.first_dodge.knows = true
	var id: StringName = Skills.slot_skill(p, Skills.Slot.SIGNATURE)
	var mark: int = Skills.impact_tick(id)
	var down: int = mark + Skills.num_i(id, "delay_ticks")
	var at: PackedInt32Array = [mark / 2, mark + 3, (mark + down) / 2 + 1, down - 2, down + 3, mark / 2]
	var spot: Vector2 = _open(p) if not deep else Arena.spawn_feet(_main.arena_here().ambush.places[0].floor.get_center() - Vector2i(3, 0))
	for i: int in 30 if blind else 200:
		p.teleport(spot)
		await physics_frame
	for i: int in WHEN.size():
		await _cast(p, spot, down, at[i], "%s_%s_%s" % [p.class_id(), "on" if Casts3D.from_press else "late", WHEN[i]], i == 5)
	print("SOONER done")
	quit()


func _cast(p: Player, spot: Vector2, down: int, at: int, name: String, run: bool) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	for i: int in 70:
		a.heretics.clear()
		await physics_frame
	p.teleport(spot)
	p.skills.resource = 100
	p.skills.start_cooldown(Skills.Slot.SIGNATURE, 0)
	for i: int in 1 if run else 3:
		a.spawn_heretic(spot + (Vector2(88, 0) if run else Vector2(FROM, -16.0 + 16.0 * i)), HereticSim.FLAGELLANT if run else HereticSim.KNIFE)
	for i: int in 40:
		if not run or a.heretics[0].state == HereticSim.State.ATTACK and a.heretics[0].state_ticks > 6:
			break
		await physics_frame
	p.test_aim = Vector2(FROM - Config.HERETIC_SPEED * down / Config.NET_TICK_RATE, 0)
	Input.action_press(&"skill_signature")
	var marked: int = -1
	for t: int in at + 1:
		p.vitals.invuln_ticks = 2
		await physics_frame
		if t == 3:
			Input.action_release(&"skill_signature")
		if marked < 0 and not a.strikes.is_empty():
			marked = t
	Input.action_release(&"skill_signature")
	paused = true  # this very tick, however long the frame before was
	for i: int in 3:
		await process_frame
	var lit: bool = View3D.live != null and View3D.live.casts._aims.any(func(n: MeshInstance3D) -> bool: return n.visible)
	print("SOONER %s tick=%d marked_at=%d waiting=%d light=%s hurt=%d" % [name, at, marked, a.strikes.size(), lit,
		a.heretics.filter(func(h: HereticSim) -> bool: return h.hp < h.max_hp()).size()])
	if DisplayServer.get_name() != "headless" and not OS.get_environment("OUT").is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
	paused = false


## Open ground far from the altar.
func _open(p: Player) -> Vector2:
	var data: WorldData = _main.current_world().data
	for y: int in range(20, data.size.y - 20, 2):
		for x: int in range(20, data.size.x - 20, 2):
			var c: Vector2 = Vector2(x, y) * Config.TILE + Vector2.ONE * Config.TILE / 2.0
			if c.distance_to(p.sim_position) > 400.0 and _clear(data, Vector2i(x, y)):
				return c
	return p.sim_position


func _clear(data: WorldData, at: Vector2i) -> bool:
	for y: int in range(-5, 6):
		for x: int in range(-3, 10):
			if Movement.is_blocked(data, at + Vector2i(x, y)):
				return false
	return true
