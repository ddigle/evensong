extends SceneTree
## Whoever stands by a procession's torches at night (HereticSim.torch): the player with none, one, two and three of them about him, three of them apart
## from him, and two without. They are held where they stand. Each moment is taken twice: with all the light there is and with no more than
## View3D.HERO_MOST of it for each. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=night --test-no-spawns --test-no-creatures --weather=clear --class=paladin
## Pictures: OUT/torches_<class>_<alone | by | two | three | apart | dark>_<all | most>.png, and what falls on each of them in the log.
const AWAY: Vector2 = Vector2(0, 330)
const SHOTS: Dictionary[String, Array] = {
	"alone": [],
	"by": [Vector2(-14, -4)],
	"two": [Vector2(-22, 2), Vector2(24, -3)],
	"three": [Vector2(-22, 2), Vector2(24, -3), Vector2(8, -22)],
	"apart": [Vector2(-90, -30), Vector2(-60, -26), Vector2(80, -40)],
	"dark": [Vector2(-22, 2), Vector2(24, -3)],
}
const ASKED: Dictionary[String, float] = {"all": 9.0, "most": -1.0}  # --test-hero-light: 9 is more than there is, -1 the rule
const KINDS: Array[StringName] = [HereticSim.KNIFE, HereticSim.PRIEST, HereticSim.FLAGELLANT]
var _main: Main
var _a: Arena
var _at: Array[Vector2] = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	_main.player.local_input = false
	_main.hud.visible = false
	if DisplayServer.get_name() == "headless":  # for what the log says
		_main.add_child(View3D.new(_main))
	while View3D.live == null:
		await process_frame
	_a = _main.arenas[Config.MAP_SURFACE]
	_a.spawning = false
	var me: Vector2 = _open(_a, _main.player.sim_position + AWAY)
	_main.player.teleport(me)
	_main.camera.follow()
	physics_frame.connect(_hold)
	for name: String in SHOTS:
		_a.heretics.clear()
		_at.clear()
		for by: Vector2 in SHOTS[name]:
			_at.append(me + by)
			var h: HereticSim = _a.spawn_heretic(me + by, KINDS[(_at.size() - 1) % KINDS.size()])
			h.torch = name != "dark"
		for t: int in 80:
			await physics_frame
		for how: String in ASKED:
			CliOptions.current().test_hero_light = ASKED[how]
			for i: int in 3:
				await process_frame
			var called: String = "%s_%s_%s" % [CliOptions.current().class_id, name, how]
			_say(called)
			if not blind:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/torches_%s.png" % [out, called])
	quit()


func _hold() -> void:
	_main.player.vitals.hp = Config.PLAYER_HP_MAX
	for i: int in _at.size():
		var h: HereticSim = _a.heretics[i]
		h.pos = _at[i]
		h.step_from = Vector2.INF
		h.state = HereticSim.State.IDLE
		h.state_ticks = 0
		h.clock = 0
		h.cooldown = 600
		h.has_target = false
		h.walking = false
		h.facing = RigData.Dir.SOUTH


func _say(name: String) -> void:
	for c: Cards3D.Card in View3D.live.cards._alive:
		if c.node is Player or c.node is Heretic:
			print("TORCHES %s: %s gets %.2f of the lamps, takes %s of it" % [name, c.node.name, View3D.live.light_on(c.at).x,
				1.0 if c.mesh.get_instance_shader_parameter(&"calm") == null else c.mesh.get_instance_shader_parameter(&"calm")])


## The nearest place to `p` with room about it.
func _open(a: Arena, p: Vector2) -> Vector2:
	for far: int in range(0, 30):
		for t: int in 8:
			var at: Vector2 = p + Vector2(far * Config.TILE, 0.0).rotated(TAU * t / 8.0)
			var free: bool = true
			for by: Vector2 in [Vector2.ZERO, Vector2(-24, 0), Vector2(24, 0), Vector2(0, -20), Vector2(0, 24), Vector2(-90, -30), Vector2(80, -40)]:
				free = free and Movement.can_stand(a.data, at + by)
			if free:
				return at
	return p
