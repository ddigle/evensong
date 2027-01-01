extends "struck.gd"
## What his armour does for him beside its defence, as it does it: the silver one in a corruption pool (Feel._stood: two bits at the first pulse, none at the
## next), and the dust of a dash, as it is and in the rare one that makes it lighter (Player.light_dash). For traits.txt; --tag=<word> goes before the names.
## To hear it: --sfx-tour=dash,mail_silver (the lighter dash is the same, three semitones up).
## Pictures: OUT/<tag>_pool_<iron|silver>_<ticks since the pulse>.png, <tag>_pool_silver_next.png, <tag>_dash_<iron|rare>_<ticks since>.png

const SINCE: PackedInt32Array = [1, 4, 9]
const DASHES: PackedInt32Array = [6, 12, 20]
const WEARS: Dictionary[String, StringName] = {"iron": &"armor_t1", "silver": &"armor_t2", "rare": &"armor_rare"}


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	Main.ready_kit(p)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	p.inventory.put_on(Gear.PART_HAT, null)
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
	for wears: String in ["iron", "rare"]:
		for age: int in DASHES:
			await _dash(p, spot, wears, age, "%sdash_%s_%d" % [tag, wears, age])
	for wears: String in ["iron", "silver"]:
		for age: int in SINCE:
			await _pool(p, spot, wears, 1, age, "%spool_%s_%d" % [tag, wears, age])
	await _pool(p, spot, "silver", 2, SINCE[1], tag + "pool_silver_next")
	print("TRAITS done")
	quit()


func _dash(p: Player, spot: Vector2, wears: String, age: int, name: String) -> void:
	await _rest(p, spot)
	p.inventory.armor = ItemStack.new(WEARS[wears], 1, 0)
	Input.action_press(&"move_right")
	for i: int in 6:
		await physics_frame
	Input.action_press(&"dash")
	var light: bool = false
	for t: int in age:
		await physics_frame
		light = light or p.light_dash()
		if t == 1:
			Input.action_release(&"dash")
	print("TRAITS SHOT %s light=%s stamina=%d" % [name, light, p.vitals.stamina])
	await _picture(name)
	Input.action_release(&"move_right")


## `pulse`: the how-manyth of the pool's it is.
func _pool(p: Player, spot: Vector2, wears: String, pulse: int, age: int, name: String) -> void:
	await _rest(p, spot)
	for i: int in Feel.STOOD_FRAMES:
		await physics_frame
	p.vitals.reset()
	p.inventory.armor = ItemStack.new(WEARS[wears], 1, 0)
	var a: Arena = _main.arenas[_main.current_map]
	var was: int = (root.find_child("Feel", true, false) as Feel).played.get(&"stood", 0)
	var lies: bool = a.add_pool(spot, 24.0, 300, 30, 4)
	for i: int in pulse:
		var hp: int = p.vitals.hp
		for t: int in 90:
			await physics_frame
			if p.vitals.hp < hp:
				break
	for t: int in age - 1:
		await physics_frame
	print("TRAITS SHOT %s lies=%s hp=%d stood=%d" % [name, lies, p.vitals.hp, (root.find_child("Feel", true, false) as Feel).played.get(&"stood", 0) - was])
	await _picture(name)
	a.pools.clear()
