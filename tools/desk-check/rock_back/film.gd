extends SceneTree
## --look=ma: a foe that lives rocks back from a blow and stands again where it stood (Fall.rocked), each of his weapon's blows in turn (Strokes), to the side, to
## the eye and from it: just before it lands, as it lands, and 8 and 14 ticks after. Then one that falls to it, and two side by side who are struck at once.
## Last he himself, struck from four sides as he looks to the right.
## Where the game has no figure of his class, a plain one. OUT/<class>_<way>_<blow>_<ticks after it lands>.png
const TALL: String = "res://tests/test_tall.gd"  # an exported game has no tests
const NAMES: PackedStringArray = ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]  # in the picture
var _main: Main
var _at: Vector2
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	while View3D.live == null or _main.folk == null:
		await process_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	if TallSheet.of(p.class_id()) == null and ResourceLoader.exists(TALL):
		var plain: TallSheet = (load(TALL) as GDScript).call("whole")
		TallSheet._known[p.class_id()] = plain
		print("FILM no figure of its own: a plain one")
	_at = Arena.spawn_feet(Vector2i(60, 74))
	p.teleport(_at)
	await _wait(240)
	var all: Array = Config.WEAPON_STROKES.get(Config.CLASS_WEAPONS[p.class_id()], [&"only"])
	var turns: Array[String] = []
	for turn: StringName in all:
		turns.append(String(turn))
	for way: int in [0, 2, 6] as Array[int]:
		for n: int in turns.size():
			await _blow(way, NAMES[way], turns[n], [Vector2(18, 0)] as Array[Vector2])
	await _blow(0, "two", turns[0], [Vector2(16, -9), Vector2(16, 9)] as Array[Vector2])
	await _blow(0, "falls", turns[1 % turns.size()], [Vector2(18, 0)] as Array[Vector2], 1)
	for way: int in [0, 2, 4, 6] as Array[int]:
		await _struck(way)
	print("FILM done")
	quit()


func _way(way: int) -> Vector2:
	return MapCam.now.on_map(Vector2.from_angle(way * PI / 4.0))


## One blow to `way` at foes who stand at `offs` (px: before him, and to his right), with `hp` left.
func _blow(way: int, what: String, blow: String, offs: Array[Vector2], hp: int = 400) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[Config.MAP_SURFACE]
	p.teleport(_at)
	var foes: Array[HereticSim] = []
	for off: Vector2 in offs:
		var h: HereticSim = a.spawn_heretic(_at + off.rotated(_way(way).angle()), HereticSim.KNIFE)
		h.hp = hp
		h.stun_ticks = 600
		foes.append(h)
	for t: int in 20:
		_step(way, false)
		await physics_frame
	var since: int = -100
	var most: float = 0.0
	var whole: int = 0
	for t: int in 60:
		_step(way, t == 0)
		await physics_frame
		if p.action_anim >= 0 and p.action_tick <= p.landing_tick():
			since = p.action_tick - p.landing_tick()
		else:
			since += 1
		var view: Heretic = _seen(foes[0].id)
		if view != null:
			most = maxf(most, view.position.distance_to(foes[0].pos))
		whole += 1 if p.swing_arc.visible and p.swing_arc.step == 0 else 0
		if since in [-2, 1, 8, 14]:
			await _shot("%s_%s_%d" % [what, blow, since])
	print("FILM %s %s: %s, lost %d, went %.1f px, the whole band for %d ticks" % [what, blow, "falls" if not foes[0].alive() else "stands", hp - foes[0].hp, most, whole])
	a.heretics.clear()
	await _wait(5)


## He himself, who looks to the picture's right, struck from `way`: before, just after, and 8 and 14 ticks after.
func _struck(way: int) -> void:
	var p: Player = _main.player
	p.teleport(_at)
	p.vitals.reset()
	for t: int in 20:
		_step(0, false)
		await physics_frame
	await _shot("struck_from_%s_-1" % NAMES[way])
	p.take_hit(6, false, false, Element.Hit.NONE, _at + _way(way) * 20.0)
	for t: int in 15:
		_step(0, false)
		await physics_frame
		if t in [1, 8, 14]:
			await _shot("struck_from_%s_%d" % [NAMES[way], t])
	print("FILM struck from %s: sent %s in the picture" % [NAMES[way], p.character.shoved])


func _seen(id: int) -> Heretic:
	for n: Node in _main.find_children("*", "Heretic", true, false):
		if (n as Heretic).sim_id == id:
			return n as Heretic
	return null


func _step(way: int, uses: bool, skill: int = -1) -> void:
	var p: Player = _main.player
	p.tick_controls(Vector2i.ZERO, p.sim_position + _way(way) * 60.0, true, uses, false, 1.0 / 60.0, false, false, false, skill)


func _shot(what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _main.player.class_id(), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
