extends "held.gd"
## What silver adds to a basic blow by hand (Feel.METAL): two bits off the far side of whom it met; none with the weapon he began with, with iron, with an element
## that tells on that foe (its spark has the colour), nor on the third blow. A bow's and a light's fly where the shot struck, without a sound (metal_far.txt).
## For metal.txt; --tag=<word> goes before the names.
## To hear it: --sfx-tour=hit,blow_iron,blow_silver,clink,shield_hit.
## Pictures: OUT/<tag>_<class>_<basic | iron | silver | fire | third>_<e|s|n>_<ticks since it struck>.png


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	SkillAim.on = false
	_main.first_dodge.knows = true
	_main.hud.visible = false
	_main.set_process_input(false)  # the desktop's own mouse is not his
	var spot: Vector2 = _open(p)
	for i: int in 30 if blind else 200:
		p.teleport(spot)
		await physics_frame
	var tag: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			tag = arg.get_slice("=", 1) + "_"
	var plain: StringName = Combat.class_weapon(p.class_id())
	for what: String in ["basic", "iron", "silver", "fire"] + ([] if Feel._shoots(plain) else ["third"]):  # a third that flies is not to be had this way
		var item: StringName = {"basic": plain, "iron": StringName("%s_t1" % plain), "fire": StringName("%s_t2_fire" % plain)}.get(what, StringName("%s_t2" % plain))
		p.inventory.slots[p.inventory.selected] = ItemStack.new(item, 1, 0, Gear.max_durability(item) if Gear.max_durability(item) > 0 else -1)
		for way: String in WAYS if what == "silver" else {"e": 0.0}:
			_way = Vector2.from_angle(deg_to_rad(WAYS[way]))
			for age: int in AGES:
				p.strokes = Strokes.new()
				if what == "third":
					for i: int in 2:
						p.strokes.begins(plain, p.own_clock)
						p.strokes.lands(plain, p.own_clock)
				await _held(p, spot, 0, age, "%s%s_%s_%s_%d" % [tag, p.class_id(), what, way, age])
				print("METAL %s: %s, bits %d" % [what, _heard(), Feel._live.get_children().filter(func(n: Node) -> bool: return n is Feel.Shard).size()])
	print("METAL done")
	quit()


## How many times each weapon's own sound has been heard so far.
func _heard() -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for ev: StringName in Feel.METAL.values():
		out[ev] = Feel._live.played.get(ev, 0)
	return out
