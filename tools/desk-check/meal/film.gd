extends SceneTree
## Films the three dishes (Meal): their rows and cards at the workbench, their cards in the bag, the line that says how long a soup works (and dim, with
## the refusal, just after a blow), the same in a closed shelter, and the miller's end, which gives soups. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
##   script|film.gd|--village=near --test-shelter --seed=9 --time=9000 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/meal_<make | bag>_<dish>.png, OUT/meal_<eaten | hurt | end>.png, OUT/meal_shelter.png. The FILM lines: what each says.
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and DisplayServer.get_name() != "headless":
		await process_frame
	_main = current_scene
	while _main.folk == null:
		await physics_frame
	await _wait(60)
	var p: Player = _main.player
	p.local_input = false
	var hud: Hud = _main.hud
	if OS.get_cmdline_user_args().has("--test-shelter"):
		p.vitals.hp = 40
		p.meal.fill()
		await _wait(120)
		await _shot("shelter")
		var had: int = p.vitals.hp
		await _wait(600)
		print("FILM   ten seconds in the shelter: %d HP" % (p.vitals.hp - had))
		quit()
		return
	for row: Array in [[&"meat", 5], [&"mushroom_a", 2], [&"mushroom_c", 3], [&"mushroom_ash", 2], [&"wild_healing", 4]]:
		var id: StringName = row[0]
		var n: int = row[1]
		p.inventory.add(id, n)
	var w: GameWorld = _main.current_world()
	for off: Vector2i in [Vector2i(1, -1), Vector2i(-3, -1), Vector2i(1, 1), Vector2i(-3, 1), Vector2i(-1, 2)] as Array[Vector2i]:
		var c: Vector2i = Aim.feet_cell(p.sim_position) + off
		if not Movement.is_blocked(w.data, c) and not Movement.is_blocked(w.data, c + Vector2i.RIGHT) and not Movement.is_blocked(w.data, c + Vector2i(2, 0)):
			w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_WORKBENCH))
			break
	await _wait(10)
	_main.toggle_tab()
	await _wait(5)
	for id: StringName in Meal.DISHES:
		var at: int = hud.crafting.recipes.find_custom(func(r: Crafting.Recipe) -> bool: return r.id == id)
		print("FILM   %s: row %d of %d" % [id, at, hud.crafting.recipes.size()])
		hud.crafting.selected = maxi(at, 0)
		hud.crafting._keep_in_view()
		hud.crafting.queue_redraw()
		await _wait(10)
		await _shot("make_%s" % id)
	_main.toggle_tab()
	for id: StringName in Meal.DISHES:
		p.inventory.add(id, 2)
	hud.set_open(true)
	for id: StringName in Meal.DISHES:
		var slot: int = _slot(id)
		for i: int in 12:
			hud.hover_at(Vector2(Hud.slot_origin(slot, p.inventory.hotbar_size, hud.view_size())) + Vector2(8, 8))
			await process_frame
		await _shot("bag_%s" % id)
	hud.set_open(false)
	hud.hover_at(Hud.NOWHERE)
	_main.potion_impact(p, Meal.SOUP, Config.DRINK_ANIM)
	await _wait(30)
	await _shot("eaten")
	p.take_hit(12)
	await _wait(30)
	_main.potion_impact(p, Meal.ROAST, Config.DRINK_ANIM)
	await _wait(10)
	await _shot("hurt")
	var its: WorldProgress = _main.world_progress()
	its.tales[&"miller"] = 11
	_main.put_test_favour(&"miller")
	await _wait(75)
	await _shot("end")
	print("FILM   soups in the bag: %d, his number: %d" % [p.inventory.count_of(Meal.SOUP), its.tale(&"miller")])
	quit()


func _slot(id: StringName) -> int:
	return _main.player.inventory.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == id)


func _shot(name: String) -> void:
	var said: PackedStringArray = []
	for v: VillagerView in _main.folk.views:
		if v.bubble != null and v.bubble.visible:
			said.append(" ".join(v.bubble.lines))
	var c: InfoCard.Content = _main.hud.card_now()
	var card: PackedStringArray = []
	for row: Array in InfoCard.rows_of(c) if c != null else []:
		card.append(str(row[0][1]))
	var lines: PackedStringArray = []
	for row: Array in _main.hud.signs():
		lines.append(str(row[0]))
	print("FILM meal_%s: card=[%s] %s | lines=%s | refused=%s | said=%s | notes=%s" % [name, c.title if c != null else "", " / ".join(card), lines,
		_main.hud.refused_now(), said, " / ".join(_main.hud._note_texts)])
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/meal_%s.png" % [OS.get_environment("OUT"), name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
