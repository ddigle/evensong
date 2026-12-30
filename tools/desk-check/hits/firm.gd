extends "struck.gd"
## A blow while he drinks: broken off with nothing on his head, kept on by the iron hat, which is said over the number (Player._show_held). For firm.txt;
## --tag=<word> goes before the names.
## Pictures: OUT/<tag>_<bare|hat>_<ticks since>.png (at 30 the potion has worked: its number is there too),
## <tag>_near.png (a blow passed him by just before: three things over his head)

const TICKS: PackedInt32Array = [4, 14, 30]


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	Main.ready_kit(p)
	SkillAim.on = false
	_main.first_dodge.knows = true
	_main.hud.visible = false
	var spot: Vector2 = _open(p)
	for i: int in 30 if blind else 200:
		p.teleport(spot)
		await physics_frame
	var tag: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			tag = arg.get_slice("=", 1) + "_"
	for hat: StringName in [&"", &"hat_t1"] as Array[StringName]:
		for age: int in TICKS:
			await _busy(p, spot, hat, &"potion_healing", age, "%s%s_%d" % [tag, "bare" if hat.is_empty() else "hat", age])
	await _busy(p, spot, &"hat_t1", &"potion_healing", TICKS[0], tag + "near", true)
	print("FIRM done")
	quit()


func _busy(p: Player, spot: Vector2, hat: StringName, item: StringName, age: int, name: String, near: bool = false) -> void:
	await _rest(p, spot)
	p.inventory.put_on(Gear.PART_HAT, null if hat.is_empty() else ItemStack.new(hat, 1, 0))
	p.inventory.slots[0] = ItemStack.new(item, 5, ItemDB.normalize_grade(item, -1))
	p.inventory.select(0)
	p.vitals.hp = 60
	p.test_aim = Vector2(30, 0)
	for i: int in 20:
		await physics_frame
	Input.action_press(&"use_item")
	for i: int in 30:
		await physics_frame
		if p.action_anim >= 0:
			break
	Input.action_release(&"use_item")
	var began: bool = p.action_anim >= 0
	if near:
		p.show_near_miss()
		for i: int in 8:
			await physics_frame
	p.take_hit(HURTS, true, false, Element.Hit.BLOW, spot + Vector2(FAR_PX, 0))
	var kept: bool = p.action_anim >= 0
	for t: int in age:
		await physics_frame
	print("FIRM SHOT %s began=%s kept=%s hp=%d" % [name, began, kept, p.vitals.hp])
	await _picture(name)
