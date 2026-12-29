extends SceneTree
## Films the skill cards as a player meets them: can one who sees them for the first time read them? For list.txt:
##   script|film.gd|--class=cleric --test-choice --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/<class>_<skill>.png (a card of keys 1, 2, R and 3 over the skill row), OUT/<class>_choose_<skill>.png (beside the collection panel) and
## OUT/<class>_refused.png (the longer of the two, and the line that says why it does not change). The FILM lines: what each says.


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and DisplayServer.get_name() != "headless":
		await process_frame
	var main: Main = current_scene
	for i: int in 200:
		await process_frame
	var p: Player = main.player
	var hud: Hud = main.hud
	for slot: int in SkillState.SLOT_COUNT:
		await _shoot(main, Skills.slot_skill(p, slot), func() -> void:
			hud.hover_at(Vector2(Hud.skill_slot_origin(slot, p.inventory.hotbar_size, hud.view_size())) + Vector2(5, 5)))
	hud.hover_at(Hud.NOWHERE)
	main.toggle_collection()
	var longest: StringName = &""
	var rows: int = 0
	for id: StringName in Skills.choices(p.class_id()):
		await _shoot(main, id, func() -> void: hud.choice.hovered = id, "choose_")
		var n: int = InfoCard.rows_of(InfoCard.of_choice(id, p)).size()
		if n >= rows:
			rows = n
			longest = id
	p.skills.choice = Skills.choices(p.class_id())[1 - Skills.choices(p.class_id()).find(longest)]
	p.skills.start_cooldown(Skills.Slot.CHOICE, 600)
	main.choose_skill(longest)
	await _shoot(main, &"refused", func() -> void: hud.choice.hovered = longest)
	quit()


## The mouse is held where `hover` puts it: a real one on the desk would move it.
func _shoot(main: Main, what: StringName, hover: Callable, how: String = "") -> void:
	for i: int in 12:
		hover.call()
		await process_frame
	var c: InfoCard.Content = main.hud.card_now()
	var said: PackedStringArray = []
	for row: Array in InfoCard.rows_of(c) if c != null else []:
		said.append(str(row[0][1]))
	print("FILM %s %s%s [%s] %s" % [main.player.class_id(), how, what, c.title if c != null else "no card", " / ".join(said)])
	if View3D.live != null:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s%s.png" % [OS.get_environment("OUT"), main.player.class_id(), how, what])
