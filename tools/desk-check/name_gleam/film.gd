extends SceneTree
## A name's gleam (Vow.gleams, docs/design/gear-late.md "이름을 벼리기"): what flies off a foe his silver weapon met, plain silver first (silver) and then in the colour
## of each sort of deed, and with a fire weapon, whose own spark is orange (fire). By day, once for a paladin, the anvil's row with its card (anvil) and the
## window of his gear with the name in its colour (worn). For list.txt: a dark dungeon and a field by day, a sword and a bow.
## Pictures: OUT/<dungeon2 | surface>_<class>_<what>.png; and it prints what flew.
const NAMES: Dictionary[String, StringName] = {"leader": &"few_wounds", "saint": &"dry_flask", "tomb": &"unburied", "day": &"worn_in", "afresh": &"empty_handed",
	"first": &"first_leader"}

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _as: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.hud.visible = false
	await _wait(30 if _blind else 260)
	_main.ensure_combat(_main.current_map)
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	p.gear_on = true
	p.teleport(_field(a, p.sim_position))
	await _wait(120)
	_as = "%s_%s" % ["surface" if _main.current_map == Config.MAP_SURFACE else "dungeon2", p.class_id()]
	var silver: StringName = Vow.silver(p.class_id())
	await _blow(p, a, "silver", silver, &"")
	for what: String in NAMES:
		await _blow(p, a, what, silver, NAMES[what])
	await _blow(p, a, "fire", Element.variant(silver, Element.ALL[0]), NAMES["saint"])
	if p.class_id() == "paladin" and _main.current_map == Config.MAP_SURFACE:
		await _windows(p, silver)
	quit()


## One basic blow on one who stands before him, some ticks after it met.
func _blow(p: Player, a: Arena, what: String, weapon: StringName, name: StringName) -> void:
	p.inventory.slots[p.inventory.selected] = ItemStack.new(weapon, 1, 0)
	_main.vow.names.clear()
	_main.vow.gleams.clear()
	if not name.is_empty():
		_main.vow.names.append(name)
		_main.vow.put_gleam(weapon, p.class_id())
	var afar: bool = Combat.attack_for(weapon).kind != Combat.Kind.MELEE
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2.RIGHT * (56.0 if afar else 20.0), HereticSim.KNIFE)
	h.cooldown = 100000
	p.strokes = Strokes.new()  # the third in a row has its own picture and no bits
	p.test_aim = Combat.body_centre(h.pos) - p.sim_position if afar else Vector2.RIGHT * 60.0  # a shot is aimed from over his feet, no way north of them in the turned look
	await _wait(20)
	Input.action_press(&"use_item")
	await _wait(3)
	Input.action_release(&"use_item")
	for i: int in 90:
		h.hp = maxi(h.hp, 60)
		await physics_frame
		if not _bits().is_empty():
			break
	await _wait(4)
	var bits: Array[Feel.Shard] = _bits()
	await _shot(what, "%d of %s" % [bits.size(), "none" if bits.is_empty() else bits[0].modulate.to_html(false)])
	a.heretics.clear()
	await _wait(50)


## The anvil's row with its card, and the window of his gear.
func _windows(p: Player, silver: StringName) -> void:
	_main.hud.visible = true
	var bag: Inventory = p.inventory
	bag.slots[bag.selected] = ItemStack.new(silver, 1, 0)
	for id: StringName in [silver, &"ingot_silver", &"planks"] as Array[StringName]:
		bag.note_seen(id)
	bag.add(&"ingot_silver", 2)
	_main.vow.names.assign([&"dry_flask", &"first_leader"])  # the longest name and the darkest colour
	_main.vow.gleams.clear()
	var d: WorldData = _main.current_world().data
	d.put_placeable(Rect2i(Aim.feet_cell(p.sim_position) + Vector2i(0, -2), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	await _wait(8)
	_main.open_crafting(Crafting.station_of_kind_near(d, p.sim_position, Crafting.ANVIL))
	var panel: CraftingPanel = _main.hud.crafting
	panel.selected = maxi(panel.recipes.find_custom(func(r: Crafting.Recipe) -> bool: return r.gleams), 0)
	panel._keep_in_view()
	await _wait(8)
	await _shot("anvil", panel.selected_recipe().id)
	_main.craft_row(panel.selected)
	await _wait(3)
	await _shot("anvil_done", str(_main.vow.gleams))
	_main.close_crafting()
	_main.hud.set_open(true)
	await _wait(8)
	await _shot("worn", _main.hud.worn.called(bag.slots[bag.selected]))


func _bits() -> Array[Feel.Shard]:
	var out: Array[Feel.Shard] = []
	for n: Node in Feel._live.get_children():
		if n is Feel.Shard:
			out.append(n as Feel.Shard)
	return out


## Bare ground with room round it: the nearest there is.
static func _field(a: Arena, from: Vector2) -> Vector2:
	for far: float in range(0, 800, 16):
		for i: int in 48:
			var at: Vector2 = from + Vector2.from_angle(TAU * i / 48.0) * far
			var free: bool = true
			for x: int in range(-4, 6):
				for y: int in range(-3, 4):
					free = free and Movement.can_stand(a.data, at + Vector2(x, y) * Config.TILE)
			if free:
				return at
	print("NAME_GLEAM no field")
	return from


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(what: String, shows: String) -> void:
	print("NAME_GLEAM %s_%s: %s" % [_as, what, shows])
	if _blind:
		return
	paused = true
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _as, what])
	paused = false
