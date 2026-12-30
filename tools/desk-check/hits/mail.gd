extends "struck.gd"
## What his armour adds to a blow he takes (Feel.MAIL): two bits of it fly up off him, on the side he was struck from; none with nothing on or with it broken.
## For mail.txt; --tag=<word> goes before the names. To hear it: --sfx-tour=hurt,mail_iron,mail_hide,mail_silver.
## Pictures: OUT/<tag>_<none|iron|rare|silver|broken>_<w|e|n|s>_<ticks since>.png, <tag>_oath_e_4.png (silver under his oath), <tag>_pair_e.png (a foe on either side)

const WEARS: Dictionary[String, StringName] = {"none": &"", "iron": &"armor_t1", "rare": &"armor_rare", "silver": &"armor_t2", "broken": &"armor_t2"}
## With --elements (guard.txt), instead: what takes more off the blow has its element's colour (Player.guarded), what does not has the piece's.
const GUARDS: Dictionary[String, StringName] = {"earth": &"armor_t1_earth", "ice": &"armor_t1_ice", "ice_silver": &"armor_t2_ice", "earth_shot": &"armor_t1_earth"}
const SHOTS: Array[String] = ["ice", "ice_silver", "earth_shot"]


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	Main.ready_kit(p)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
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
	if "--elements" in OS.get_cmdline_user_args():
		for wears: String in GUARDS:
			for age: int in [1, 4, 9]:
				p.inventory.armor = ItemStack.new(GUARDS[wears], 1, 0)
				_how = Element.Hit.SHOT if wears in SHOTS else Element.Hit.BLOW
				await _struck(p, spot, "e", age, false, false, "%s%s_%d" % [tag, wears, age])
		print("MAIL done")
		quit()
		return
	for wears: String in WEARS:
		for way: String in ["e", "n", "s"] if wears in ["iron", "silver"] else ["e"]:
			for age: int in [1, 4, 9] if way == "e" else [4]:
				_put_on(p, wears)
				await _struck(p, spot, way, age, false, false, "%s%s_%s_%d" % [tag, wears, way, age])
	_put_on(p, "silver")
	await _struck(p, spot, "e", 4, true, false, tag + "oath_e_4")
	_put_on(p, "iron")
	await _struck(p, spot, "e", 4, false, true, tag + "pair_e")
	print("MAIL done")
	quit()


func _put_on(p: Player, wears: String) -> void:
	p.inventory.put_on(Gear.PART_HAT, null)
	p.inventory.armor = null if WEARS[wears].is_empty() else ItemStack.new(WEARS[wears], 1, 0, 0 if wears == "broken" else -1)
