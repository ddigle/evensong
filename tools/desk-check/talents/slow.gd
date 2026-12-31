extends SceneTree
## The root's talent SPITS (Talents.drag): a bolt and a root's spit on their way to him, without the hat and with it: the light behind one that goes slowly. For
## list.txt. Pictures: OUT/slow_<bolt | spit>_<bare | hat>.png; and it prints where it is.
const FAR: float = 100.0
## Shot when it is so near (px).
const NEAR: float = 34.0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	main.hud.visible = false
	for i: int in 30 if blind else 260:
		await physics_frame
	var p: Player = main.player
	var a: Arena = main.arenas[main.current_map]
	for kind: StringName in [HereticSim.CROSSBOW, HereticSim.ROOT] as Array[StringName]:
		for what: String in ["bare", "hat"] as Array[String]:
			var hat: ItemStack = ItemStack.new(&"hat_t2", 1, 0)
			hat.rune = Talents.SPITS if what == "hat" else Talents.NONE
			p.inventory.wear(hat)
			var way: Vector2 = _open(a.data, p.sim_position)
			var h: HereticSim = HereticSim.new()
			h.kind = kind
			h.pos = p.sim_position - way * FAR
			var b: BossFight.Bolt = a._bolt_of(h, way)
			(a.bolts if kind == HereticSim.CROSSBOW else a.spits).append(b)
			while not b.done and b.pos.distance_to(p.sim_position) > NEAR:
				await physics_frame
			var name: String = "slow_%s_%s" % ["bolt" if kind == HereticSim.CROSSBOW else "spit", what]
			print("SLOW %s: %.0f px off, slowed %s, done %s" % [name, b.pos.distance_to(p.sim_position), b.dragged, b.done])
			if not blind:
				paused = true
				for i: int in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
				paused = false
			b.done = true
			for i: int in 20:
				await physics_frame
	quit()


## A way over open floor to him, from the side if there is one.
static func _open(d: WorldData, at: Vector2) -> Vector2:
	for deg: int in [180, 0, 90, 270, 135, 45, 225, 315] as Array[int]:
		var way: Vector2 = Vector2.from_angle(deg_to_rad(deg))
		if Combat.line_clear(d, Combat.body_point(at), Combat.body_point(at - way * FAR)):
			return way
	print("SLOW no open way to %s" % at)
	return Vector2.LEFT
