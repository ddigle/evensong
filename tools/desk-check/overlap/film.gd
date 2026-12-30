extends SceneTree
## Films what lay over each other in the village before (tools/desk-check/day found it): two who ask for the same thing, one note for both; two spoken to one
## after the other before the altar in the evening, one bubble; three creatures side by side, one name. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=21000 --test-altar-tier=2 --test-collection=5 --test-no-spawns --test-no-creatures
## Pictures: OUT/overlap_<notes_one | notes_some | notes_whole | bubbles_first | bubbles_next | names>.png

var main: Main
var out: String = ""
var blind: bool = true


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	out = OS.get_environment("OUT")
	blind = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	main = current_scene
	main.player.local_input = false
	while main.folk == null:
		await physics_frame
	await _wait(90)
	await _notes()
	await _names()
	await _bubbles()
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var speak: Array[VillagerView] = main.folk.views.filter(func(v: VillagerView) -> bool: return v.bubble.talking())
	var tags: Array[HeadName] = main.folk.tags() + main.beasts.tags()
	print("FILM overlap_%s: notes [%s], %d speak, creatures %s px off, names %s" % [what, " / ".join(main.hud._note_texts), speak.size(),
		main.beasts.beasts.map(func(b: VillageBeasts.Beast) -> int: return roundi(b.view.position.distance_to(main.player.sim_position))), tags.filter(func(t: HeadName) -> bool: return t.visible).map(func(t: HeadName) -> String: return t.text)])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/overlap_%s.png" % [out, what])


## He stands by villager `id`, before it, and speaks to it.
func _talk(id: StringName) -> void:
	for v: VillagerView in main.folk.views:
		if v.id == id:
			main.player.teleport(v.position + Vector2(0.0, 20.0))
	main.player.aim_sector = Aim.Sector.NORTH
	main.camera.follow()
	await _wait(10)
	main.talk_to(id)


func _notes() -> void:
	var p: WorldProgress = main.world_progress()
	var a: VillagerTalk.Request = main.visit.open_request(&"farmer", p)
	var b: VillagerTalk.Request = main.visit.open_request(&"miller", p)
	if a == null or b == null or a.item != b.item:
		print("FILM they do not want the same today")
		return
	await _talk(&"farmer")
	await _wait(60)
	await _talk(&"miller")
	await _wait(60)
	var had: int = 0
	for row: Array in [["notes_one", 1], ["notes_some", a.count], ["notes_whole", a.count + b.count]] as Array[Array]:
		var n: int = row[1]
		var what: String = row[0]
		main.player.inventory.add(a.item, n - had)
		had = n
		await _wait(40)
		await _shot(what)


func _names() -> void:
	var all: Array[VillageBeasts.Beast] = main.beasts.beasts
	var d: WorldData = main.world.data
	for b: VillageBeasts.Beast in all:
		for i: int in 8:
			var way: Vector2 = Vector2.from_angle(i * PI / 4.0)
			var side: Vector2 = way.orthogonal() * 14.0
			if not VillageBeasts._is_leg(d, b.sim.pos, b.sim.pos + way * 64.0) or not VillageBeasts._is_leg(d, b.sim.pos + side, b.sim.pos + side + way * 48.0):
				continue
			var at: Vector2 = b.sim.pos
			main.player.teleport(at + way * 16.0)
			main.player.aim_sector = Aim.sector(way)
			for j: int in all.size():
				all[j].run.clear()
				main.beasts.stroke(all[j])
				all[j].greets_at = at + side * (j - 1)
				all[j].trail = [all[j].greets_at]
				all[j].led = true
			for t: int in 40:
				main.player.teleport(main.player.sim_position + way * Config.WALK_SPEED / Config.NET_TICK_RATE)
				main.camera.follow()
				await physics_frame
			await _shot("names")
			return
	print("FILM no open ground beside a creature")


func _bubbles() -> void:
	main.day_clock.set_ticks(33600)
	await _wait(60)
	await _talk(&"innkeeper")
	await _wait(60)
	await _shot("bubbles_first")
	await _wait(90)
	await _talk(&"farmer")
	await _wait(12)
	await _shot("bubbles_next")
