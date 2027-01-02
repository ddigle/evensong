extends SceneTree
## Films the row under the next step's line when it speaks of silver and of the elements (Main.silver_way, element_way): on the surface under the leader's line
## with the potions had (no circle yet, the makings of it, one crystal of two, the money for the other, both, the iron weapon's element for the silver one) and
## alone once the altar is at its top; in the second dungeon the armour and the hat after the weapon, and the crystals after those. And what is left after the
## whole suit (Main._after_silver): the first name, a talent to cut in, the elites on the way to one, and the next name for
## who has one (Main._next_name_says). For list.txt:
##   script|film.gd|--class=miner --map=new --look=ma --seed=2 --time=9000 --weather=clear --test-no-spawns --test-no-creatures
##   script|film.gd|--class=miner --map=new --look=ma --seed=2 --test-no-spawns --test-no-creatures --start-map=dungeon2 --test-altar-tier=1 --tag=below
##   script|film.gd|--class=miner --map=new --look=ma --seed=2 --time=9000 --weather=clear --test-altar-tier=2 --test-no-spawns --test-no-creatures --tag=after
## Pictures: OUT/element<_tag>_<what>.png; the rows on stdout
const IRON: Dictionary = {&"pickaxe_t1": 1, &"armor_t1": 1, &"potion_healing": 3}
const SILVER: Dictionary = {&"pickaxe_t2": 1, &"armor_t2": 1, &"hat_t2": 1}
## What is in the bag besides, whether a circle stands.
const UP: Dictionary[String, Array] = {"no_circle": [IRON, {&"crystal_ice": 1}, false], "makings": [IRON, {&"crystal_ice": 1, &"stone_a": 6}, false],
	"one": [IRON, {&"crystal_ice": 1}, true], "buy": [IRON, {&"crystal_ice": 1, &"money": 34}, true], "both": [IRON, {&"crystal_ice": 2}, true],
	"move": [IRON, {&"pickaxe_t1_ice": 1, &"pickaxe_t2": 1}, true]}
const BELOW: Dictionary[String, Array] = {"weapon": [IRON, {&"ore_silver": 1}, true], "armour": [IRON, {&"pickaxe_t2": 1, &"ore_silver": 3}, true],
	"suit": [IRON, {&"pickaxe_t2": 1, &"ore_silver": 6}, true], "hat": [IRON, {&"pickaxe_t2": 1, &"armor_t2": 1, &"ore_silver": 2}, true], "both": [SILVER, {&"crystal_ice": 2}, true], "elites": [SUIT, {}, true]}
const AFTER: Dictionary[String, Array] = {"short": [IRON, {&"pickaxe_t2": 1, &"ore_silver": 3}, true], "armour": [IRON, {&"pickaxe_t2": 1, &"ore_silver": 4}, true],
	"suit": [IRON, {&"pickaxe_t2": 1, &"ore_silver": 6}, true], "both": [SILVER, {&"crystal_ice": 2}, true],
	"save": [SUIT, {&"money": 14}, true], "name": [SUIT, {&"money": 50}, true], "talent": [SUIT, {&"money": 50, &"crystal_fire": 2, &"ingot_silver": 1}, true],
	"next": [SUIT, {&"money": 50}, true], "next_short": [SUIT, {&"money": 14}, true]}
const SUIT: Dictionary = {&"pickaxe_t2_ice": 1, &"armor_t2": 1, &"hat_t2": 1}
## The elites felled by then.
const FELLED: Dictionary[String, int] = {"elites": 1, "talent": 3}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	main.player.local_input = false
	await _wait(90)
	var tag: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = "_" + a.trim_prefix("--tag=")
	var inv: Inventory = main.player.inventory
	main._next_met.assign([Crafting.WORKBENCH, Crafting.ANVIL, Crafting.RELIC])
	var scenes: Dictionary[String, Array] = BELOW if tag == "_below" else AFTER if tag == "_after" else UP
	var ground: WorldData = main.worlds[Config.MAP_SURFACE].data
	var by: Vector2i = Vector2i((ground.altar_center_px() / Config.TILE).floor()) + Vector2i(6, 5)
	ground.put_placeable(Rect2i(by, Config.WORKBENCH_FOOTPRINT), WorldData.PLACEABLE_WORKBENCH)
	ground.put_placeable(Rect2i(by + Vector2i(5, 0), WorldItems.FOOTPRINT_OF[WorldData.PLACEABLE_RELIC]), WorldData.PLACEABLE_RELIC)
	if main.world_progress().altar_tier > 0:
		main.world_progress().boss_defeated = true  # so that he may be called back
		if main.ensure_combat(Config.MAP_DUNGEON):
			main.arenas[Config.MAP_DUNGEON].boss.sim.state = BossSim.State.DEAD
	for what: String in scenes:
		for i: int in inv.size():
			inv.slots[i] = null
		inv.armor = null
		inv.seen.clear()
		for part: int in 2:
			var has: Dictionary = scenes[what][part]
			for id: StringName in has:
				var n: int = has[id]
				inv.add(id, n)
		var circle: bool = scenes[what][2]
		if circle and not ground.layers[WorldData.Layer.PLACEABLE].has(WorldData.PLACEABLE_CIRCLE):
			ground.put_placeable(Rect2i(by + Vector2i(0, 3), Config.MAGIC_CIRCLE_FOOTPRINT), WorldData.PLACEABLE_CIRCLE)
		main.talents.felled.clear()
		if FELLED.has(what):
			main.talents.felled[HereticSim.HOUND] = FELLED[what]
		inv.changed.emit()
		var named: bool = what.begins_with("next")
		main.vow.names.assign([&"few_wounds"] if named else [])
		for id: StringName in VillagerTalk.IDS:
			main.world_progress().serve(id)  # who asks for something comes first
		await _wait(90 + (Main.TOWER_ROW_AFTER if named else 0))  # past Main.ERRAND_LOOK_TICKS, twice
		print("FILM element%s_%s: %s | %s" % [tag, what, " ".join(main.hud.next_step), main.hud.next_hint])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/element%s_%s.png" % [out, tag, what])
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
