extends SceneTree
## Films three basic attacks in a row on three foes (docs/design/combat.md "셋째 타"): is the third seen for what it is? For list.txt:
##   script|film.gd|--class=paladin --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/third_<class>_<day|night>_<blow>_<ticks since it landed>.png. The FILM lines: what each blow left of the foes.

const AGES: PackedInt32Array = [2, 6, 12, 20]
const ROOM: Rect2i = Rect2i(-2, -4, 10, 9)

var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and DisplayServer.get_name() != "headless":
		await process_frame
	_main = current_scene
	for i: int in 200:
		await process_frame
	var p: Player = _main.player
	p.teleport(_meadow(p.data))
	_main.camera.follow()
	for i: int in 60:
		await process_frame
	for name: String in ["day", "night"] as Array[String]:
		_main.day_clock.ticks = Config.DAY_TICKS + Config.NIGHT_TICKS / 2 if name == "night" else Config.DAY_TICKS / 2
		await _turn(name)
	quit()


func _turn(name: String) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	var weapon: StringName = Combat.class_weapon(p.class_id())
	for i: int in p.inventory.hotbar_size:
		var s: ItemStack = p.inventory.stack_at(i)
		if s != null and Gear.base(s.id) == weapon:
			p.inventory.select(i)
	var far: bool = Combat.attack_for(weapon).kind != Combat.Kind.MELEE
	var first: float = 60.0 if far else 16.0
	p.test_aim = Vector2(first, -8.0)
	var foes: Array[HereticSim] = []
	var offs: Array[Vector2] = [Vector2(first, 0), Vector2(first + 18.0, 5), Vector2(first + 4.0, -14) if far else Vector2(first - 2.0, 13)]  # a swing meets the last too
	if weapon == &"holy_light":  # one just inside the ring of its spread, one just outside
		offs = [Vector2(first, 0), Vector2(first + 22.0, 0), Vector2(first, -27)]
	for off: Vector2 in offs:
		var h: HereticSim = a.spawn_heretic(p.sim_position + off)
		h.hp = 400
		foes.append(h)
	var spots: Array = foes.map(func(h: HereticSim) -> Vector2: return h.pos)
	for i: int in 60:
		_hold(foes, spots)
		await process_frame
	var shots: Dictionary[String, Image] = {}
	Input.action_press(&"use_item")
	for blow: int in [1, 2, 3] as Array[int]:
		var had: int = foes[0].hp
		for i: int in 240:
			_hold(foes, spots)
			await physics_frame
			if foes[0].hp < had:
				break
		var from: int = Engine.get_physics_frames()
		if blow == 3:
			Input.action_release(&"use_item")
		var left: String = ""
		for age: int in AGES:
			while Engine.get_physics_frames() < from + age:
				if blow < 3:
					_hold(foes, spots)
				await process_frame
			if View3D.live != null:
				await RenderingServer.frame_post_draw
				shots["%s/third_%s_%s_%d_%02d.png" % [OS.get_environment("OUT"), p.class_id(), name, blow, age]] = root.get_texture().get_image()
			if age == AGES[1]:  # while a daze still runs
				left = str(foes.map(func(h: HereticSim) -> String:
					return "hp=%d at=%.0f stun=%d slow=%d" % [h.hp, h.pos.x - p.sim_position.x, h.stun_ticks, h.slow_pct]))
		print("FILM third %s %s blow=%d thirds=%d %s" % [p.class_id(), name, blow, a.stat("third_hits"), left])
	for path: String in shots:
		shots[path].save_png(path)
	a.heretics.clear()
	p.vitals.hp = Config.PLAYER_HP_MAX
	for i: int in Config.THIRD_GAP_TICKS + 30:
		await physics_frame


## They stand on their spots, about to strike.
static func _hold(foes: Array[HereticSim], spots: Array) -> void:
	for i: int in foes.size():
		foes[i].pos = spots[i]
		foes[i].state = HereticSim.State.ATTACK
		foes[i].state_ticks = 4


static func _meadow(d: WorldData) -> Vector2:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				var c: Vector2i = mid + Vector2i(x, y)
				if _open(d, Rect2i(c + ROOM.position, ROOM.size)):
					return Arena.spawn_feet(c)
	return Arena.spawn_feet(mid)


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true
