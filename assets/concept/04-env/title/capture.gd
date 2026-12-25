extends SceneTree
func _initialize() -> void:
	_go()
func f(n: int) -> void:
	for i: int in n: await process_frame
func _go() -> void:
	var m: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	root.add_child(m)
	root.size = Vector2i(2560, 1440)
	await f(8)
	var v: View3D = View3D.live
	var o: Vector2 = Vector2(Village.origin_of(m.current_world().data) * 16)
	m.hud.canvas.visible = false
	m.player.teleport(o + Vector2(26, 25) * 16.0)
	await f(200)
	m.player.visible = false
	for n: Node in m.current_world().entities.get_children():
		if n.name.contains("Merchant") or n is CreatureView or n is VillagerView:
			(n as Node2D).visible = false
	await f(6)
	v.lens.visible = false
	v._flies.visible = false
	v._leaves.visible = false
	for n: Node in v.get_children():
		if n is GPUParticles3D:
			(n as GPUParticles3D).visible = false
	v.set_process(false)
	var c: Camera3D = Camera3D.new()
	c.fov = 30.0
	c.near = 1.0
	c.far = 200.0
	v.add_child(c)
	c.make_current()
	var mid: Vector3 = v.altar_lamp.position * Vector3(1, 0, 1)
	var k: int = 0
	# each: where it looks (from the altar), how far, pitch, yaw
	for row: Array in [[Vector3(-6.8, 4.0, -2), 29.0, 13.0, 8.0]]:
		var from: Vector3 = row[0]
		var e: PackedFloat32Array = [0.0, row[1], row[2], row[3]]
		var at: Vector3 = mid + from
		c.rotation = Vector3(-deg_to_rad(e[2]), deg_to_rad(e[3]), 0)
		c.position = at + c.basis.z * e[1]
		v.env.fog_depth_begin = e[1] + 8.0
		v.env.fog_depth_end = e[1] + 60.0
		await f(12)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/cap%d.png" % [OS.get_environment("OUT"), k])
		k += 1
	quit()
