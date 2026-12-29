extends SceneTree
## Films a knife met by the crushing blow, and one pressed too soon for (docs/design/combat.md "맞받아치기"): is the raised sword seen for the ticks
## that count, and does the spark and the word say what happened? For list.txt:
##   script|film.gd|--class=paladin --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/riposte_<met|soon>_<day|night>_<ticks since the press>.png. The FILM line: HP lost, ripostes, ticks the skill rests.

## Ticks since the press: the sword going up, just before and after the impact (12), and the word after the blow.
const AGES: PackedInt32Array = [2, 6, 10, 13, 18, 26, 40]
## Ticks before the knife lands that the key is pressed.
const BEFORE: Dictionary[String, int] = {"met": 6, "soon": 16}
const ROOM: Rect2i = Rect2i(-4, -4, 12, 9)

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
	for i: int in p.inventory.hotbar_size:
		var s: ItemStack = p.inventory.stack_at(i)
		if s != null and Gear.base(s.id) == Combat.class_weapon(p.class_id()):
			p.inventory.select(i)
	for i: int in 60:
		await process_frame
	for name: String in ["day", "night"] as Array[String]:
		_main.day_clock.ticks = Config.DAY_TICKS + Config.NIGHT_TICKS / 2 if name == "night" else Config.DAY_TICKS / 2
		for how: String in BEFORE:
			await _turn(name, how)
	quit()


func _turn(name: String, how: String) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(-14, 0))
	h.hp = 400
	while h.state != HereticSim.State.ATTACK or h.state_ticks < Config.HERETIC_TELEGRAPH_TICKS - BEFORE[how]:
		await physics_frame
	p.test_aim = Vector2(-40, -8) if how == "met" else Vector2(40, -8)  # the other way: one struck too soon in reach would only be stunned
	var had: int = p.ripostes
	Input.action_press(&"skill_2")
	for i: int in 10:
		await physics_frame
		if p.action_skill == Skills.CRUSHING_BLOW:
			break
	Input.action_release(&"skill_2")
	var from: int = Engine.get_physics_frames()
	var shots: Dictionary[String, Image] = {}
	for age: int in AGES:
		while Engine.get_physics_frames() < from + age:
			await process_frame
		if View3D.live != null:
			await RenderingServer.frame_post_draw
			shots["%s/riposte_%s_%s_%02d.png" % [OS.get_environment("OUT"), how, name, age]] = root.get_texture().get_image()
	print("FILM riposte %s %s hp=-%d ripostes=%d rests=%d" % [how, name, Config.PLAYER_HP_MAX - p.vitals.hp, p.ripostes - had,
		p.skills.cooldown(Skills.Slot.WEAPON)])
	for path: String in shots:
		shots[path].save_png(path)
	a.heretics.clear()
	p.vitals.hp = Config.PLAYER_HP_MAX
	for i: int in 600:
		await physics_frame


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
